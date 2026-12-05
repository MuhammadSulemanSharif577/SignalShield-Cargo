
class GnssLiveRequest {
  final String sessionId;
  final DateTime timestamp;
  final int? fixType;
  final int satelliteCount;
  final double horizontalAccuracyM;
  final double speedAccuracyMps;
  final double? velocityDownMps;
  final double latitude;
  final double longitude;

  const GnssLiveRequest({
    required this.sessionId,
    required this.timestamp,
    this.fixType,
    required this.satelliteCount,
    required this.horizontalAccuracyM,
    required this.speedAccuracyMps,
    this.velocityDownMps,
    required this.latitude,
    required this.longitude,
  });

  Map<String, dynamic> toJson() {
    return {
      'session_id': sessionId,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'fix_type': fixType,
      'satellite_count': satelliteCount,
      'horizontal_accuracy_m': horizontalAccuracyM,
      'speed_accuracy_mps': speedAccuracyMps,
      'velocity_down_mps': velocityDownMps,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}
