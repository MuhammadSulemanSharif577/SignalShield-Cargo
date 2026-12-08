from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.application.authentication.use_cases.access_service import Principal
from app.application.fleet.journey_schemas import JourneyAction, JourneyInput, JourneyOptions, JourneyStops
from app.application.fleet.schemas import JourneyRef
from app.infrastructure.database.connection import get_db
from app.infrastructure.repositories.journey_repository import SQLAlchemyJourneyRepository
from app.presentation.authentication.dependencies import require_permissions

view = Depends(require_permissions("journeys:view", "journeys:manage"))
manage = Depends(require_permissions("journeys:manage"))
router = APIRouter(prefix="/journeys", tags=["Journeys"])


@router.get("", response_model=list[JourneyRef], dependencies=[view])
def list_journeys(db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).list()


@router.post("", response_model=JourneyRef, status_code=201, dependencies=[manage])
def create_journey(data: JourneyInput, db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).create(data)


@router.get("/options", response_model=JourneyOptions, dependencies=[manage])
def journey_options(db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).options()


@router.get("/{journey_id}", response_model=JourneyRef, dependencies=[view])
def journey_detail(journey_id: str, db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).get(journey_id)


@router.put("/{journey_id}/stops", response_model=JourneyRef, dependencies=[manage])
def journey_stops(journey_id: str, data: JourneyStops, db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).update_stops(journey_id, data)


@router.post("/{journey_id}/status", response_model=JourneyRef)
def journey_status(journey_id: str, data: JourneyAction,
                   principal: Principal = manage, db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).transition(journey_id, data, actor=principal.user.full_name)
