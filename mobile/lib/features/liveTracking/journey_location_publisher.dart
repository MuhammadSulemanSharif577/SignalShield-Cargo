import 'package:geolocator/geolocator.dart';

import '../../core/network/api_config.dart';
import '../authentication/services/auth_service.dart';

/// Publishes best-effort phone fixes for one explicit journey, not raw GNSS.
class JourneyLocationPublisher {
  JourneyLocationPublisher(this._auth, this.journeyId);

  final AuthService _auth;
  final String journeyId;
  final _sinceAttempt = Stopwatch();
  bool _sending = false;

  static Future<String?> currentJourneyId(AuthService auth) async {
    final response = await auth.getJson(ApiConfig.currentTrackingJourneyEndpoint);
    final journey = response['currentJourney'];
    if (response.containsKey('currentJourney') && journey == null) return null;
    if (journey is Map && journey['id'] is String &&
        (journey['id'] as String).isNotEmpty) {
      return journey['id'] as String;
    }
    throw const FormatException('Invalid current journey response.');
  }

  /// Returns true if the server acknowledged a fix; skips overlapping attempts.
  Future<bool> publish(Position position) async {
    if (_sending || (_sinceAttempt.isRunning &&
        _sinceAttempt.elapsed < const Duration(seconds: 10))) {
      return false;
    }
    _sending = true;
    _sinceAttempt
      ..reset()
      ..start();
    try {
      final response = await _auth.postJson(ApiConfig.trackingLocationsEndpoint, {
        'journeyId': journeyId,
        'lat': position.latitude,
        'lng': position.longitude,
        'recordedAt': position.timestamp.toUtc().toIso8601String(),
        'accuracyMeters': _nonnegative(position.accuracy),
        'speedMps': _nonnegative(position.speed),
      });
      if (response['updated'] is! bool) {
        throw const FormatException('Invalid fleet location acknowledgement.');
      }
      return true;
    } finally {
      _sending = false;
    }
  }

  static double? _nonnegative(double value) =>
      value.isFinite && value >= 0 ? value : null;
}
