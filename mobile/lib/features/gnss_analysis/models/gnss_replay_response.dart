import 'gnss_alert_episode.dart';
import 'gnss_prediction.dart';

class GnssReplayResponse {
  final String modelVersion;
  final String algorithm;
  final int trainingRecords;
  final List<String> trainingSessions;
  final int totalRecords;
  final int anomalousRecords;
  final int persistentAlertRecords;
  final int alertEpisodeCount;
  final int persistenceThreshold;
  final double maximumRecordGapSeconds;
  final List<GnssPrediction> predictions;
  final List<GnssAlertEpisode> alertEpisodes;
  final String interpretation;

  const GnssReplayResponse({
    required this.modelVersion,
    required this.algorithm,
    required this.trainingRecords,
    required this.trainingSessions,
    required this.totalRecords,
    required this.anomalousRecords,
    required this.persistentAlertRecords,
    required this.alertEpisodeCount,
    required this.persistenceThreshold,
    required this.maximumRecordGapSeconds,
    required this.predictions,
    required this.alertEpisodes,
    required this.interpretation,
  });

  factory GnssReplayResponse.fromJson(Map<String, dynamic> json) {
    return GnssReplayResponse(
      modelVersion: json['modelVersion'] as String,
      algorithm: json['algorithm'] as String,
      trainingRecords: json['trainingRecords'] as int,
      trainingSessions: List<String>.from(
        json['trainingSessions'] as List,
      ),
      totalRecords: json['totalRecords'] as int,
      anomalousRecords: json['anomalousRecords'] as int,
      persistentAlertRecords: json['persistentAlertRecords'] as int,
      alertEpisodeCount: json['alertEpisodeCount'] as int,
      persistenceThreshold: json['persistenceThreshold'] as int,
      maximumRecordGapSeconds:
          (json['maximumRecordGapSeconds'] as num).toDouble(),
      predictions: (json['predictions'] as List)
          .map(
            (item) => GnssPrediction.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      alertEpisodes: (json['alertEpisodes'] as List)
          .map(
            (item) => GnssAlertEpisode.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      interpretation: json['interpretation'] as String,
    );
  }
}
