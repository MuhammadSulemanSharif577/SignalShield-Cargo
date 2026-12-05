
class GnssSample {
  final int? id;
  final String sessionId;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double altitude;
  final double horizontalAccuracy;
  final double? altitudeAccuracy;
  final double speed;
  final double? speedAccuracy;
  final double heading;
  final double? headingAccuracy;
  final bool isMocked;

  const GnssSample({
    this.id,
    required this.sessionId,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.horizontalAccuracy,
    this.altitudeAccuracy,
    required this.speed,
    this.speedAccuracy,
    required this.heading,
    this.headingAccuracy,
    required this.isMocked,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'session_id': sessionId,
      'timestamp_utc': timestamp.toUtc().toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'altitude': altitude,
      'horizontal_accuracy': horizontalAccuracy,
      'altitude_accuracy': altitudeAccuracy,
      'speed': speed,
      'speed_accuracy': speedAccuracy,
      'heading': heading,
      'heading_accuracy': headingAccuracy,
      'is_mocked': isMocked ? 1 : 0,
    };
  }

  factory GnssSample.fromMap(Map<String, dynamic> map) {
    return GnssSample(
      id: map['id'] as int?,
      sessionId: map['session_id'] as String,
      timestamp: DateTime.parse(map['timestamp_utc'] as String),
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      altitude: (map['altitude'] as num).toDouble(),
      horizontalAccuracy:
      (map['horizontal_accuracy'] as num).toDouble(),
      altitudeAccuracy:
      (map['altitude_accuracy'] as num?)?.toDouble(),
      speed: (map['speed'] as num).toDouble(),
      speedAccuracy: (map['speed_accuracy'] as num?)?.toDouble(),
      heading: (map['heading'] as num).toDouble(),
      headingAccuracy:
      (map['heading_accuracy'] as num?)?.toDouble(),
      isMocked: (map['is_mocked'] as int) == 1,
    );
  }
}
