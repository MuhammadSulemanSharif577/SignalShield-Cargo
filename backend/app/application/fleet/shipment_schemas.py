from datetime import datetime
from typing import Literal

from pydantic import Field, field_validator, model_validator

from app.application.fleet.journey_schemas import JourneyStop, JourneyStops
from app.application.schemas import APIModel


class ShipmentInput(JourneyStops):
    reference: str = Field(min_length=1, max_length=64, pattern=r"^[A-Za-z0-9][A-Za-z0-9._/-]*$")
    cargo: str = Field(min_length=1, max_length=300)
    package_count: int = Field(ge=1, le=1_000_000, strict=True)
    weight_kg: float | None = Field(default=None, gt=0, le=1_000_000, allow_inf_nan=False)
    handling_notes: str | None = Field(default=None, max_length=1000)

    @field_validator("reference")
    @classmethod
    def uppercase_reference(cls, value):
        return value.upper()


class ShipmentAssignment(APIModel):
    journey_id: str | None = Field(min_length=1, max_length=64)


class ShipmentAction(APIModel):
    action: Literal["ready", "load", "unload", "deliver", "exception", "cancel"]
    note: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def require_exception_reason(self):
        if self.action == "exception" and not self.note:
            raise ValueError("An exception reason is required.")
        return self


class ShipmentLoad(APIModel):
    shipment_ids: list[str] = Field(min_length=1, max_length=100)


class ShipmentJourney(APIModel):
    id: str
    route: str
    status: str
    planned_at: datetime | None


class ShipmentView(APIModel):
    id: str
    reference: str | None
    cargo: str | None
    package_count: int | None
    pickup: JourneyStop | None
    delivery: JourneyStop | None
    weight_kg: float | None
    handling_notes: str | None
    status: str
    journey: ShipmentJourney | None
    updated_at: datetime


class ShipmentEvent(APIModel):
    id: int
    action: str
    status: str
    actor: str
    note: str | None
    at: datetime


class ShipmentDetail(ShipmentView):
    events: list[ShipmentEvent]
