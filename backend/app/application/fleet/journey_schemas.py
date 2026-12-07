from typing import Literal

from pydantic import AwareDatetime, Field

from app.application.schemas import APIModel


class JourneyInput(APIModel):
    route: str = Field(min_length=1, max_length=500)
    driver_id: str = Field(min_length=1, max_length=64)
    vehicle_id: str = Field(min_length=1, max_length=64)
    planned_at: AwareDatetime | None = None


class JourneyAction(APIModel):
    action: Literal["start", "complete", "cancel"]


class DriverJourneyAction(APIModel):
    action: Literal["start", "complete"]


class JourneyDriverOption(APIModel):
    id: str
    name: str


class JourneyVehicleOption(APIModel):
    id: str
    registration: str
    model: str
    driver_id: str | None


class JourneyOptions(APIModel):
    drivers: list[JourneyDriverOption]
    vehicles: list[JourneyVehicleOption]
