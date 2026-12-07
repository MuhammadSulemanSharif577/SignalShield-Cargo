import 'package:flutter/material.dart';
import '../../dataset_collection/models/gnss_measurement.dart';

class TrackingStatusPanel extends StatefulWidget {


  final bool rawCollectionActive;
  final int rawSavedEpochs;
  final int rawSavedMeasurements;
  final String? rawSessionId;
  final String? rawCollectionError;
  final bool rawUploadActive;
  final String? rawUploadError;
  final bool isTracking;
  final double? accuracy;
  final DateTime? lastUpdate;
  final DateTime? gnssLastUpdated;
  final bool gnssListening;
  final List<GnssMeasurement> measurements;
  final List<int> measurementCountHistory;
  final Map<String, dynamic> clock;
  final String? gnssError;
  final String? fleetTrackingStatus;

  const TrackingStatusPanel({
    super.key,
    required this.isTracking,
    this.rawCollectionActive = false,
    this.rawSavedEpochs = 0,
    this.rawSavedMeasurements = 0,
    this.rawSessionId,
    this.rawCollectionError,
    this.rawUploadActive = false,
    this.rawUploadError,
    this.accuracy,
    this.lastUpdate,
    this.gnssLastUpdated,
    this.gnssListening = false,
    this.measurements = const [],
    this.measurementCountHistory = const [],
    this.clock = const {},
    this.gnssError,
    this.fleetTrackingStatus,
  });


  @override
  State<TrackingStatusPanel> createState() =>
      _TrackingStatusPanelState();
}

class _TrackingStatusPanelState extends State<TrackingStatusPanel> {
  bool _isExpanded = false;

  bool get rawUploadActive => widget.rawUploadActive;
  String? get rawUploadError => widget.rawUploadError;
  bool get rawCollectionActive => widget.rawCollectionActive;
  int get rawSavedEpochs => widget.rawSavedEpochs;
  int get rawSavedMeasurements => widget.rawSavedMeasurements;
  String? get rawSessionId => widget.rawSessionId;
  String? get rawCollectionError => widget.rawCollectionError;
  bool get isTracking => widget.isTracking;
  double? get accuracy => widget.accuracy;
  DateTime? get lastUpdate => widget.lastUpdate;
  DateTime? get gnssLastUpdated => widget.gnssLastUpdated;
  bool get gnssListening => widget.gnssListening;
  List<GnssMeasurement> get measurements => widget.measurements;
  List<int> get measurementCountHistory =>
      widget.measurementCountHistory;
  Map<String, dynamic> get clock => widget.clock;
  String? get gnssError => widget.gnssError;

