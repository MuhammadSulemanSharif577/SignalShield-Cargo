
import '../models/gnss_live_request.dart';
import '../models/gnss_live_response.dart';
import '../models/gnss_replay_response.dart';
import '../services/gnss_analysis_service.dart';

class GnssAnalysisRepository {
  GnssAnalysisRepository(this._service);

  final GnssAnalysisService _service;

  Future<GnssReplayResponse> getDemoReplay() {
    return _service.getDemoReplay();
  }

  Future<GnssLiveResponse> analyzeLive(
      GnssLiveRequest request,
      ) {
    return _service.analyzeLive(request);
  }
}
