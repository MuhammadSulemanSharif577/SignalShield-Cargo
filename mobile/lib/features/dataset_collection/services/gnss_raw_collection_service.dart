
import 'dart:async';

import '../models/gnss_measurement.dart';
import 'gnss_measurement_service.dart';
import 'gnss_raw_database.dart';

class GnssRawCollectionService {
  GnssRawCollectionService({
    GnssMeasurementService? measurementService,
    GnssRawDatabase? database,
  })  : _measurementService =
            measurementService ?? GnssMeasurementService(),
        _database = database ?? GnssRawDatabase.instance;

  final GnssMeasurementService _measurementService;
  final GnssRawDatabase _database;

  StreamSubscription<GnssMeasurementEvent>? _subscription;

  String? _sessionId;

  Future<void> _writeQueue = Future<void>.value();

  String? lastError;

  int _savedEpochs = 0;
  int _savedMeasurements = 0;

  final List<_LocationFix> _recentLocations = [];
  final List<_PendingMeasurement> _pendingMeasurements = [];

  static const int _maximumLocationDifferenceNanos =
      2000000000;

  static const int _locationHistoryNanos =
      10000000000;

  // Allow the next GPS location update to arrive before saving an epoch.
  static const Duration _locationMatchWait =
      Duration(milliseconds: 1200);

  void Function(int epochs, int measurements)? onProgress;

  bool get isCollecting => _sessionId != null;

  String? get currentSessionId => _sessionId;

  Future<String> startCollection() async {
    if (isCollecting) {
      throw StateError(
        'A raw GNSS collection session is already active.',
      );
    }

    lastError = null;
    _savedEpochs = 0;
    _savedMeasurements = 0;

    _recentLocations.clear();
    _pendingMeasurements.clear();

    final sessionId = await _database.createSession();
    _sessionId = sessionId;

    try {
      _subscription = _measurementService.events.listen(
        _handleEvent,
        onError: (Object error, StackTrace stackTrace) {
          lastError = error.toString();
        },
      );

      return sessionId;
    } catch (error) {
      await _database.endSession(sessionId);
      _sessionId = null;
      rethrow;
    }
  }

  void _handleEvent(GnssMeasurementEvent event) {
    if (!isCollecting) return;

    if (event.eventType == 'location') {
      _handleLocationEvent(event);
      return;
    }

    if (event.eventType == 'measurements') {
      _handleMeasurementEvent(event);
    }
  }

  void _handleLocationEvent(GnssMeasurementEvent event) {
    final elapsedRealtimeNanos = event.elapsedRealtimeNanos;
    final location = event.location;

    if (elapsedRealtimeNanos == null || location == null) {
      return;
    }

    _recentLocations.add(
      _LocationFix(
        elapsedRealtimeNanos: elapsedRealtimeNanos,
        data: Map<String, dynamic>.from(location),
      ),
    );

    final cutoff =
        elapsedRealtimeNanos - _locationHistoryNanos;

    _recentLocations.removeWhere(
      (fix) => fix.elapsedRealtimeNanos < cutoff,
    );

    // Keep the location cache bounded.
    while (_recentLocations.length > 100) {
      _recentLocations.removeAt(0);
    }
  }

  void _handleMeasurementEvent(GnssMeasurementEvent event) {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    final pending = _PendingMeasurement(
      sessionId: sessionId,
      event: event,
    );

    _pendingMeasurements.add(pending);

    // Do not save immediately. A location event may arrive shortly
    // after this measurement event.
    pending.timer = Timer(_locationMatchWait, () {
      _savePendingMeasurement(pending);
    });
  }

  Future<void> _savePendingMeasurement(
    _PendingMeasurement pending,
  ) async {
    // Prevent a timer and stopCollection from saving the same epoch.
    if (!_pendingMeasurements.remove(pending)) {
      return;
    }

    pending.timer?.cancel();

    final sessionId = pending.sessionId;
    final event = pending.event;

    final measurementTimestamp = event.elapsedRealtimeNanos;

    _LocationFix? closestLocation;
    int? timeDifferenceNanos;

    if (measurementTimestamp != null) {
      for (final location in _recentLocations) {
        final difference =
            measurementTimestamp - location.elapsedRealtimeNanos;

        if (timeDifferenceNanos == null ||
            difference.abs() < timeDifferenceNanos.abs()) {
          closestLocation = location;
          timeDifferenceNanos = difference;
        }
      }
    }

    // Reject locations outside the permitted matching window.
    if (timeDifferenceNanos != null &&
        timeDifferenceNanos.abs() >
            _maximumLocationDifferenceNanos) {
      closestLocation = null;
      timeDifferenceNanos = null;
    }

    final matchedLocation = closestLocation;
    final matchedDifference = timeDifferenceNanos;

    _writeQueue = _writeQueue.then((_) async {
      try {
        await _database.insertEvent(
          sessionId: sessionId,
          event: event,
          location: matchedLocation?.data,
          locationElapsedRealtimeNanos:
              matchedLocation?.elapsedRealtimeNanos,
          locationTimeDifferenceNanos: matchedDifference,
        );

        _savedEpochs++;
        _savedMeasurements += event.measurementCount;

        onProgress?.call(
          _savedEpochs,
          _savedMeasurements,
        );
      } catch (error) {
        lastError = error.toString();
      }
    });

    await _writeQueue;
  }

  Future<void> _flushPendingMeasurements() async {
    final pendingItems =
        List<_PendingMeasurement>.from(_pendingMeasurements);

    for (final pending in pendingItems) {
      pending.timer?.cancel();
      await _savePendingMeasurement(pending);
    }
  }

  Future<void> stopCollection() async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    await _subscription?.cancel();
    _subscription = null;

    // Save every pending measurement before ending the session.
    await _flushPendingMeasurements();

    // Ensure all queued SQLite writes have completed.
    await _writeQueue;

    await _database.endSession(sessionId);

    _recentLocations.clear();
    _pendingMeasurements.clear();

    _sessionId = null;
  }

  Future<void> dispose() async {
    await stopCollection();
  }
}

class _LocationFix {
  const _LocationFix({
    required this.elapsedRealtimeNanos,
    required this.data,
  });

  final int elapsedRealtimeNanos;
  final Map<String, dynamic> data;
}

class _PendingMeasurement {
  _PendingMeasurement({
    required this.sessionId,
    required this.event,
  });

  final String sessionId;
  final GnssMeasurementEvent event;

  Timer? timer;
}
