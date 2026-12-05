
import '../../../core/network/api_config.dart';
import '../../authentication/services/auth_service.dart';
import 'gnss_raw_database.dart';

class GnssRawUploadService {
  GnssRawUploadService({
    required AuthService authService,
    GnssRawDatabase? database,
  })  : _authService = authService,
        _database = database ?? GnssRawDatabase.instance;

  final AuthService _authService;
  final GnssRawDatabase _database;

  static const int _batchSize = 50;

  // Prevents overlapping uploads from this service instance.
  Future<void>? _activeUpload;

  Future<void> uploadPendingSession(String sessionId) async {
    if (_activeUpload != null) {
      return _activeUpload!;
    }

    final operation = _uploadSession(sessionId);
    _activeUpload = operation;

    try {
      await operation;
    } finally {
      if (identical(_activeUpload, operation)) {
        _activeUpload = null;
      }
    }
  }

  Future<void> _uploadSession(String sessionId) async {
    final sessionStartTime =
    await _database.getSessionStartTime(sessionId);

    if (sessionStartTime == null) {
      throw StateError(
        'GNSS collection session was not found: $sessionId',
      );
    }

    while (true) {
      final epochs = await _database.getPendingEpochBatch(
        sessionId: sessionId,
        limit: _batchSize,
      );

      if (epochs.isEmpty) {
        return;
      }

      final response = await _authService.postJson(
        ApiConfig.gnssRawBatchUploadEndpoint,
        {
          'sessionId': sessionId,
          'sessionStartTime': sessionStartTime,
          'epochs': epochs,
        },
      );

      final acknowledgedValues =
      response['acknowledgedEpochIds'];

      if (acknowledgedValues is! List) {
        throw const FormatException(
          'Backend response does not contain acknowledgedEpochIds.',
        );
      }

      final acknowledgedIds = acknowledgedValues
          .map((value) {
        if (value is! num) {
          throw const FormatException(
            'Invalid acknowledged epoch ID in backend response.',
          );
        }

        return value.toInt();
      })
          .toSet();

      final submittedIds = epochs
          .map((epoch) => epoch['clientEpochId'] as int)
          .toSet();

      if (acknowledgedIds.isEmpty ||
          !submittedIds.containsAll(acknowledgedIds)) {
        throw const FormatException(
          'Backend returned invalid or empty epoch acknowledgements.',
        );
      }

      await _database.acknowledgeUploadedEpochs(
        acknowledgedIds.toList(),
      );
    }
  }
}
