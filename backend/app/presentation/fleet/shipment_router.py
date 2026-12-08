from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.application.authentication.use_cases.access_service import Principal
from app.application.fleet.shipment_schemas import (
    ShipmentAction, ShipmentAssignment, ShipmentDetail, ShipmentInput, ShipmentJourney, ShipmentLoad, ShipmentView,
)
from app.infrastructure.database.connection import get_db
from app.infrastructure.repositories.shipment_repository import SQLAlchemyShipmentRepository
from app.presentation.authentication.dependencies import require_permissions

router = APIRouter(prefix="/shipments", tags=["Shipments"])
view = require_permissions("shipments:view", "shipments:manage")
manage = require_permissions("shipments:manage")


@router.get("", response_model=list[ShipmentView], dependencies=[Depends(view)])
def list_shipments(journey_id: str | None = Query(default=None, alias="journeyId"), db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).list(journey_id)


@router.post("", response_model=ShipmentDetail, status_code=201)
def create_shipment(data: ShipmentInput, principal: Principal = Depends(manage), db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).create(data, principal.user.full_name)


@router.post("/journeys/{journey_id}/load", response_model=list[ShipmentView])
def load_manifest(journey_id: str, data: ShipmentLoad, principal: Principal = Depends(manage), db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).load(journey_id, data.shipment_ids, principal.user.full_name)


@router.get("/{shipment_id}", response_model=ShipmentDetail, dependencies=[Depends(view)])
def shipment_detail(shipment_id: str, db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).get(shipment_id)


@router.put("/{shipment_id}", response_model=ShipmentDetail)
def edit_shipment(shipment_id: str, data: ShipmentInput, principal: Principal = Depends(manage), db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).edit(shipment_id, data, principal.user.full_name)


@router.get("/{shipment_id}/journey-options", response_model=list[ShipmentJourney], dependencies=[Depends(manage)])
def shipment_journey_options(shipment_id: str, db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).options(shipment_id)


@router.put("/{shipment_id}/journey", response_model=ShipmentDetail)
def assign_shipment(shipment_id: str, data: ShipmentAssignment, principal: Principal = Depends(manage), db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).assign(shipment_id, data.journey_id, principal.user.full_name)


@router.post("/{shipment_id}/status", response_model=ShipmentDetail)
def shipment_status(shipment_id: str, data: ShipmentAction, principal: Principal = Depends(manage), db: Session = Depends(get_db)):
    return SQLAlchemyShipmentRepository(db).action(shipment_id, data, principal.user.full_name)
