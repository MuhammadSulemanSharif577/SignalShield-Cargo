import math

import pandas as pd

from app.application.gnss.schemas import (
    GnssAlertEpisode,
    GnssPrediction,
    GnssReplayRequest,
    GnssReplayResponse,
)
from app.domain.gnss.detector import (
    DetectionRecord,
    apply_persistence,
)
from app.infrastructure.gnss.model_loader import load_gnss_model


class AnalyzeGnssReplay:
    def execute(
        self,
        request: GnssReplayRequest,
    ) -> GnssReplayResponse:
        bundle = load_gnss_model()
        model = bundle["model"]
        features = bundle["features"]

        records = request.records

        feature_data = pd.DataFrame(
            [
                {
                    "satellite_count": record.satellite_count,
                    "horizontal_accuracy_m": record.horizontal_accuracy_m,
                    "speed_accuracy_mps": record.speed_accuracy_mps,
                    "velocity_down_mps": record.velocity_down_mps,
                }
                for record in records
            ],
            columns=features,
        )

        predictions = model.predict(feature_data)
        scores = model.decision_function(feature_data)

        if len(predictions) != len(records) or len(scores) != len(records):
            raise RuntimeError(
                "The GNSS model returned an unexpected number of predictions."
            )

        if not all(math.isfinite(float(score)) for score in scores):
            raise RuntimeError(
                "The GNSS model returned a non-finite decision score."
            )

        detection_records = [
            DetectionRecord(
                timestamp=record.timestamp,
                is_anomaly=int(prediction) == -1,
                decision_score=float(score),
            )
            for record, prediction, score in zip(
                records,
                predictions,
                scores,
            )
        ]

        persistent_flags, episodes = apply_persistence(
            detection_records
        )

        prediction_views = [
            GnssPrediction(
                timestamp=record.timestamp,
                latitude=record.latitude,
                longitude=record.longitude,
                classification=(
                    "anomaly" if detection.is_anomaly else "normal"
                ),
                decision_score=detection.decision_score,
                persistent_alert=persistent,
            )
            for record, detection, persistent in zip(
                records,
                detection_records,
                persistent_flags,
            )
        ]

        episode_views = [
            GnssAlertEpisode(
                episode_number=episode.episode_number,
                started_at=episode.started_at,
                ended_at=episode.ended_at,
                record_count=episode.record_count,
                duration_seconds=episode.duration_seconds,
                median_decision_score=episode.median_decision_score,
            )
            for episode in episodes
        ]

        return GnssReplayResponse(
            model_version=bundle.get("version", "Unknown"),
            algorithm=bundle["algorithm"],
            training_records=bundle.get("training_records", 0),
            training_sessions=bundle.get("training_sessions", []),
            total_records=len(records),
            anomalous_records=sum(
                detection.is_anomaly for detection in detection_records
            ),
            persistent_alert_records=sum(persistent_flags),
            alert_episode_count=len(episode_views),
            persistence_threshold=5,
            maximum_record_gap_seconds=2.0,
            predictions=prediction_views,
            alert_episodes=episode_views,
            interpretation=(
                "Prototype GNSS anomaly analysis. Anomaly decisions and "
                "persistent alerts indicate unusual receiver measurements; "
                "they do not independently confirm GNSS spoofing."
            ),
        )