  @override
  Widget build(BuildContext context) {
    final validCn0 = measurements
        .map((measurement) => measurement.cn0DbHz)
        .where((value) => value.isFinite)
        .toList();

    final averageCn0 = validCn0.isEmpty
        ? null
        : validCn0.reduce((a, b) => a + b) / validCn0.length;

    final weakSignalCount =
        validCn0.where((value) => value < 20).length;

    final isLowSignal = averageCn0 != null && averageCn0 < 20;
    // Compare older and newer measurement batches.
    String availabilityTrend = 'Collecting history';
    double? previousAverageCount;
    double? recentAverageCount;

    if (measurementCountHistory.length >= 4) {
      final midpoint = measurementCountHistory.length ~/ 2;

      final previousCounts =
      measurementCountHistory.sublist(0, midpoint);
      final recentCounts =
      measurementCountHistory.sublist(midpoint);

      previousAverageCount =
          previousCounts.reduce((a, b) => a + b) /
              previousCounts.length;

      recentAverageCount =
          recentCounts.reduce((a, b) => a + b) /
              recentCounts.length;

      if (previousAverageCount > 0) {
        final changeRatio =
            (recentAverageCount - previousAverageCount) /
                previousAverageCount;

        if (changeRatio <= -0.20) {
          availabilityTrend = 'Decreasing';
        } else if (changeRatio >= 0.20) {
          availabilityTrend = 'Increasing';
        } else {
          availabilityTrend = 'Stable';
        }
      } else if (recentAverageCount > 0) {
        availabilityTrend = 'Recovering';
      } else {
        availabilityTrend = 'No observations';
      }
    }


    // Pseudorange-rate uncertainty
    final validRateUncertainties = measurements
        .map((measurement) => measurement.pseudorangeRateUncertaintyMps)
        .where((value) => value.isFinite && value >= 0)
        .toList();

    final averageRateUncertainty = validRateUncertainties.isEmpty
        ? null
        : validRateUncertainties.reduce((a, b) => a + b) /
        validRateUncertainties.length;

    final maximumRateUncertainty = validRateUncertainties.isEmpty
        ? null
        : validRateUncertainties.reduce((a, b) => a > b ? a : b);

// Accumulated Delta Range (ADR) quality
    final validAdrMeasurements = measurements.where(
          (measurement) => (measurement.accumulatedDeltaRangeState & 1) != 0,
    ).toList();

    final adrResetCount = measurements.where(
          (measurement) => (measurement.accumulatedDeltaRangeState & 2) != 0,
    ).length;

    final adrCycleSlipCount = measurements.where(
          (measurement) => (measurement.accumulatedDeltaRangeState & 4) != 0,
    ).length;

    final adrHalfCycleResolvedCount = measurements.where(
          (measurement) => (measurement.accumulatedDeltaRangeState & 8) != 0,
    ).length;

    final validAdrUncertainties = validAdrMeasurements
        .map((measurement) => measurement.accumulatedDeltaRangeUncertaintyMeters)
        .where((value) => value.isFinite && value >= 0)
        .toList();

    final averageAdrUncertainty = validAdrUncertainties.isEmpty
        ? null
        : validAdrUncertainties.reduce((a, b) => a + b) /
        validAdrUncertainties.length;

    final discontinuities =
        clock['hardware_clock_discontinuity_count'];

    final gnssDataAgeSeconds = gnssLastUpdated == null
        ? null
        : DateTime.now().difference(gnssLastUpdated!).inSeconds;

    final gnssFreshnessColor = gnssDataAgeSeconds == null
        ? const Color(0xFF8D9AB3)
        : gnssDataAgeSeconds <= 5
        ? const Color(0xFF22C55E)
        : gnssDataAgeSeconds <= 15
        ? const Color(0xFFF59E0B)
        : const Color(0xFFEF4444);

    final gnssFreshnessLabel = gnssDataAgeSeconds == null
        ? 'Waiting for first event'
        : gnssDataAgeSeconds <= 5
        ? 'Recent'
        : gnssDataAgeSeconds <= 15
        ? 'Delayed'
        : 'Stale';

    final gnssConditionAlerts = <String>[];

    if (gnssListening &&
        gnssDataAgeSeconds != null &&
        gnssDataAgeSeconds > 15) {
      gnssConditionAlerts.add('GNSS updates are stale');
    }

    if (availabilityTrend == 'Decreasing') {
      gnssConditionAlerts.add('Observation availability is decreasing');
    }

    if (isLowSignal) {
      gnssConditionAlerts.add('Low average C/N₀');
    }

    if (adrCycleSlipCount > 0) {
      gnssConditionAlerts.add(
        '$adrCycleSlipCount ADR cycle-slip flag(s) in latest batch',
      );
    }

    if (discontinuities is num && discontinuities > 0) {
      gnssConditionAlerts.add('Receiver clock discontinuities reported');
    }

    final statusColor = isTracking
        ? const Color(0xFF22C55E)
        : const Color(0xFF8D9AB3);

    final gnssColor = !gnssListening
        ? const Color(0xFF8D9AB3)
        : measurements.isEmpty || isLowSignal
            ? const Color(0xFFF59E0B)
            : const Color(0xFF22C55E);

    return Positioned(
      top: 16,
      left: 16,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 250),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF151D30),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF26344D),
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () {
                setState(() {
                  _isExpanded = !_isExpanded;
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sensors,
                    size: 17,
                    color: gnssListening
                        ? const Color(0xFF22C55E)
                        : const Color(0xFFF59E0B),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'GNSS Signal',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: const Color(0xFF8D9AB3),
                    size: 18,
                  ),
                ],
              ),
            ),
            if (widget.fleetTrackingStatus case final String status) ...[
              const SizedBox(height: 6),
              Text(status, style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ],
            if (_isExpanded) ...[
              const SizedBox(height: 10),
              const Divider(
                height: 1,
                color: Color(0xFF26344D),
              ),
              const SizedBox(height: 8),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 10, color: statusColor),
                  const SizedBox(width: 8),
                  Text(
                    isTracking ? 'GPS Tracking Active' : 'GPS Tracking Stopped',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              if (isTracking) ...[
                const SizedBox(height: 7),
                Text(
                  accuracy == null
                      ? 'Accuracy: Waiting...'
                      : 'Accuracy: ${accuracy!.toStringAsFixed(1)} m',
                  style: const TextStyle(color: Color(0xFF8D9AB3), fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  lastUpdate == null
                      ? 'Last update: Waiting...'
                      : 'Last update: ${TimeOfDay.fromDateTime(lastUpdate!).format(context)}',
                  style: const TextStyle(color: Color(0xFF8D9AB3), fontSize: 11),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sensors, size: 13, color: gnssColor),
                  const SizedBox(width: 7),
                  Text(
                    gnssListening ? 'GNSS Monitoring Active' : 'GNSS Monitoring Stopped',
                    style: TextStyle(
                      color: gnssColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                gnssLastUpdated == null
                    ? 'Last GNSS update: Waiting...'
                    : 'Last GNSS update: ${TimeOfDay.fromDateTime(gnssLastUpdated!).format(context)}',
                style: const TextStyle(color: Color(0xFF8D9AB3), fontSize: 11),
              ),
              const SizedBox(height: 4),
              Text(
                gnssDataAgeSeconds == null
                    ? 'Data age: Waiting...'
                    : 'Data age: ${gnssDataAgeSeconds}s ago · $gnssFreshnessLabel',
                style: TextStyle(
                  color: gnssFreshnessColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Raw observations: ${measurements.length}',

                style: const TextStyle(color: Color(0xFF8D9AB3), fontSize: 11),
              ),

              const SizedBox(height: 10),
              const Divider(
                height: 1,
                color: Color(0xFF26344D),
              ),
              const SizedBox(height: 8),

              const Text(
                'RAW GNSS DATA COLLECTION',
                style: TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 7),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: rawCollectionActive
                        ? const Color(0xFF22C55E)
                        : const Color(0xFF8D9AB3),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rawCollectionActive ? 'Saving Raw GNSS Data' : 'Collection Stopped',
                    style: TextStyle(
                      color: rawCollectionActive
                          ? const Color(0xFF22C55E)
                          : const Color(0xFF8D9AB3),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              Text(
                'Saved epochs: $rawSavedEpochs',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                'Saved satellite measurements: $rawSavedMeasurements',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),

              if (rawSessionId != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Session: ${rawSessionId!.length > 12 ? rawSessionId!.substring(0, 12) : rawSessionId}',
                  style: const TextStyle(
                    color: Color(0xFF8D9AB3),
                    fontSize: 10,
                  ),
                ),
              ],

              if (rawCollectionError != null) ...[
                const SizedBox(height: 5),
                Text(
                  'Collection error: $rawCollectionError',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 10,
                  ),
                ),
              ],


              const SizedBox(height: 8),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_upload,
                    size: 13,
                    color: rawUploadError != null
                        ? const Color(0xFFEF4444)
                        : rawUploadActive
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF8D9AB3),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    rawUploadError != null
                        ? 'Backend Upload Failed'
                        : rawUploadActive
                        ? 'Uploading to Server'
                        : 'Upload Idle',
                    style: TextStyle(
                      color: rawUploadError != null
                          ? const Color(0xFFEF4444)
                          : rawUploadActive
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFF8D9AB3),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),

              if (rawUploadError != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Upload error: $rawUploadError',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 10,
                  ),
                ),
              ],

              const SizedBox(height: 4),
              Text(
                'Availability trend: $availabilityTrend',
                style: TextStyle(
                  color: availabilityTrend == 'Decreasing'
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF8D9AB3),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'History: ${measurementCountHistory.length}/20 batches',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 10,
                ),
              ),

              const SizedBox(height: 4),
              Text(
                'Weak signals (<20 dB-Hz): $weakSignalCount',
                style: TextStyle(
                  color: weakSignalCount > 0
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                averageCn0 == null
                    ? 'Average C/N₀: Waiting...'
                    : 'Average C/N₀: ${averageCn0.toStringAsFixed(1)} dB-Hz',
                style: const TextStyle(color: Color(0xFF8D9AB3), fontSize: 11),
              ),

              const SizedBox(height: 6),
              Text(
                'Avg pseudorange-rate uncertainty: '
                    '${averageRateUncertainty?.toStringAsFixed(2) ?? "N/A"} m/s',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
              Text(
                'Max pseudorange-rate uncertainty: '
                    '${maximumRateUncertainty?.toStringAsFixed(2) ?? "N/A"} m/s',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
              Text(
                'ADR valid: ${validAdrMeasurements.length}/${measurements.length}',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
              Text(
                'ADR resets: $adrResetCount | Cycle slips: $adrCycleSlipCount',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
              Text(
                'ADR half-cycle resolved: $adrHalfCycleResolvedCount',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
              Text(
                'Avg ADR uncertainty: '
                    '${averageAdrUncertainty?.toStringAsFixed(2) ?? "N/A"} m',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),


              if (gnssConditionAlerts.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Divider(
                  height: 1,
                  color: Color(0xFF26344D),
                ),
                const SizedBox(height: 6),
                const Text(
                  'GNSS CONDITION ALERTS',
                  style: TextStyle(
                    color: Color(0xFFF59E0B),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                ...gnssConditionAlerts.map(
                      (alert) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFF59E0B),
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            alert,
                            style: const TextStyle(
                              color: Color(0xFFF59E0B),
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],


              if (isLowSignal) ...[
                const SizedBox(height: 5),
                const Text(
                  'Warning: Low average signal strength',
                  style: TextStyle(
                    color: Color(0xFFF59E0B),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (discontinuities != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Clock discontinuities: $discontinuities',
                  style: const TextStyle(color: Color(0xFF8D9AB3), fontSize: 11),
                ),
              ],
              if (gnssError != null) ...[
                const SizedBox(height: 5),
                Text(
                  'GNSS error: $gnssError',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFEF4444), fontSize: 10),
                ),
              ],
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _isExpanded = false;
                    });
                  },
                  child: const Text(
                    'Close',
                    style: TextStyle(color: Color(0xFF38BDF8), fontSize: 11),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}


