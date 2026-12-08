from uuid import uuid4

from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.application.fleet.journey_schemas import (
    JourneyAction, JourneyDriverOption, JourneyInput, JourneyOptions, JourneyStops, JourneyVehicleOption,
)
from app.application.fleet.schemas import JourneyRef
from app.core.errors import APIError
from app.core.time import aware, utcnow
from app.infrastructure.database.models.fleet_model import DriverModel, JourneyModel, VehicleModel
from app.infrastructure.repositories.shipment_repository import compatible, open_manifest, sync_journey_shipments

ONGOING = ("active", "delayed")


class SQLAlchemyJourneyRepository:
    def __init__(self, db: Session):
        self.db = db

    @staticmethod
    def _view(journey: JourneyModel, name: str, registration: str) -> JourneyRef:
        return JourneyRef(
            id=journey.id, driver_id=journey.driver_id, vehicle_id=journey.vehicle_id,
            route=journey.route, status=journey.status, planned_at=aware(journey.planned_at),
            started_at=aware(journey.started_at), ended_at=aware(journey.ended_at),
            driver_name=name, vehicle_registration=registration,
            pickup=journey.pickup, delivery=journey.delivery,
        )

    @staticmethod
    def _query():
        return (select(JourneyModel, DriverModel.name, VehicleModel.registration)
                .join(DriverModel, DriverModel.id == JourneyModel.driver_id)
                .join(VehicleModel, VehicleModel.id == JourneyModel.vehicle_id))

    def list(self) -> list[JourneyRef]:
        rows = self.db.execute(self._query().order_by(JourneyModel.planned_at.desc(), JourneyModel.id))
        return [self._view(*row) for row in rows]

    def driver_assignments(self, driver_id: str) -> list[JourneyRef]:
        rows = self.db.execute(self._query().where(
            JourneyModel.driver_id == driver_id,
            DriverModel.status == "active",
            JourneyModel.status.in_(("scheduled", *ONGOING)),
        ).order_by((JourneyModel.status == "scheduled"), JourneyModel.planned_at, JourneyModel.id))
        return [self._view(*row) for row in rows]

    def get(self, journey_id: str) -> JourneyRef:
        row = self.db.execute(self._query().where(JourneyModel.id == journey_id)).one_or_none()
        if row is None:
            raise APIError(404, "not_found", "Journey not found.")
        return self._view(*row)

    def options(self) -> JourneyOptions:
        drivers = self.db.execute(select(DriverModel.id, DriverModel.name)
                                  .where(DriverModel.status == "active").order_by(DriverModel.name, DriverModel.id))
        vehicles = self.db.execute(select(VehicleModel.id, VehicleModel.registration, VehicleModel.model, VehicleModel.driver_id)
                                   .where(VehicleModel.status == "active").order_by(VehicleModel.registration))
        return JourneyOptions(
            drivers=[JourneyDriverOption(id=row.id, name=row.name) for row in drivers],
            vehicles=[JourneyVehicleOption(id=row.id, registration=row.registration, model=row.model,
                                           driver_id=row.driver_id) for row in vehicles],
        )

    def _lock_assignment(self, driver_id: str, vehicle_id: str) -> None:
        # Match fleet write lock order: vehicle before driver.
        vehicle = self.db.get(VehicleModel, vehicle_id, with_for_update=True)
        driver = self.db.get(DriverModel, driver_id, with_for_update=True)
        if vehicle is None or driver is None:
            raise APIError(404, "not_found", "Driver or vehicle not found.")
        if driver.status != "active" or vehicle.status != "active":
            raise APIError(409, "rule", "Only active drivers and vehicles can be assigned to a journey.")
        assigned_vehicle = self.db.scalar(select(VehicleModel.id).where(VehicleModel.driver_id == driver_id))
        if vehicle.driver_id not in (None, driver_id) or assigned_vehicle not in (None, vehicle_id):
            raise APIError(409, "rule", "This pair conflicts with a fleet assignment. Choose a compatible driver and vehicle.")

    def create(self, data: JourneyInput) -> JourneyRef:
        self._lock_assignment(data.driver_id, data.vehicle_id)
        now = utcnow()
        journey_id = str(uuid4())
        journey = JourneyModel(
            id=journey_id, driver_id=data.driver_id, vehicle_id=data.vehicle_id,
            status="scheduled", planned_at=aware(data.planned_at) or now, updated_at=now,
        )
        self._set_stops(journey, data)
        self.db.add(journey)
        self.db.commit()
        return self.get(journey_id)

    @staticmethod
    def _set_stops(journey: JourneyModel, stops: JourneyStops) -> None:
        journey.pickup = stops.pickup.model_dump()
        journey.delivery = stops.delivery.model_dump()
        journey.route = f"{stops.pickup.name} to {stops.delivery.name}"

    def update_stops(self, journey_id: str, stops: JourneyStops) -> JourneyRef:
        journey = self.db.get(JourneyModel, journey_id, with_for_update=True)
        if journey is None:
            raise APIError(404, "not_found", "Journey not found.")
        if journey.status != "scheduled":
            raise APIError(409, "rule", "Stops can only be edited before a journey starts.")
        pickup, delivery = stops.pickup.model_dump(), stops.delivery.model_dump()
        if any(not compatible(shipment, pickup, delivery) for shipment in open_manifest(self.db, journey_id)):
            raise APIError(409, "rule", "Remove incompatible shipments from this journey before moving its stops.")
        self._set_stops(journey, stops)
        journey.updated_at = utcnow()
        self.db.commit()
        return self.get(journey_id)

    def transition(self, journey_id: str, command: JourneyAction, *, driver_id: str | None = None, actor: str | None = None) -> JourneyRef:
        query = select(JourneyModel).where(JourneyModel.id == journey_id)
        if driver_id is not None:
            query = query.where(JourneyModel.driver_id == driver_id)
        journey = self.db.scalar(query.with_for_update())
        if journey is None:
            raise APIError(404, "not_found", "Journey not found.")
        if driver_id is not None:
            if command.action == "cancel":
                raise APIError(403, "forbidden", "Only dispatch can cancel a journey.")
            # A retry after losing the response must not change lifecycle timestamps.
            if ((command.action == "start" and journey.status in ONGOING
                 and journey.started_at is not None and journey.ended_at is None)
                    or (command.action == "complete" and journey.status == "completed")):
                return self.get(journey_id)
        now = utcnow()
        if command.action == "start" and journey.status == "scheduled":
            if journey.pickup is None or journey.delivery is None:
                raise APIError(409, "rule", "Ask dispatch to set exact pickup and delivery locations before starting.")
            self._lock_assignment(journey.driver_id, journey.vehicle_id)
            busy = self.db.scalar(select(JourneyModel.id).where(
                JourneyModel.status.in_(ONGOING),
                or_(JourneyModel.driver_id == journey.driver_id, JourneyModel.vehicle_id == journey.vehicle_id),
            ).limit(1))
            if busy is not None:
                raise APIError(409, "rule", "The driver or vehicle already has an ongoing journey.")
            journey.status = "active"
            journey.started_at = utcnow()
            now = journey.started_at
        elif command.action == "complete" and journey.status in ONGOING:
            journey.status = "completed"
            journey.ended_at = now
            journey.progress = 100
        elif command.action == "cancel" and journey.status in ("scheduled", *ONGOING):
            journey.status = "cancelled"
            journey.ended_at = now
        else:
            raise APIError(409, "rule", "This action is not available for the journey's current status.")

        journey.updated_at = now
        try:
            driver = self.db.get(DriverModel, driver_id) if driver_id else None
            sync_journey_shipments(self.db, journey_id, command.action, actor or (driver.name if driver else "Dispatch"), now)
            self.db.commit()
        except IntegrityError:
            self.db.rollback()
            if command.action != "start":
                raise
            raise APIError(409, "rule", "The driver or vehicle already has an ongoing journey.") from None
        return self.get(journey_id)
