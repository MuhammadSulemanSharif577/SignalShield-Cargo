
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gnss_measurement.dart';
import '../services/gnss_measurement_service.dart';

class GnssMeasurementState {
  final bool isListening;

  final List<GnssMeasurement> measurements;
  final List<int> measurementCountHistory;
  final Map<String, dynamic> clock;

  final Map<String, dynamic>? latestLocation;
  final int? satelliteCount;
  final int? visibleSatelliteCount;
  final DateTime? nativeLocationUpdatedAt;

  final String? errorMessage;
  final DateTime? lastUpdated;

  const GnssMeasurementState({
    this.isListening = false,
    this.measurements = const [],
    this.measurementCountHistory = const [],
    this.clock = const {},
    this.latestLocation,
    this.satelliteCount,
    this.visibleSatelliteCount,
    this.nativeLocationUpdatedAt,
    this.errorMessage,
    this.lastUpdated,
  });

  GnssMeasurementState copyWith({
    bool? isListening,
    List<GnssMeasurement>? measurements,
    List<int>? measurementCountHistory,
    Map<String, dynamic>? clock,
    Map<String, dynamic>? latestLocation,
    int? satelliteCount,
    int? visibleSatelliteCount,
    DateTime? nativeLocationUpdatedAt,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastUpdated,
  }) {
    return GnssMeasurementState(
      isListening: isListening ?? this.isListening,
      measurements: measurements ?? this.measurements,
      measurementCountHistory:
      measurementCountHistory ?? this.measurementCountHistory,
      clock: clock ?? this.clock,
      latestLocation: latestLocation ?? this.latestLocation,
      satelliteCount: satelliteCount ?? this.satelliteCount,
      visibleSatelliteCount:
      visibleSatelliteCount ?? this.visibleSatelliteCount,
      nativeLocationUpdatedAt:
      nativeLocationUpdatedAt ?? this.nativeLocationUpdatedAt,
      errorMessage:
      clearError ? null : errorMessage ?? this.errorMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}

class GnssMeasurementViewModel
    extends StateNotifier<GnssMeasurementState> {
  GnssMeasurementViewModel({
    GnssMeasurementService? service,
  })  : _service = service ?? GnssMeasurementService(),
        super(const GnssMeasurementState());

  final GnssMeasurementService _service;
  bool _acceptEvents = true;
  StreamSubscription<GnssMeasurementEvent>? _measurementSubscription;
  StreamSubscription<GnssMeasurementEvent>? _locationSubscription;
  StreamSubscription<GnssMeasurementEvent>? _satelliteSubscription;

  void startListening() {


    if (_measurementSubscription != null) return;
    _acceptEvents = true;
    state = state.copyWith(

      isListening: true,
      clearError: true,
    );

    _measurementSubscription = _service.measurements.listen(
      _handleMeasurementEvent,
      onError: _handleStreamError,
      onDone: _handleStreamDone,
    );

    _locationSubscription = _service.locations.listen(
      _handleLocationEvent,
      onError: _handleStreamError,
    );

    _satelliteSubscription = _service.satelliteStatuses.listen(
      _handleSatelliteEvent,
      onError: _handleStreamError,
    );
  }

  void _handleMeasurementEvent(GnssMeasurementEvent event) {
    if (!_acceptEvents) return;
    if (event.eventType != 'measurements') return;

    final updatedHistory = [
      ...state.measurementCountHistory,
      event.measurementCount,
    ];

    final boundedHistory = updatedHistory.length > 20
        ? updatedHistory.sublist(updatedHistory.length - 20)
        : updatedHistory;

    state = state.copyWith(
      measurements: event.measurements,
      measurementCountHistory: boundedHistory,
      clock: event.clock,
      lastUpdated: DateTime.now(),
      clearError: true,
    );
  }

  void _handleLocationEvent(GnssMeasurementEvent event) {
    if (!_acceptEvents) return;
    final location = event.location;
    if (location == null) return;

    final timestampMs = location['timestamp_ms'];

    DateTime? locationTime;
    if (timestampMs is num) {
      locationTime = DateTime.fromMillisecondsSinceEpoch(
        timestampMs.toInt(),
        isUtc: true,
      );
    }

    state = state.copyWith(
      latestLocation: location,
      satelliteCount: event.satelliteCount,
      nativeLocationUpdatedAt: locationTime,
      clearError: true,
    );
  }

  void _handleSatelliteEvent(GnssMeasurementEvent event) {
    if (!_acceptEvents) return;
    state = state.copyWith(
      satelliteCount: event.satelliteCount,
      visibleSatelliteCount: event.visibleSatelliteCount,
    );
  }

  void _handleStreamError(Object error) {
    state = state.copyWith(
      errorMessage: error.toString(),
    );
  }

  void _handleStreamDone() {
    state = state.copyWith(isListening: false);
  }

  Future<void> stopListening() async {
  _acceptEvents = false;
    await Future.wait([
      _measurementSubscription?.cancel() ?? Future<void>.value(),
      _locationSubscription?.cancel() ?? Future<void>.value(),
      _satelliteSubscription?.cancel() ?? Future<void>.value(),
    ]);

    _measurementSubscription = null;
    _locationSubscription = null;
    _satelliteSubscription = null;

    state = state.copyWith(isListening: false);
  }

  @override
  void dispose() {
    _acceptEvents = false;
    unawaited(_measurementSubscription?.cancel());
    unawaited(_locationSubscription?.cancel());
    unawaited(_satelliteSubscription?.cancel());
    super.dispose();
  }
}

final gnssMeasurementViewModelProvider =
StateNotifierProvider<
    GnssMeasurementViewModel,
    GnssMeasurementState>(
      (ref) => GnssMeasurementViewModel(),
);
