class GnssAlertEpisode {
  final int episodeNumber;
  final DateTime startedAt;
  final DateTime endedAt;
  final int recordCount;
  final double durationSeconds;
  final double medianDecisionScore;

  const GnssAlertEpisode({
    required this.episodeNumber,
    required this.startedAt,
    required this.endedAt,
    required this.recordCount,
    required this.durationSeconds,
    required this.medianDecisionScore,
  });

  factory GnssAlertEpisode.fromJson(Map<String, dynamic> json) {
    return GnssAlertEpisode(
      episodeNumber: json['episodeNumber'] as int,
      startedAt: DateTime.parse(json['startedAt'] as String),
      endedAt: DateTime.parse(json['endedAt'] as String),
      recordCount: json['recordCount'] as int,
      durationSeconds: (json['durationSeconds'] as num).toDouble(),
      medianDecisionScore:
          (json['medianDecisionScore'] as num).toDouble(),
    );
  }
}
