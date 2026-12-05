
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../viewmodels/gnss_measurement_viewmodel.dart';
import '../viewmodels/gnss_raw_collection_viewmodel.dart';

class GnssMeasurementView extends ConsumerWidget {
  const GnssMeasurementView({super.key});

  String _constellationName(int type) {
    switch (type) {
      case 1:
        return 'GPS';
      case 2:
        return 'SBAS';
      case 3:
        return 'GLONASS';
      case 4:
        return 'QZSS';
      case 5:
        return 'BeiDou';
      case 6:
        return 'Galileo';
      case 7:
        return 'IRNSS';
      default:
        return 'Unknown ($type)';
    }
  }

  Widget _infoTile(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _measurementCard(dynamic measurement) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Satellite ${measurement.svid}',
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                _constellationName(measurement.constellationType),
                style: const TextStyle(
                  color: AppColors.primaryLight,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _measurementRow(
            'C/N₀',
            '${measurement.cn0DbHz.toStringAsFixed(1)} dB-Hz',
          ),
          _measurementRow(
            'Pseudorange rate',
            '${measurement.pseudorangeRateMps.toStringAsFixed(2)} m/s',
          ),
          _measurementRow(
            'Carrier frequency',
            measurement.carrierFrequencyHz == null
                ? 'Not available'
                : '${(measurement.carrierFrequencyHz! / 1000000).toStringAsFixed(3)} MHz',
          ),
          _measurementRow(
            'Accumulated delta range',
            '${measurement.accumulatedDeltaRangeMeters.toStringAsFixed(2)} m',
          ),
          _measurementRow(
            'Measurement state',
            measurement.state.toString(),
          ),
          _measurementRow(
            'Multipath indicator',
            measurement.multipathIndicator.toString(),
          ),
        ],
      ),
    );
  }

  Widget _measurementRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.text,
        fontSize: 17,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.surfaceAlt,
          disabledForegroundColor: AppColors.muted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gnssMeasurementViewModelProvider);
    final viewModel =
    ref.read(gnssMeasurementViewModelProvider.notifier);

    final collectionState =
    ref.watch(gnssRawCollectionViewModelProvider);
    final collectionViewModel =
    ref.read(gnssRawCollectionViewModelProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        title: const Text('Raw GNSS Measurements'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _infoTile(
                    'Satellites',
                    state.measurements.length.toString(),
                  ),
                  const SizedBox(width: 12),
                  _infoTile(
                    'Status',
                    state.isListening ? 'Listening' : 'Stopped',
                  ),
                ],
              ),

              const SizedBox(height: 20),

              _actionButton(
                label: state.isListening
                    ? 'Stop Measurements'
                    : 'Start Measurements',
                icon: state.isListening
                    ? Icons.stop_rounded
                    : Icons.sensors_rounded,
                color: state.isListening
                    ? AppColors.error
                    : AppColors.primary,
                onPressed: collectionState.isCollecting
                    ? null
                    : state.isListening
                    ? viewModel.stopListening
                    : viewModel.startListening,
              ),

              const SizedBox(height: 24),

              _sectionTitle('Raw Data Collection'),
              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          collectionState.isCollecting
                              ? Icons.fiber_manual_record
                              : Icons.storage_rounded,
                          color: collectionState.isCollecting
                              ? AppColors.success
                              : AppColors.muted,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            collectionState.isCollecting
                                ? 'Recording raw GNSS data'
                                : 'Collection stopped',
                            style: const TextStyle(
                              color: AppColors.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (collectionState.sessionId != null) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Active session ID',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        collectionState.sessionId!,
                        style: const TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    Row(
                      children: [
                        _infoTile(
                          'Saved epochs',
                          collectionState.savedEpochs.toString(),
                        ),
                        const SizedBox(width: 10),
                        _infoTile(
                          'Satellite records',
                          collectionState.savedMeasurements.toString(),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    _actionButton(
                      label: collectionState.isCollecting
                          ? 'Stop Raw Collection'
                          : 'Start Raw Collection',
                      icon: collectionState.isCollecting
                          ? Icons.stop_circle_outlined
                          : Icons.fiber_manual_record,
                      color: collectionState.isCollecting
                          ? AppColors.error
                          : AppColors.success,
                      onPressed: collectionState.isCollecting
                          ? collectionViewModel.stopCollection
                          : state.isListening
                          ? collectionViewModel.startCollection
                          : null,
                    ),

                    if (!state.isListening &&
                        !collectionState.isCollecting) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Start Measurements before starting raw collection.',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],

                    if (collectionState.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        collectionState.errorMessage!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 14),

              _actionButton(
                label: 'View Saved Sessions',
                icon: Icons.history_rounded,
                color: AppColors.primary,
                onPressed: () {
                  context.push(RouteNames.gnssRawSessionHistory);
                },
              ),

              const SizedBox(height: 20),

              if (state.errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.error),
                  ),
                  child: Text(
                    state.errorMessage!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              _sectionTitle('Receiver Clock'),
              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  state.clock.isEmpty
                      ? 'Waiting for receiver clock data...'
                      : state.clock.entries
                      .map((entry) =>
                  '${entry.key}: ${entry.value}')
                      .join('\n'),
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: _sectionTitle('Satellite Measurements'),
                  ),
                  Text(
                    '${state.measurements.length} records',
                    style: const TextStyle(
                      color: AppColors.primaryLight,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              if (state.measurements.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'No raw measurements received yet.\n'
                        'Start measurements and test outdoors with a clear sky.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                )
              else
                ...state.measurements.map(_measurementCard),

              const SizedBox(height: 20),

              Text(
                state.lastUpdated == null
                    ? 'Last update: Waiting'
                    : 'Last update: ${state.lastUpdated}',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
