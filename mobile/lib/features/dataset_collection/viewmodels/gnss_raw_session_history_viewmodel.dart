
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/gnss_raw_database.dart';

class GnssRawSessionHistoryState {
  final bool isLoading;
  final List<Map<String, dynamic>> sessions;
  final String? errorMessage;

  const GnssRawSessionHistoryState({
    this.isLoading = false,
    this.sessions = const [],
    this.errorMessage,
  });

  GnssRawSessionHistoryState copyWith({
    bool? isLoading,
    List<Map<String, dynamic>>? sessions,
    String? errorMessage,
    bool clearError = false,
  }) {
    return GnssRawSessionHistoryState(
      isLoading: isLoading ?? this.isLoading,
      sessions: sessions ?? this.sessions,
      errorMessage: clearError
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}

class GnssRawSessionHistoryViewModel
    extends StateNotifier<GnssRawSessionHistoryState> {
  GnssRawSessionHistoryViewModel({
    GnssRawDatabase? database,
  })  : _database = database ?? GnssRawDatabase.instance,
        super(const GnssRawSessionHistoryState());

  final GnssRawDatabase _database;

  Future<void> loadSessions() async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
    );

    try {
      final sessions = await _database.getSessions();

      state = state.copyWith(
        isLoading: false,
        sessions: sessions,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      );
    }
  }

  Future<void> refresh() async {
    await loadSessions();
  }
}

final gnssRawSessionHistoryViewModelProvider =
StateNotifierProvider<
    GnssRawSessionHistoryViewModel,
    GnssRawSessionHistoryState>(
      (ref) => GnssRawSessionHistoryViewModel(),
);
