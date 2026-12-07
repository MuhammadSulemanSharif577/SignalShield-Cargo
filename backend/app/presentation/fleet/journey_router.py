from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.application.fleet.journey_schemas import JourneyAction, JourneyInput, JourneyOptions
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


@router.post("/{journey_id}/status", response_model=JourneyRef, dependencies=[manage])
def journey_status(journey_id: str, data: JourneyAction, db: Session = Depends(get_db)):
    return SQLAlchemyJourneyRepository(db).transition(journey_id, data)
