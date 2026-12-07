class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.100.10:8000/api/v1',
  );

  static const String loginEndpoint = '/auth/login';
  static const String currentUserEndpoint = '/auth/me';
  static const String changePasswordEndpoint = '/auth/change-password';
  static const String logoutEndpoint = '/auth/logout';
  static const String gnssDemoReplayEndpoint = '/gnss/demo/replay';
  static const String gnssLiveAnalysisEndpoint = '/gnss/analyze/live';
  static const String gnssRawBatchUploadEndpoint = '/gnss/raw/batches';
  static const String currentTrackingJourneyEndpoint = '/tracking/me/journey';
  static const String trackingLocationsEndpoint = '/tracking/me/locations';
  static const String journeyAssignmentsEndpoint = '/tracking/me/assignments';
}
