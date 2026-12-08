from datetime import datetime

from sqlalchemy import select

from app.core.time import aware
from app.infrastructure.database.models.dashboard_model import (
    ActivityModel, DeviceIssueModel, RecordingModel, ShipmentModel,
)
from app.infrastructure.database.models.fleet_model import DriverModel, DriverRecordModel, JourneyModel
from app.infrastructure.database.models.tracking_model import JourneyLatestLocationModel
from app.infrastructure.repositories.fleet_repository_implementation import SQLAlchemyFleetRepository
from app.infrastructure.repositories.tracking_repository import current_journey_fix_at, trackable_journey_at


class SQLAlchemyDashboardRepository(SQLAlchemyFleetRepository):
    def journey_location_times(self, journey_ids: list[str], now: datetime) -> dict[str, datetime]:
        if not journey_ids:
            return {}
        rows = self.db.execute(
            select(JourneyModel.id, JourneyLatestLocationModel.recorded_at)
            .join(DriverModel, DriverModel.id == JourneyModel.driver_id)
            .join(JourneyLatestLocationModel, current_journey_fix_at(now))
            .where(JourneyModel.id.in_(journey_ids), trackable_journey_at(now))
        )
        return {journey_id: aware(recorded_at) for journey_id, recorded_at in rows}

    def _rows(self, model, *fields) -> list[dict]:
        return [{key: aware(getattr(row, key)) if key.endswith("_at") or key in {"at", "since"}
                 else getattr(row, key) for key in fields} for row in self.db.scalars(select(model))]

    def shipments(self) -> list[dict]:
        return self._rows(ShipmentModel, "id", "status", "updated_at")

    def security_records(self) -> list[dict]:
        return self._rows(DriverRecordModel, "id", "kind", "title", "severity", "status", "journey_id", "at", "updated_at")

    def recordings(self) -> list[dict]:
        return self._rows(RecordingModel, "id", "recorded_at", "upload_state", "processing_state", "updated_at")

    def device_issues(self) -> list[dict]:
        return self._rows(DeviceIssueModel, "id", "vehicle_id", "kind", "device", "detail", "since", "resolved_at", "updated_at")

    def activity(self) -> list[dict]:
        return self._rows(ActivityModel, "id", "at", "actor", "text", "kind")
