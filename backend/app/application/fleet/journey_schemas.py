from typing import Literal

from pydantic import AwareDatetime, Field, model_validator

from app.application.schemas import APIModel


class JourneyStop(APIModel):
    name: str = Field(min_length=1, max_length=150)
    address: str = Field(min_length=1, max_length=300)
    lat: float = Field(ge=-90, le=90, allow_inf_nan=False)
    lng: float = Field(ge=-180, le=180, allow_inf_nan=False)
    instructions: str = Field(default="", max_length=500)


class JourneyStops(APIModel):
    pickup: JourneyStop
    delivery: JourneyStop

    @model_validator(mode="after")
    def distinct_pins(self):
        if (self.pickup.lat, self.pickup.lng) == (self.delivery.lat, self.delivery.lng):
            raise ValueError("Pickup and delivery must use different map pins.")
        return self


class JourneyInput(JourneyStops):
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
