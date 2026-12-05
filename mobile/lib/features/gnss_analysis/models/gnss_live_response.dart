
class GnssLiveResponse {
  final String sessionId;
  final String modelVersion;
  final String classification;
  final double decisionScore;
  final bool persistentAlert;
  final int consecutiveAnomalies;
  final int persistenceThreshold;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final String interpretation;

  const GnssLiveResponse({
    required this.sessionId,
    required this.modelVersion,
    required this.classification,
    required this.decisionScore,
    required this.persistentAlert,
    required this.consecutiveAnomalies,
    required this.persistenceThreshold,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.interpretation,
  });

  bool get isAnomaly => classification == 'anomaly';

  factory GnssLiveResponse.fromJson(Map<String, dynamic> json) {
    return GnssLiveResponse(
      sessionId: json['sessionId'] as String,
      modelVersion: json['modelVersion'] as String,
      classification: json['classification'] as String,
      decisionScore: (json['decisionScore'] as num).toDouble(),
      persistentAlert: json['persistentAlert'] as bool,
      consecutiveAnomalies: json['consecutiveAnomalies'] as int,
      persistenceThreshold: json['persistenceThreshold'] as int,
      timestamp: DateTime.parse(json['timestamp'] as String),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      interpretation: json['interpretation'] as String,
    );
  }
}
