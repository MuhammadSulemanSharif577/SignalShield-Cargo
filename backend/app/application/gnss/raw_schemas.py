from datetime import datetime

from pydantic import Field, field_validator, model_validator

from app.application.schemas import APIModel


class GnssRawMeasurementInput(APIModel):
    svid: int = Field(ge=1, le=1000)
    constellation_type: int = Field(ge=0, le=10)
    time_offset_nanos: float = Field(allow_inf_nan=False)
    state: int = Field(ge=0)
    cn0_db_hz: float = Field(ge=0, allow_inf_nan=False)

    pseudorange_rate_mps: float = Field(allow_inf_nan=False)
    pseudorange_rate_uncertainty_mps: float = Field(
        ge=0,
        allow_inf_nan=False,
    )

    accumulated_delta_range_state: int = Field(ge=0)
    accumulated_delta_range_m: float = Field(allow_inf_nan=False)
    accumulated_delta_range_uncertainty_m: float = Field(
        ge=0,
        allow_inf_nan=False,
    )

    carrier_frequency_hz: float | None = Field(
        default=None,
        gt=0,
        allow_inf_nan=False,
    )

    received_sv_time_nanos: int = Field(ge=0)
    received_sv_time_uncertainty_nanos: int = Field(ge=0)
    multipath_indicator: int = Field(ge=0)


class GnssRawEpochInput(APIModel):
    client_epoch_id: int = Field(ge=1)

    timestamp: datetime

    clock_time_nanos: int | None = None
    full_bias_nanos: int | None = None
    bias_nanos: float | None = Field(default=None, allow_inf_nan=False)
    drift_nanos_per_second: float | None = Field(
        default=None,
        allow_inf_nan=False,
    )

    hardware_clock_discontinuity_count: int | None = Field(
        default=None,
        ge=0,
    )

    event_elapsed_realtime_nanos: int | None = Field(default=None, ge=0)

    location_elapsed_realtime_nanos: int | None = Field(default=None, ge=0)
    location_timestamp_ms: int | None = Field(default=None, ge=0)

    location_latitude: float | None = Field(
        default=None,
        ge=-90,
        le=90,
        allow_inf_nan=False,
    )
    location_longitude: float | None = Field(
        default=None,
        ge=-180,
        le=180,
        allow_inf_nan=False,
    )
    location_altitude: float | None = Field(
        default=None,
        allow_inf_nan=False,
    )
    location_horizontal_accuracy_m: float | None = Field(
        default=None,
        ge=0,
        allow_inf_nan=False,
    )
    location_speed_mps: float | None = Field(
        default=None,
        allow_inf_nan=False,
    )
    location_speed_accuracy_mps: float | None = Field(
        default=None,
        ge=0,
        allow_inf_nan=False,
    )
    location_satellite_count: int | None = Field(default=None, ge=0)
    location_time_difference_nanos: int | None = Field(default=None, ge=0)

    measurements: list[GnssRawMeasurementInput] = Field(
        min_length=1,
        max_length=100,
    )

    @field_validator("timestamp")
    @classmethod
    def require_timezone(cls, value: datetime) -> datetime:
        if value.tzinfo is None or value.utcoffset() is None:
            raise ValueError("Timestamp must include a timezone.")
        return value


class GnssRawBatchRequest(APIModel):
    session_id: str = Field(min_length=1, max_length=128)
    journey_id: str | None = Field(default=None, min_length=1, max_length=64)
    session_start_time: datetime

    epochs: list[GnssRawEpochInput] = Field(
        min_length=1,
        max_length=50,
    )

    @field_validator("session_start_time")
    @classmethod
    def require_timezone(cls, value: datetime) -> datetime:
        if value.tzinfo is None or value.utcoffset() is None:
            raise ValueError("Session start time must include a timezone.")
        return value

    @model_validator(mode="after")
    def require_unique_epoch_ids(self):
        identifiers = [epoch.client_epoch_id for epoch in self.epochs]
        if len(identifiers) != len(set(identifiers)):
            raise ValueError("A batch cannot contain duplicate epoch IDs.")
        return self


class GnssRawBatchResponse(APIModel):
    session_id: str
    received_epochs: int
    inserted_epochs: int
    duplicate_epochs: int
    inserted_measurements: int
    acknowledged_epoch_ids: list[int]
