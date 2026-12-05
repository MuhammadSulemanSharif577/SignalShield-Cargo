class GnssPrediction {
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final String classification;
  final double decisionScore;
  final bool persistentAlert;

  const GnssPrediction({
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.classification,
    required this.decisionScore,
    required this.persistentAlert,
  });

  bool get isAnomaly => classification == 'anomaly';

  factory GnssPrediction.fromJson(Map<String, dynamic> json) {
    return GnssPrediction(
      timestamp: DateTime.parse(json['timestamp'] as String),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      classification: json['classification'] as String,
      decisionScore: (json['decisionScore'] as num).toDouble(),
      persistentAlert: json['persistentAlert'] as bool,
    );
  }
}
