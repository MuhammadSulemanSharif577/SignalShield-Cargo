from datetime import datetime
from typing import Literal
from pydantic import AwareDatetime, Field

from app.application.schemas import APIModel


class TrackingJourney(APIModel):
    id: str
    route: str
    status: Literal["active", "delayed"]
    started_at: datetime


class TrackingLocation(APIModel):
    journey_id: str
    lat: float
    lng: float
    recorded_at: datetime
    received_at: datetime
    accuracy_meters: float | None
    speed_mps: float | None
    heading_degrees: float | None = None


class TrackingDriver(APIModel):
    driver_id: str
    driver_name: str
    vehicle_id: str | None
    vehicle_registration: str | None
    current_journey: TrackingJourney | None
    last_location: TrackingLocation | None


class TrackingSnapshot(APIModel):
    generated_at: datetime
    drivers: list[TrackingDriver]


class CurrentTrackingJourney(APIModel):
    current_journey: TrackingJourney | None


class PhoneLocationInput(APIModel):
    journey_id: str = Field(min_length=1, max_length=64)
    lat: float = Field(ge=-90, le=90, allow_inf_nan=False)
    lng: float = Field(ge=-180, le=180, allow_inf_nan=False)
    recorded_at: AwareDatetime
    accuracy_meters: float | None = Field(default=None, ge=0, allow_inf_nan=False)
    speed_mps: float | None = Field(default=None, ge=0, allow_inf_nan=False)


class PhoneLocationResult(APIModel):
    updated: bool
