from datetime import datetime, timedelta, timezone

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as postgres_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from app.application.gnss.raw_schemas import GnssRawBatchRequest
from app.core.errors import APIError
from app.core.time import aware, utcnow
from app.infrastructure.database.models.fleet_model import JourneyModel
from app.infrastructure.database.models.gnss_raw_model import (
    GnssRawEpochModel,
    GnssRawMeasurementModel,
    GnssRawSessionModel,
)
from app.infrastructure.repositories.tracking_repository import ONGOING_STATUSES, save_latest_location

UNIX_EPOCH = datetime(1970, 1, 1, tzinfo=timezone.utc)


class SQLAlchemyGnssRawRepository:
    def __init__(self, db: Session):
        self.db = db

    def save_batch(
        self,
        request: GnssRawBatchRequest,
        user_id: int,
        driver_id: str,
    ) -> dict:
        received_at = utcnow()
        insert = sqlite_insert if self.db.get_bind().dialect.name == "sqlite" else postgres_insert
        inserted_epochs = 0
        duplicate_epochs = 0
        inserted_measurements = 0
        acknowledged_epoch_ids = []

        try:
            # Create the session if this is its first uploaded batch.
            session_insert = (
                insert(GnssRawSessionModel)
                .values(
                    session_id=request.session_id,
                    user_id=user_id,
                    driver_id=driver_id,
                    journey_id=request.journey_id,
                    start_time=request.session_start_time,
                    status="active",
                )
                .on_conflict_do_nothing(
                    index_elements=[GnssRawSessionModel.session_id]
                )
                .returning(GnssRawSessionModel.session_id)
            )
            new_session = self.db.scalar(session_insert) is not None

            # Lock and verify session ownership before accepting telemetry.
            raw_session = self.db.scalar(
                select(GnssRawSessionModel)
                .where(
                    GnssRawSessionModel.session_id == request.session_id
                )
                .with_for_update()
            )

            if raw_session is None:
                raise APIError(
                    500,
                    "session_creation_failed",
                    "Could not create or retrieve the GNSS collection session.",
                )

            if (
                raw_session.user_id != user_id
                or raw_session.driver_id != driver_id
            ):
                raise APIError(
                    409,
                    "session_conflict",
                    "This GNSS session ID belongs to another account.",
                )

            if raw_session.status != "active":
                raise APIError(
                    409,
                    "session_closed",
                    "This GNSS collection session is already closed.",
                )

            if raw_session.journey_id != request.journey_id:
                raise APIError(409, "journey_binding_conflict", "The GNSS session's journey binding cannot change.")

            started_at = None
            if raw_session.journey_id is not None:
                journey = self.db.scalar(
                    select(JourneyModel).where(JourneyModel.id == raw_session.journey_id).with_for_update()
                )
                if journey is None or journey.driver_id != driver_id:
                    raise APIError(404, "not_found", "Journey not found for this driver.")
                journey_start = aware(journey.started_at)
                session_start = aware(raw_session.start_time)
                if (journey.status in ONGOING_STATUSES and journey.ended_at is None
                        and journey_start is not None and journey_start <= session_start <= received_at):
                    started_at = session_start
                elif new_session:
                    raise APIError(409, "journey_not_tracking", "A new tracking session must start during an ongoing journey.")

            latest = None
            for epoch in request.epochs:
                epoch_values = epoch.model_dump(exclude={"measurements"})
                epoch_values["session_id"] = request.session_id
                epoch_values["measurement_count"] = len(epoch.measurements)

                epoch_insert = (
                    insert(GnssRawEpochModel)
                    .values(**epoch_values)
                    .on_conflict_do_nothing(
                        index_elements=[GnssRawEpochModel.session_id, GnssRawEpochModel.client_epoch_id]
                    )
                    .returning(GnssRawEpochModel.epoch_id)
                )

                epoch_id = self.db.scalar(epoch_insert)

                if epoch_id is None:
                    # Previously accepted epoch: acknowledge without
                    # inserting its satellite observations again.
                    duplicate_epochs += 1
                    acknowledged_epoch_ids.append(epoch.client_epoch_id)
                    continue

                measurement_rows = [
                    {
                        **measurement.model_dump(),
                        "epoch_id": epoch_id,
                    }
                    for measurement in epoch.measurements
                ]

                self.db.execute(
                    insert(GnssRawMeasurementModel),
                    measurement_rows,
                )

                inserted_epochs += 1
                inserted_measurements += len(measurement_rows)
                acknowledged_epoch_ids.append(epoch.client_epoch_id)

                # A cached location can precede its GNSS measurement. Use the
                # phone fix timestamp, not the measurement or upload time.
                if (started_at is None or epoch.location_timestamp_ms is None
                        or epoch.location_latitude is None or epoch.location_longitude is None):
                    continue
                try:
                    recorded_at = UNIX_EPOCH + timedelta(milliseconds=epoch.location_timestamp_ms)
                except OverflowError:
                    continue
                if not started_at <= recorded_at <= received_at:
                    continue
                if latest is None or recorded_at > latest["recorded_at"]:
                    speed = epoch.location_speed_mps
                    latest = {
                        "driver_id": driver_id, "lat": epoch.location_latitude, "lng": epoch.location_longitude,
                        "recorded_at": recorded_at, "received_at": received_at,
                        "accuracy_meters": epoch.location_horizontal_accuracy_m,
                        "speed_mps": speed if speed is not None and speed >= 0 else None,
                    }

            if latest is not None:
                save_latest_location(self.db, raw_session.journey_id, **latest)

            self.db.commit()

            return {
                "session_id": request.session_id,
                "received_epochs": len(request.epochs),
                "inserted_epochs": inserted_epochs,
                "duplicate_epochs": duplicate_epochs,
                "inserted_measurements": inserted_measurements,
                "acknowledged_epoch_ids": acknowledged_epoch_ids,
            }

        except Exception:
            self.db.rollback()
            raise
