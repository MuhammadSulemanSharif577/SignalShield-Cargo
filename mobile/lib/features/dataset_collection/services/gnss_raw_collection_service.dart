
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

    final sessionId = await _database.createSession();
    _sessionId = sessionId;

    try {
      _subscription = _measurementService.measurements.listen(
        _handleMeasurementEvent,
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

  void _handleMeasurementEvent(GnssMeasurementEvent event) {
    if (!isCollecting) return;
    if (event.clock.containsKey('status')) return;

    final sessionId = _sessionId!;

    _writeQueue = _writeQueue.then((_) async {
      try {
        await _database.insertEvent(
          sessionId: sessionId,
          event: event,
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
  }

  Future<void> stopCollection() async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    await _subscription?.cancel();
    _subscription = null;

    await _writeQueue;

    await _database.endSession(sessionId);

    _sessionId = null;
  }

  Future<void> dispose() async {
    await stopCollection();
  }
}
