
import '../../../core/network/api_config.dart';
import '../../authentication/services/auth_service.dart';
import '../models/gnss_live_request.dart';
import '../models/gnss_live_response.dart';
import '../models/gnss_replay_response.dart';

class GnssAnalysisService {
  GnssAnalysisService(this._authService);

  final AuthService _authService;

  Future<GnssReplayResponse> getDemoReplay() async {
    final response = await _authService.getJson(
      ApiConfig.gnssDemoReplayEndpoint,
    );

    return GnssReplayResponse.fromJson(response);
  }

  Future<GnssLiveResponse> analyzeLive(
      GnssLiveRequest request,
      ) async {
    final response = await _authService.postJson(
      ApiConfig.gnssLiveAnalysisEndpoint,
      request.toJson(),
    );

    return GnssLiveResponse.fromJson(response);
  }
}
