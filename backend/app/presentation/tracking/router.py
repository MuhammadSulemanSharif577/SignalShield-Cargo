from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.application.authentication.use_cases.access_service import Principal
from app.application.fleet.journey_schemas import DriverJourneyAction, JourneyAction
from app.application.fleet.schemas import JourneyRef
from app.application.tracking.schemas import CurrentTrackingJourney, PhoneLocationInput, PhoneLocationResult, TrackingSnapshot
from app.core.errors import APIError
from app.infrastructure.database.connection import get_db
from app.infrastructure.repositories.journey_repository import SQLAlchemyJourneyRepository
from app.infrastructure.repositories.tracking_repository import SQLAlchemyTrackingRepository
from app.presentation.authentication.dependencies import require_permissions

router = APIRouter(prefix="/tracking", tags=["Tracking"])


@router.get("/drivers", response_model=TrackingSnapshot)
def tracking_drivers(
    response: Response,
    principal: Principal = Depends(require_permissions("tracking:view")),
    db: Session = Depends(get_db),
):
    response.headers["Cache-Control"] = "no-store"
    return SQLAlchemyTrackingRepository(db).snapshot()


def require_linked_driver(principal: Principal = Depends(require_permissions("driver:access"))) -> str:
    if not principal.user.driver_id:
        raise APIError(403, "driver_profile_required", "A linked driver profile is required.")
    return principal.user.driver_id


@router.get("/me/journey", response_model=CurrentTrackingJourney)
def current_journey(
    response: Response, driver_id: str = Depends(require_linked_driver), db: Session = Depends(get_db),
):
    response.headers["Cache-Control"] = "no-store"
    return CurrentTrackingJourney(current_journey=SQLAlchemyTrackingRepository(db).current_journey(driver_id))


@router.get("/me/assignments", response_model=list[JourneyRef])
def driver_assignments(
    response: Response, driver_id: str = Depends(require_linked_driver), db: Session = Depends(get_db),
):
    response.headers["Cache-Control"] = "no-store"
    return SQLAlchemyJourneyRepository(db).driver_assignments(driver_id)


@router.post("/me/assignments/{journey_id}/status", response_model=JourneyRef)
def driver_journey_status(
    journey_id: str, command: DriverJourneyAction, driver_id: str = Depends(require_linked_driver),
    db: Session = Depends(get_db),
):
    return SQLAlchemyJourneyRepository(db).transition(
        journey_id, JourneyAction(action=command.action), driver_id=driver_id,
    )


@router.post("/me/locations", response_model=PhoneLocationResult)
def submit_location(
    point: PhoneLocationInput, driver_id: str = Depends(require_linked_driver), db: Session = Depends(get_db),
):
    return PhoneLocationResult(updated=SQLAlchemyTrackingRepository(db).submit(driver_id, point))
