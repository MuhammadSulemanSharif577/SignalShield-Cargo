
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/gnss_raw_collection_service.dart';
import '../services/gnss_raw_database.dart';

class GnssRawCollectionState {
  final bool isCollecting;
  final String? sessionId;
  final String? errorMessage;
  final int savedEpochs;
  final int savedMeasurements;

  const GnssRawCollectionState({
    this.isCollecting = false,
    this.sessionId,
    this.errorMessage,
    this.savedEpochs = 0,
    this.savedMeasurements = 0,
  });

  GnssRawCollectionState copyWith({
    bool? isCollecting,
    String? sessionId,
    bool clearSessionId = false,
    String? errorMessage,
    bool clearError = false,
    int? savedEpochs,
    int? savedMeasurements,
  }) {
    return GnssRawCollectionState(
      isCollecting: isCollecting ?? this.isCollecting,
      sessionId: clearSessionId ? null : sessionId ?? this.sessionId,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      savedEpochs: savedEpochs ?? this.savedEpochs,
      savedMeasurements:
      savedMeasurements ?? this.savedMeasurements,
    );
  }
}

class GnssRawCollectionViewModel
    extends StateNotifier<GnssRawCollectionState> {
  GnssRawCollectionViewModel({
    GnssRawCollectionService? collectionService,
    GnssRawDatabase? database,
  })  : _collectionService =
      collectionService ?? GnssRawCollectionService(),
        _database = database ?? GnssRawDatabase.instance,
        super(const GnssRawCollectionState()) {
    _collectionService.onProgress = _updateProgress;
  }

  final GnssRawCollectionService _collectionService;
  final GnssRawDatabase _database;

  void _updateProgress(int epochs, int measurements) {
    if (!mounted) return;

    state = state.copyWith(
      savedEpochs: epochs,
      savedMeasurements: measurements,
    );
  }

  Future<void> startCollection() async {
    if (state.isCollecting) return;

    state = state.copyWith(clearError: true);

    try {
      final sessionId = await _collectionService.startCollection();

      state = state.copyWith(
        isCollecting: true,
        sessionId: sessionId,
        savedEpochs: 0,
        savedMeasurements: 0,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        errorMessage: error.toString(),
      );
    }
  }

  Future<void> stopCollection() async {
    if (!state.isCollecting) return;

    final sessionId = state.sessionId;

    try {
      await _collectionService.stopCollection();

      if (sessionId != null) {
        final summary =
        await _database.getSessionSummary(sessionId);

        state = state.copyWith(
          isCollecting: false,
          clearSessionId: true,
          savedEpochs: summary['epochs'] ?? 0,
          savedMeasurements: summary['measurements'] ?? 0,
          clearError: true,
        );
      }
    } catch (error) {
      state = state.copyWith(
        isCollecting: false,
        clearSessionId: true,
        errorMessage: error.toString(),
      );
    }
  }

  @override
  void dispose() {
    _collectionService.onProgress = null;
    _collectionService.dispose();
    super.dispose();
  }
}

final gnssRawCollectionViewModelProvider =
StateNotifierProvider<
    GnssRawCollectionViewModel,
    GnssRawCollectionState>(
      (ref) => GnssRawCollectionViewModel(),
);
