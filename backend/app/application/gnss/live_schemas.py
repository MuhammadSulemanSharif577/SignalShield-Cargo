
from datetime import datetime
from typing import Literal

from pydantic import Field, field_validator

from app.application.schemas import APIModel


class GnssLiveRecord(APIModel):
    session_id: str = Field(min_length=1, max_length=128)
    timestamp: datetime
    fix_type: Literal[2, 3] | None = None

    satellite_count: int = Field(ge=1, le=100)
    horizontal_accuracy_m: float = Field(
        ge=0,
        allow_inf_nan=False,
    )
    speed_accuracy_mps: float = Field(
        ge=0,
        allow_inf_nan=False,
    )
    velocity_down_mps: float | None = Field(
        default=None,
        allow_inf_nan=False,
    )

    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)

    @field_validator("timestamp")
    @classmethod
    def require_timezone(cls, value: datetime) -> datetime:
        if value.tzinfo is None or value.utcoffset() is None:
            raise ValueError("Timestamp must include a timezone.")
        return value


class GnssLiveResponse(APIModel):
    session_id: str
    model_version: str
    classification: Literal["normal", "anomaly"]
    decision_score: float
    persistent_alert: bool
    consecutive_anomalies: int
    persistence_threshold: int
    timestamp: datetime
    latitude: float
    longitude: float

    interpretation: str
