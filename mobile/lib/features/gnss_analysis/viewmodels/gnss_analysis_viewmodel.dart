
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/viewmodels/auth_viewmodel.dart';
import '../models/gnss_live_request.dart';
import '../models/gnss_live_response.dart';
import '../models/gnss_replay_response.dart';
import '../repositories/gnss_analysis_repository.dart';
import '../services/gnss_analysis_service.dart';

class GnssAnalysisState {
  final bool isLoading;
  final bool isAnalyzingLive;
  final GnssReplayResponse? replay;
  final GnssLiveResponse? liveResponse;
  final String? errorMessage;

  const GnssAnalysisState({
    this.isLoading = false,
    this.isAnalyzingLive = false,
    this.replay,
    this.liveResponse,
    this.errorMessage,
  });

  GnssAnalysisState copyWith({
    bool? isLoading,
    bool? isAnalyzingLive,
    GnssReplayResponse? replay,
    GnssLiveResponse? liveResponse,
    String? errorMessage,
    bool clearError = false,
  }) {
    return GnssAnalysisState(
      isLoading: isLoading ?? this.isLoading,
      isAnalyzingLive: isAnalyzingLive ?? this.isAnalyzingLive,
      replay: replay ?? this.replay,
      liveResponse: liveResponse ?? this.liveResponse,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class GnssAnalysisViewModel extends StateNotifier<GnssAnalysisState> {
  GnssAnalysisViewModel(this._repository)
      : super(const GnssAnalysisState());

  final GnssAnalysisRepository _repository;

  Future<void> loadDemoReplay() async {
    if (state.isLoading) return;

    state = state.copyWith(
      isLoading: true,
      clearError: true,
    );

    try {
      final replay = await _repository.getDemoReplay();

      state = state.copyWith(
        isLoading: false,
        replay: replay,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      );
    }
  }

  Future<void> analyzeLive(GnssLiveRequest request) async {
    // Avoid overlapping requests while an inference is in progress.
    if (state.isAnalyzingLive) return;

    state = state.copyWith(
      isAnalyzingLive: true,
      clearError: true,
    );

    try {
      final response = await _repository.analyzeLive(request);

      state = state.copyWith(
        isAnalyzingLive: false,
        liveResponse: response,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        isAnalyzingLive: false,
        errorMessage: error.toString(),
      );
    }
  }
}

final gnssAnalysisServiceProvider = Provider<GnssAnalysisService>((ref) {
  return GnssAnalysisService(ref.watch(authServiceProvider));
});

final gnssAnalysisRepositoryProvider =
Provider<GnssAnalysisRepository>((ref) {
  return GnssAnalysisRepository(
    ref.watch(gnssAnalysisServiceProvider),
  );
});

final gnssAnalysisViewModelProvider = StateNotifierProvider<
    GnssAnalysisViewModel,
    GnssAnalysisState
>((ref) {
  return GnssAnalysisViewModel(
    ref.watch(gnssAnalysisRepositoryProvider),
  );
});
