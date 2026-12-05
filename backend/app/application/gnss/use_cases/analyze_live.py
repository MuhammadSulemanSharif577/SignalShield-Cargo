
import math
from threading import RLock

import pandas as pd

from app.application.gnss.live_schemas import (
    GnssLiveRecord,
    GnssLiveResponse,
)
from app.domain.gnss.detector import (
    DetectionRecord,
    LivePersistenceTracker,
)
from app.infrastructure.gnss.model_loader import load_gnss_model


class AnalyzeGnssLive:
    """Runs Isolation Forest inference on individual live GNSS records."""

    def __init__(self):
        self._trackers: dict[str, LivePersistenceTracker] = {}
        self._lock = RLock()

    def execute(self, request: GnssLiveRecord) -> GnssLiveResponse:
        with self._lock:
            bundle = load_gnss_model()
            model = bundle["model"]
            features = bundle["features"]

            available_values = {
                "satellite_count": request.satellite_count,
                "horizontal_accuracy_m": request.horizontal_accuracy_m,
                "speed_accuracy_mps": request.speed_accuracy_mps,
                "velocity_down_mps": request.velocity_down_mps,
            }

            feature_data = pd.DataFrame(
                [[available_values[name] for name in features]],
                columns=features,
            )

            prediction = int(model.predict(feature_data)[0])
            score = float(model.decision_function(feature_data)[0])

            if not math.isfinite(score):
                raise RuntimeError(
                    "The GNSS model returned a non-finite decision score."
                )

            detection = DetectionRecord(
                timestamp=request.timestamp,
                is_anomaly=prediction == -1,
                decision_score=score,
            )

            tracker = self._trackers.setdefault(
                request.session_id,
                LivePersistenceTracker(),
            )

            persistent_alert = tracker.process(detection)

            return GnssLiveResponse(
                session_id=request.session_id,
                model_version=bundle.get("version", "Unknown"),
                classification=(
                    "anomaly" if detection.is_anomaly else "normal"
                ),
                decision_score=score,
                persistent_alert=persistent_alert,
                consecutive_anomalies=tracker.consecutive_anomalies,
                persistence_threshold=tracker.threshold,
                timestamp=request.timestamp,
                latitude=request.latitude,
                longitude=request.longitude,
                interpretation=(
                    "Prototype GNSS anomaly detection. An anomaly indicates "
                    "unusual receiver measurements and does not independently "
                    "confirm GNSS spoofing."
                ),
            )

    def reset_session(self, session_id: str) -> None:
        """Clear persistence history when a journey session ends."""
        with self._lock:
            self._trackers.pop(session_id, None)
