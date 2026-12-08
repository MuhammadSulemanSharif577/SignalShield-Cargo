"""Register all persistence models with the shared SQLAlchemy metadata."""

from app.infrastructure.database.models.user_model import UserModel
from app.infrastructure.database.models.access_model import (
    RoleModel, SessionModel, user_roles,
)
from app.infrastructure.database.models.fleet_model import (
    DriverModel, DriverRecordModel, JourneyModel, VehicleModel,
)
from app.infrastructure.database.models.dashboard_model import (
    ActivityModel, DeviceIssueModel, RecordingModel, ShipmentEventModel, ShipmentModel,
)
from app.infrastructure.database.models.gnss_raw_model import (
    GnssRawSessionModel,
    GnssRawEpochModel,
    GnssRawMeasurementModel,
)
from app.infrastructure.database.models.tracking_model import JourneyLatestLocationModel

__all__ = [
    "UserModel", "RoleModel", "SessionModel", "user_roles",
    "DriverModel", "DriverRecordModel", "JourneyModel", "VehicleModel",
    "ActivityModel", "DeviceIssueModel", "RecordingModel", "ShipmentEventModel", "ShipmentModel",
    "GnssRawSessionModel", "GnssRawEpochModel", "GnssRawMeasurementModel",
    "JourneyLatestLocationModel",
]
