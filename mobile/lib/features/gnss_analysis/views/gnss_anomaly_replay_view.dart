import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart';

import '../../../app/theme/app_colors.dart';
import '../models/gnss_prediction.dart';
import '../models/gnss_replay_response.dart';
import '../viewmodels/gnss_analysis_viewmodel.dart';

class GnssAnomalyReplayView extends ConsumerStatefulWidget {
  const GnssAnomalyReplayView({super.key});

  @override
  ConsumerState<GnssAnomalyReplayView> createState() =>
      _GnssAnomalyReplayViewState();
}

class _GnssAnomalyReplayViewState
    extends ConsumerState<GnssAnomalyReplayView> {
  Timer? _playbackTimer;
  int _currentIndex = 0;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(gnssAnalysisViewModelProvider.notifier).loadDemoReplay();
      }
    });
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  void _startPlayback(GnssReplayResponse replay) {
    if (replay.predictions.isEmpty) return;

    if (_currentIndex >= replay.predictions.length - 1) {
      setState(() => _currentIndex = 0);
    }

    _playbackTimer?.cancel();
    setState(() => _isPlaying = true);

    _playbackTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (_currentIndex >= replay.predictions.length - 1) {
          _stopPlayback();
          return;
        }

        setState(() => _currentIndex++);
      },
    );
  }

  void _stopPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = null;

    if (mounted) {
      setState(() => _isPlaying = false);
    }
  }

  void _resetPlayback() {
    _stopPlayback();
    setState(() => _currentIndex = 0);
  }

  String _formatTimestamp(DateTime value) {
    final local = value.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gnssAnalysisViewModelProvider);
    final replay = state.replay;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        title: const Text(
          'GNSS Anomaly Replay',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: _buildBody(state.isLoading, state.errorMessage, replay),
      ),
    );
  }

  Widget _buildBody(
    bool isLoading,
    String? errorMessage,
    GnssReplayResponse? replay,
  ) {
    if (isLoading && replay == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryLight),
      );
    }

    if (errorMessage != null && replay == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.error,
                size: 48,
              ),
              const SizedBox(height: 16),
              const Text(
                'Unable to load GNSS replay',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () {
                  ref
                      .read(gnssAnalysisViewModelProvider.notifier)
                      .loadDemoReplay();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (replay == null || replay.predictions.isEmpty) {
      return const Center(
        child: Text(
          'No replay records are available.',
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }

    final safeIndex = _currentIndex.clamp(0, replay.predictions.length - 1);
    final current = replay.predictions[safeIndex];

    return RefreshIndicator(
      color: AppColors.primaryLight,
      onRefresh: () async {
        _stopPlayback();
        setState(() => _currentIndex = 0);
        await ref
            .read(gnssAnalysisViewModelProvider.notifier)
            .loadDemoReplay();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildNotice(),
          const SizedBox(height: 16),
          _buildMap(replay, current),
          const SizedBox(height: 12),
          _buildPlaybackControls(replay, current),
          const SizedBox(height: 20),
          _buildSectionTitle('Replay Summary'),
          const SizedBox(height: 10),
          _buildSummaryGrid(replay),
          const SizedBox(height: 20),
          _buildSectionTitle('Current Record'),
          const SizedBox(height: 10),
          _buildCurrentRecord(current, safeIndex, replay.predictions.length),
          const SizedBox(height: 20),
          _buildSectionTitle('Alert Episodes'),
          const SizedBox(height: 10),
          _buildEpisodes(replay),
          const SizedBox(height: 20),
          _buildModelInformation(replay),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: AppColors.primaryLight),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Research demonstration using recorded Jammertest data. '
              'Detected anomalies are not independently verified GNSS '
              'spoofing events.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap(
    GnssReplayResponse replay,
    GnssPrediction current,
  ) {
    final predictions = replay.predictions;

    final routePoints = predictions
        .map(
          (prediction) => Geographic(
            lon: prediction.longitude,
            lat: prediction.latitude,
          ),
        )
        .toList();

    final ordinaryAnomalies = predictions
        .where((prediction) => prediction.isAnomaly && !prediction.persistentAlert)
        .map(_toPointFeature)
        .toList();

    final persistentAlerts = predictions
        .where((prediction) => prediction.persistentAlert)
        .map(_toPointFeature)
        .toList();

    final currentFeature = _toPointFeature(current);

    return Container(
      height: 320,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        children: [
          MapLibreMap(
            options: MapOptions(
              style: MapStyle.demo,
              initCamera: CameraUpdate.position(
                center: Geographic(
                  lon: predictions.first.longitude,
                  lat: predictions.first.latitude,
                ),
                zoom: 12,
              ),
              minZoom: 4,
              maxZoom: 18,
            ),
            layers: [
              PolylineLayer(
                polylines: [
                  Feature<LineString>(
                    geometry: LineString.from(routePoints),
                  ),
                ],
                color: const .literal(AppColors.primaryLight),
                width: const .literal(4),
              ),
              if (ordinaryAnomalies.isNotEmpty)
                MarkerLayer(
                  points: ordinaryAnomalies,
                  icon: const .iconData(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFFFA726),
                    size: 24,
                  ),
                  iconSize: const .literal(1.0),
                  iconAnchor: const .literal(IconAnchor.center),
                  iconAllowOverlap: const .literal(true),
                  iconIgnorePlacement: const .literal(true),
                ),
              if (persistentAlerts.isNotEmpty)
                MarkerLayer(
                  points: persistentAlerts,
                  icon: const .iconData(
                    Icons.warning_rounded,
                    color: AppColors.error,
                    size: 27,
                  ),
                  iconSize: const .literal(1.0),
                  iconAnchor: const .literal(IconAnchor.center),
                  iconAllowOverlap: const .literal(true),
                  iconIgnorePlacement: const .literal(true),
                ),
              MarkerLayer(
                points: [currentFeature],
                icon: const .iconData(
                  Icons.local_shipping_rounded,
                  color: AppColors.primaryLight,
                  size: 36,
                ),
                iconSize: const .literal(1.0),
                iconAnchor: const .literal(IconAnchor.center),
                iconAllowOverlap: const .literal(true),
                iconIgnorePlacement: const .literal(true),
              ),
            ],
          ),
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: AppColors.background.withOpacity(0.88),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Jammertest replay • Norway',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: AppColors.background.withOpacity(0.88),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Map requires internet',
                style: TextStyle(color: AppColors.muted, fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Feature<Point> _toPointFeature(GnssPrediction prediction) {
    return Feature<Point>(
      geometry: Point.build([
        prediction.longitude,
        prediction.latitude,
      ]),
      properties: {
        'classification': prediction.classification,
        'persistentAlert': prediction.persistentAlert,
      },
    );
  }

  Widget _buildPlaybackControls(
    GnssReplayResponse replay,
    GnssPrediction current,
  ) {
    final lastIndex = replay.predictions.length - 1;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton.filled(
                onPressed: _isPlaying
                    ? _stopPlayback
                    : () => _startPlayback(replay),
                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _resetPlayback,
                icon: const Icon(Icons.restart_alt),
                color: AppColors.text,
                tooltip: 'Reset replay',
              ),
              const Spacer(),
              Text(
                '${_currentIndex + 1} / ${replay.predictions.length}',
                style: const TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Slider(
            value: _currentIndex.toDouble(),
            min: 0,
            max: lastIndex > 0 ? lastIndex.toDouble() : 1,
            onChanged: (value) {
              _stopPlayback();
              setState(() => _currentIndex = value.round());
            },
          ),
          Row(
            children: [
              const Icon(
                Icons.access_time,
                color: AppColors.muted,
                size: 15,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _formatTimestamp(current.timestamp),
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                current.persistentAlert
                    ? 'Persistent alert'
                    : current.isAnomaly
                        ? 'Anomaly'
                        : 'Normal',
                style: TextStyle(
                  color: current.persistentAlert
                      ? AppColors.error
                      : current.isAnomaly
                          ? const Color(0xFFFFA726)
                          : AppColors.success,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.text,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildSummaryGrid(GnssReplayResponse replay) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.75,
      children: [
        _summaryCard(
          'Total records',
          replay.totalRecords.toString(),
          Icons.dataset_rounded,
          AppColors.primaryLight,
        ),
        _summaryCard(
          'Anomalies',
          replay.anomalousRecords.toString(),
          Icons.warning_amber_rounded,
          const Color(0xFFFFA726),
        ),
        _summaryCard(
          'Persistent alerts',
          replay.persistentAlertRecords.toString(),
          Icons.notification_important_rounded,
          AppColors.error,
        ),
        _summaryCard(
          'Alert episodes',
          replay.alertEpisodeCount.toString(),
          Icons.timeline_rounded,
          AppColors.success,
        ),
      ],
    );
  }

  Widget _summaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentRecord(
    GnssPrediction prediction,
    int index,
    int total,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _detailRow('Record', '${index + 1} of $total'),
          _detailRow('Latitude', prediction.latitude.toStringAsFixed(7)),
          _detailRow('Longitude', prediction.longitude.toStringAsFixed(7)),
          _detailRow(
            'Classification',
            prediction.classification.toUpperCase(),
          ),
          _detailRow(
            'Decision score',
            prediction.decisionScore.toStringAsFixed(4),
          ),
          _detailRow(
            'Persistent alert',
            prediction.persistentAlert ? 'Yes' : 'No',
          ),
          _detailRow('Timestamp', _formatTimestamp(prediction.timestamp)),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodes(GnssReplayResponse replay) {
    if (replay.alertEpisodes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'No alert episodes were returned for this replay.',
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }

    return Column(
      children: replay.alertEpisodes.map((episode) {
        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: ExpansionTile(
            iconColor: AppColors.primaryLight,
            collapsedIconColor: AppColors.muted,
            title: Text(
              'Episode ${episode.episodeNumber}',
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            subtitle: Text(
              '${episode.recordCount} records • '
              '${episode.durationSeconds.toStringAsFixed(1)} seconds',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              _detailRow('Started', _formatTimestamp(episode.startedAt)),
              _detailRow('Ended', _formatTimestamp(episode.endedAt)),
              _detailRow(
                'Median decision score',
                episode.medianDecisionScore.toStringAsFixed(4),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildModelInformation(GnssReplayResponse replay) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Model and Replay Information',
            style: TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _detailRow('Model version', replay.modelVersion),
          _detailRow('Algorithm', replay.algorithm),
          _detailRow('Training records', replay.trainingRecords.toString()),
          _detailRow(
            'Training sessions',
            replay.trainingSessions.join(', '),
          ),
          _detailRow(
            'Persistence threshold',
            '${replay.persistenceThreshold} consecutive records',
          ),
          _detailRow(
            'Maximum record gap',
            '${replay.maximumRecordGapSeconds.toStringAsFixed(1)} seconds',
          ),
          const SizedBox(height: 10),
          Text(
            replay.interpretation,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
