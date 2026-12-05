
class GnssMeasurement {
  final int svid;
  final int constellationType;
  final double timeOffsetNanos;
  final int state;

  final double cn0DbHz;

  final double pseudorangeRateMps;
  final double pseudorangeRateUncertaintyMps;

  final int accumulatedDeltaRangeState;
  final double accumulatedDeltaRangeMeters;
  final double accumulatedDeltaRangeUncertaintyMeters;

  final double? carrierFrequencyHz;

  final int receivedSvTimeNanos;
  final int receivedSvTimeUncertaintyNanos;

  final int multipathIndicator;

  const GnssMeasurement({
    required this.svid,
    required this.constellationType,
    required this.timeOffsetNanos,
    required this.state,
    required this.cn0DbHz,
    required this.pseudorangeRateMps,
    required this.pseudorangeRateUncertaintyMps,
    required this.accumulatedDeltaRangeState,
    required this.accumulatedDeltaRangeMeters,
    required this.accumulatedDeltaRangeUncertaintyMeters,
    this.carrierFrequencyHz,
    required this.receivedSvTimeNanos,
    required this.receivedSvTimeUncertaintyNanos,
    required this.multipathIndicator,
  });

  factory GnssMeasurement.fromMap(Map<String, dynamic> map) {
    return GnssMeasurement(
      svid: (map['svid'] as num).toInt(),
      constellationType:
      (map['constellation_type'] as num).toInt(),
      timeOffsetNanos:
      (map['time_offset_nanos'] as num).toDouble(),
      state: (map['state'] as num).toInt(),

      cn0DbHz: (map['cn0_db_hz'] as num).toDouble(),

      pseudorangeRateMps:
      (map['pseudorange_rate_mps'] as num).toDouble(),
      pseudorangeRateUncertaintyMps:
      (map['pseudorange_rate_uncertainty_mps'] as num)
          .toDouble(),

      accumulatedDeltaRangeState:
      (map['accumulated_delta_range_state'] as num).toInt(),
      accumulatedDeltaRangeMeters:
      (map['accumulated_delta_range_m'] as num).toDouble(),
      accumulatedDeltaRangeUncertaintyMeters:
      (map['accumulated_delta_range_uncertainty_m'] as num)
          .toDouble(),

      carrierFrequencyHz:
      (map['carrier_frequency_hz'] as num?)?.toDouble(),

      receivedSvTimeNanos:
      (map['received_sv_time_nanos'] as num).toInt(),
      receivedSvTimeUncertaintyNanos:
      (map['received_sv_time_uncertainty_nanos'] as num).toInt(),

      multipathIndicator:
      (map['multipath_indicator'] as num).toInt(),
    );
  }
}

class GnssMeasurementEvent {
  final String eventType;

  // Monotonic Android timestamp shared by measurement and location events.
  final int? elapsedRealtimeNanos;

  final Map<String, dynamic> clock;
  final List<GnssMeasurement> measurements;

  final int? satelliteCount;
  final int? visibleSatelliteCount;

  // Contains the location fields for location events.
  final Map<String, dynamic>? location;

  const GnssMeasurementEvent({
    this.eventType = 'measurements',
    this.elapsedRealtimeNanos,
    required this.clock,
    required this.measurements,
    this.satelliteCount,
    this.visibleSatelliteCount,
    this.location,
  });

  int get measurementCount => measurements.length;

  factory GnssMeasurementEvent.fromMap(
      Map<String, dynamic> map,
      ) {
    final eventType =
        map['event_type'] as String? ?? 'measurements';

    final elapsedRealtimeNanos =
    (map['elapsed_realtime_nanos'] as num?)?.toInt();

    if (eventType == 'status') {
      return GnssMeasurementEvent(
        eventType: 'status',
        clock: {'status': map['status']},
        measurements: const [],
      );
    }

    if (eventType == 'satellite_status') {
      return GnssMeasurementEvent(
        eventType: 'satellite_status',
        clock: const {},
        measurements: const [],
        satelliteCount:
        (map['satellite_count'] as num?)?.toInt(),
        visibleSatelliteCount:
        (map['visible_satellite_count'] as num?)?.toInt(),
      );
    }

    if (eventType == 'location') {
      return GnssMeasurementEvent(
        eventType: 'location',
        elapsedRealtimeNanos: elapsedRealtimeNanos,
        clock: const {},
        measurements: const [],
        satelliteCount:
        (map['satellite_count'] as num?)?.toInt(),
        location: Map<String, dynamic>.from(map),
      );
    }

    final rawMeasurements =
        map['measurements'] as List<dynamic>? ?? [];

    return GnssMeasurementEvent(
      eventType: 'measurements',
      elapsedRealtimeNanos: elapsedRealtimeNanos,
      clock: Map<String, dynamic>.from(
        map['clock'] as Map? ?? {},
      ),
      measurements: rawMeasurements.map((item) {
        return GnssMeasurement.fromMap(
          Map<String, dynamic>.from(item as Map),
        );
      }).toList(),
    );
  }
}
