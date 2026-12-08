from datetime import datetime

from sqlalchemy import and_, func, select
from sqlalchemy.dialects.postgresql import insert as postgres_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session, aliased

from app.application.tracking.schemas import PhoneLocationInput, TrackingDriver, TrackingJourney, TrackingLocation, TrackingSnapshot
from app.core.errors import APIError
from app.core.time import aware, utcnow
from app.infrastructure.database.models.fleet_model import DriverModel, JourneyModel, VehicleModel
from app.infrastructure.database.models.tracking_model import JourneyLatestLocationModel

ONGOING_STATUSES = ("active", "delayed")


def trackable_journey_at(now: datetime):
    return and_(
        DriverModel.status == "active",
        JourneyModel.status.in_(ONGOING_STATUSES),
        JourneyModel.started_at <= now,
        JourneyModel.ended_at.is_(None),
    )


def current_journey_fix_at(now: datetime):
    return and_(
        JourneyLatestLocationModel.journey_id == JourneyModel.id,
        JourneyLatestLocationModel.driver_id == JourneyModel.driver_id,
        JourneyLatestLocationModel.recorded_at >= JourneyModel.started_at,
        JourneyLatestLocationModel.recorded_at <= now,
    )


def save_latest_location(db: Session, journey_id: str, **values) -> bool:
    insert = sqlite_insert if db.get_bind().dialect.name == "sqlite" else postgres_insert
    model = JourneyLatestLocationModel
    position = insert(model).values(journey_id=journey_id, **values)
    return db.scalar(position.on_conflict_do_update(
        index_elements=[model.journey_id],
        set_={key: position.excluded[key] for key in values},
        where=position.excluded.recorded_at > model.recorded_at,
    ).returning(model.journey_id)) is not None


class SQLAlchemyTrackingRepository:
    def __init__(self, db: Session):
        self.db = db

    def current_journey(self, driver_id: str) -> TrackingJourney | None:
        journey = self.db.scalar(select(JourneyModel).join(DriverModel, DriverModel.id == JourneyModel.driver_id).where(
            JourneyModel.driver_id == driver_id,
            trackable_journey_at(utcnow()),
        ))
        if journey is None:
            return None
        return TrackingJourney(id=journey.id, route=journey.route, status=journey.status,
                               started_at=aware(journey.started_at))

    def submit(self, driver_id: str, point: PhoneLocationInput) -> bool:
        received_at = utcnow()
        journey = self.db.scalar(select(JourneyModel).join(DriverModel, DriverModel.id == JourneyModel.driver_id).where(
            JourneyModel.id == point.journey_id,
            JourneyModel.driver_id == driver_id,
            DriverModel.status == "active",
        ).with_for_update(of=JourneyModel))
        if journey is None:
            raise APIError(404, "not_found", "Journey not found for this driver.")
        started_at = aware(journey.started_at)
        if (journey.status not in ONGOING_STATUSES or journey.ended_at is not None
                or started_at is None or started_at > received_at):
            raise APIError(409, "journey_not_tracking", "This journey is no longer being tracked.")
        if not started_at <= point.recorded_at <= received_at:
            raise APIError(422, "validation", "Location capture time must be during this journey and not in the future.")
        updated = save_latest_location(
            self.db, journey.id, driver_id=driver_id, lat=point.lat, lng=point.lng,
            recorded_at=point.recorded_at, received_at=received_at,
            accuracy_meters=point.accuracy_meters, speed_mps=point.speed_mps,
        )
        self.db.commit()
        return updated

    def snapshot(self) -> TrackingSnapshot:
        now = utcnow()
        journey = JourneyModel
        latest = JourneyLatestLocationModel
        journey_vehicle = aliased(VehicleModel)
        assigned_vehicle = aliased(VehicleModel)
        rows = self.db.execute(
            select(DriverModel.id, DriverModel.name, journey, latest,
                   func.coalesce(journey_vehicle.id, assigned_vehicle.id),
                   func.coalesce(journey_vehicle.registration, assigned_vehicle.registration))
            .outerjoin(journey, and_(
                journey.driver_id == DriverModel.id,
                trackable_journey_at(now),
            ))
            .outerjoin(latest, current_journey_fix_at(now))
            .outerjoin(journey_vehicle, journey_vehicle.id == journey.vehicle_id)
            .outerjoin(assigned_vehicle, assigned_vehicle.driver_id == DriverModel.id)
            .order_by(DriverModel.name, DriverModel.id)
        )
        return TrackingSnapshot(generated_at=now, drivers=[
            TrackingDriver(
                driver_id=driver_id, driver_name=name,
                vehicle_id=vehicle_id, vehicle_registration=registration,
                current_journey=TrackingJourney(
                    id=current.id, route=current.route, status=current.status,
                    started_at=aware(current.started_at),
                ) if current else None,
                last_location=TrackingLocation(
                    journey_id=location.journey_id, lat=location.lat, lng=location.lng,
                    recorded_at=aware(location.recorded_at), received_at=aware(location.received_at),
                    accuracy_meters=location.accuracy_meters, speed_mps=location.speed_mps,
                ) if location else None,
            )
            for driver_id, name, current, location, vehicle_id, registration in rows
        ])
