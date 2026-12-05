
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/services/auth_service.dart';
import '../../authentication/viewmodels/auth_viewmodel.dart';
import '../services/gnss_raw_collection_service.dart';
import '../services/gnss_raw_database.dart';
import '../services/gnss_raw_upload_service.dart';

class GnssRawCollectionState {
  final bool isCollecting;
  final bool isUploading;
  final String? sessionId;
  final String? errorMessage;
  final String? uploadErrorMessage;
  final int savedEpochs;
  final int savedMeasurements;

  const GnssRawCollectionState({
    this.isCollecting = false,
    this.isUploading = false,
    this.sessionId,
    this.errorMessage,
    this.uploadErrorMessage,
    this.savedEpochs = 0,
    this.savedMeasurements = 0,
  });

  GnssRawCollectionState copyWith({
    bool? isCollecting,
    bool? isUploading,
    String? sessionId,
    bool clearSessionId = false,
    String? errorMessage,
    bool clearError = false,
    String? uploadErrorMessage,
    bool clearUploadError = false,
    int? savedEpochs,
    int? savedMeasurements,
  }) {
    return GnssRawCollectionState(
      isCollecting: isCollecting ?? this.isCollecting,
      isUploading: isUploading ?? this.isUploading,
      sessionId: clearSessionId ? null : sessionId ?? this.sessionId,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      uploadErrorMessage: clearUploadError
          ? null
          : uploadErrorMessage ?? this.uploadErrorMessage,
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
    GnssRawUploadService? uploadService,
  })  : _collectionService =
      collectionService ?? GnssRawCollectionService(),
        _database = database ?? GnssRawDatabase.instance,
        _uploadService = uploadService ??
            GnssRawUploadService(authService: AuthService()),
        super(const GnssRawCollectionState()) {
    _collectionService.onProgress = _updateProgress;
  }

  final GnssRawCollectionService _collectionService;
  final GnssRawDatabase _database;
  final GnssRawUploadService _uploadService;

  Future<void>? _uploadTask;

  void _updateProgress(int epochs, int measurements) {
    if (!mounted) return;

    state = state.copyWith(
      savedEpochs: epochs,
      savedMeasurements: measurements,
    );

    // Upload automatically after every 10 saved epochs.
    if (epochs > 0 && epochs % 10 == 0) {
      final sessionId = state.sessionId;

      if (sessionId != null) {
        _uploadPendingSession(sessionId);
      }
    }
  }

  Future<void> _uploadPendingSession(String sessionId) async {
    final activeTask = _uploadTask;

    if (activeTask != null) {
      await activeTask;
      return;
    }

    final task = _performUpload(sessionId);
    _uploadTask = task;

    try {
      await task;
    } finally {
      if (identical(_uploadTask, task)) {
        _uploadTask = null;
      }
    }
  }

  Future<void> _performUpload(String sessionId) async {
    if (mounted) {
      state = state.copyWith(
        isUploading: true,
        clearUploadError: true,
      );
    }

    try {
      await _uploadService.uploadPendingSession(sessionId);

      if (mounted) {
        state = state.copyWith(
          isUploading: false,
          clearUploadError: true,
        );
      }
    } catch (error) {
      if (mounted) {
        state = state.copyWith(
          isUploading: false,
          uploadErrorMessage: error.toString(),
        );
      }
    }
  }

  Future<void> startCollection() async {
    if (state.isCollecting) return;

    state = state.copyWith(
      clearError: true,
      clearUploadError: true,
    );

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
        // Upload any remaining epochs after collection has stopped.
        await _uploadPendingSession(sessionId);

        final summary = await _database.getSessionSummary(sessionId);

        if (!mounted) return;

        state = state.copyWith(
          isCollecting: false,
          clearSessionId: true,
          savedEpochs: summary['epochs'] ?? 0,
          savedMeasurements: summary['measurements'] ?? 0,
          clearError: true,
        );
      } else {
        state = state.copyWith(isCollecting: false);
      }
    } catch (error) {
      if (!mounted) return;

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
      (ref) {
    return GnssRawCollectionViewModel(
      uploadService: GnssRawUploadService(
        authService: ref.watch(authServiceProvider),
      ),
    );
  },
);
