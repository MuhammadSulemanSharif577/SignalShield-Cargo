from datetime import datetime
from typing import Literal

from pydantic import Field, field_validator, model_validator

from app.application.schemas import APIModel


class GnssReplayRecord(APIModel):
    timestamp: datetime
    fix_type: Literal[3]
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)
    satellite_count: int = Field(ge=1, le=100)
    horizontal_accuracy_m: float = Field(ge=0, allow_inf_nan=False)
    speed_accuracy_mps: float = Field(ge=0, allow_inf_nan=False)
    velocity_down_mps: float = Field(allow_inf_nan=False)

    @field_validator("timestamp")
    @classmethod
    def require_timezone(cls, value: datetime) -> datetime:
        if value.tzinfo is None or value.utcoffset() is None:
            raise ValueError("Timestamp must include a timezone.")
        return value


class GnssReplayRequest(APIModel):
    records: list[GnssReplayRecord] = Field(min_length=1, max_length=5000)

    @model_validator(mode="after")
    def validate_timestamp_order(self):
        timestamps = [record.timestamp for record in self.records]

        for previous, current in zip(timestamps, timestamps[1:]):
            if current <= previous:
                raise ValueError(
                    "Records must have strictly increasing timestamps."
                )

        return self


class GnssPrediction(APIModel):
    timestamp: datetime
    latitude: float
    longitude: float
    classification: Literal["normal", "anomaly"]
    decision_score: float
    persistent_alert: bool


class GnssAlertEpisode(APIModel):
    episode_number: int
    started_at: datetime
    ended_at: datetime
    record_count: int
    duration_seconds: float
    median_decision_score: float


class GnssReplayResponse(APIModel):
    model_version: str
    algorithm: str
    training_records: int
    training_sessions: list[str]
    total_records: int
    anomalous_records: int
    persistent_alert_records: int
    alert_episode_count: int
    persistence_threshold: int
    maximum_record_gap_seconds: float
    predictions: list[GnssPrediction]
    alert_episodes: list[GnssAlertEpisode]
    interpretation: str
