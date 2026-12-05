
from functools import lru_cache
from pathlib import Path

import joblib
from sklearn.ensemble import IsolationForest

from app.core.config import settings


V1_FEATURES = [
    "satellite_count",
    "horizontal_accuracy_m",
    "speed_accuracy_mps",
    "velocity_down_mps",
]

V2_FEATURES = [
    "satellite_count",
    "horizontal_accuracy_m",
    "speed_accuracy_mps",
]

SUPPORTED_FEATURE_SETS = [V1_FEATURES, V2_FEATURES]


class GnssModelLoadError(RuntimeError):
    """Raised when the GNSS anomaly model cannot be loaded safely."""


@lru_cache(maxsize=1)
def load_gnss_model() -> dict:
    backend_root = Path(__file__).resolve().parents[3]
    configured_path = Path(settings.GNSS_MODEL_PATH)

    model_path = (
        configured_path
        if configured_path.is_absolute()
        else backend_root / configured_path
    )

    if not model_path.is_file():
        raise GnssModelLoadError(
            f"GNSS model file was not found: {model_path}"
        )

    try:
        bundle = joblib.load(model_path)
    except Exception as exc:
        raise GnssModelLoadError(
            "The GNSS model bundle could not be loaded."
        ) from exc

    if not isinstance(bundle, dict):
        raise GnssModelLoadError("Invalid GNSS model bundle format.")

    if bundle.get("algorithm") != "IsolationForest":
        raise GnssModelLoadError("Unexpected GNSS model algorithm.")

    features = bundle.get("features")

    if features not in SUPPORTED_FEATURE_SETS:
        raise GnssModelLoadError(
            "The GNSS model feature list is not supported."
        )

    model = bundle.get("model")

    if not isinstance(model, IsolationForest):
        raise GnssModelLoadError(
            "The loaded estimator is not an Isolation Forest."
        )

    if not callable(getattr(model, "predict", None)):
        raise GnssModelLoadError("The GNSS model has no predict method.")

    if not callable(getattr(model, "decision_function", None)):
        raise GnssModelLoadError(
            "The GNSS model has no decision_function method."
        )

    if getattr(model, "n_features_in_", None) != len(features):
        raise GnssModelLoadError(
            "The estimator feature count does not match its feature list."
        )

    return bundle
