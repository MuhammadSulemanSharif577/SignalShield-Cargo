
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../services/gnss_csv_export_service.dart';
import '../viewmodels/gnss_raw_session_history_viewmodel.dart';

class GnssRawSessionHistoryView extends ConsumerStatefulWidget {
  const GnssRawSessionHistoryView({super.key});

  @override
  ConsumerState<GnssRawSessionHistoryView> createState() =>
      _GnssRawSessionHistoryViewState();
}

class _GnssRawSessionHistoryViewState
    extends ConsumerState<GnssRawSessionHistoryView> {

  final GnssCsvExportService _csvExportService =
  GnssCsvExportService();


  Future<void> _exportSession(String sessionId) async {
    try {
      await _csvExportService.shareCsv(sessionId);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV export failed: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }


  @override
  void initState() {
    super.initState();

    Future.microtask(
          () => ref
          .read(gnssRawSessionHistoryViewModelProvider.notifier)
          .loadSessions(),
    );
  }

  String _formatDate(String? value) {
    if (value == null) return 'Not available';

    final date = DateTime.tryParse(value);
    if (date == null) return value;

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildInfo(String label, String value) {
    return Expanded(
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
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionCard(Map<String, dynamic> session) {
    final sessionId = session['session_id']?.toString() ?? '';
    final status = session['status']?.toString() ?? 'unknown';
    final epochs = (session['total_epochs'] as num?)?.toInt() ?? 0;
    final measurements =
        (session['total_measurements'] as num?)?.toInt() ?? 0;

    final isCompleted = status == 'completed';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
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
              const Icon(
                Icons.satellite_alt,
                color: AppColors.primaryLight,
                size: 22,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Raw GNSS Session',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? AppColors.success.withValues(alpha: 0.15)
                      : AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    color: isCompleted
                        ? AppColors.success
                        : AppColors.primaryLight,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            sessionId,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Started: ${_formatDate(session['start_time']?.toString())}',
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Ended: ${_formatDate(session['end_time']?.toString())}',
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _buildInfo('Saved Epochs', epochs.toString()),
              _buildInfo(
                'Satellite Records',
                measurements.toString(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: epochs == 0
                  ? null
                  : () => _exportSession(sessionId),
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Export CSV'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryLight,
                side: const BorderSide(
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gnssRawSessionHistoryViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        title: const Text('Raw GNSS Session History'),
        actions: [
          IconButton(
            onPressed: state.isLoading
                ? null
                : () => ref
                .read(
              gnssRawSessionHistoryViewModelProvider.notifier,
            )
                .refresh(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh sessions',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref
            .read(gnssRawSessionHistoryViewModelProvider.notifier)
            .refresh(),
        child: _buildBody(state),
      ),
    );
  }

  Widget _buildBody(GnssRawSessionHistoryState state) {
    if (state.isLoading && state.sessions.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state.errorMessage != null && state.sessions.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Center(
            child: Text(
              'Failed to load sessions:\n${state.errorMessage}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      );
    }

    if (state.sessions.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 140),
          Icon(
            Icons.satellite_alt,
            color: AppColors.muted,
            size: 55,
          ),
          SizedBox(height: 16),
          Center(
            child: Text(
              'No GNSS sessions found',
              style: TextStyle(
                color: AppColors.text,
                fontSize: 16,
              ),
            ),
          ),
          SizedBox(height: 8),
          Center(
            child: Text(
              'Start a raw GNSS collection to save data.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Recorded Sessions (${state.sessions.length})',
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ...state.sessions.map(_buildSessionCard),
      ],
    );
  }
}
