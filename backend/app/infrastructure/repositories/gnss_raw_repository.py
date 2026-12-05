from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.application.gnss.raw_schemas import GnssRawBatchRequest
from app.core.errors import APIError
from app.infrastructure.database.models.gnss_raw_model import (
    GnssRawEpochModel,
    GnssRawMeasurementModel,
    GnssRawSessionModel,
)


class SQLAlchemyGnssRawRepository:
    def __init__(self, db: Session):
        self.db = db

    def save_batch(
        self,
        request: GnssRawBatchRequest,
        user_id: int,
        driver_id: str,
    ) -> dict:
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
                    start_time=request.session_start_time,
                    status="active",
                )
                .on_conflict_do_nothing(
                    index_elements=[GnssRawSessionModel.session_id]
                )
            )
            self.db.execute(session_insert)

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

            for epoch in request.epochs:
                epoch_values = epoch.model_dump(exclude={"measurements"})
                epoch_values["session_id"] = request.session_id
                epoch_values["measurement_count"] = len(epoch.measurements)

                epoch_insert = (
                    insert(GnssRawEpochModel)
                    .values(**epoch_values)
                    .on_conflict_do_nothing(
                        constraint="uq_gnss_raw_epoch_client_id"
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
