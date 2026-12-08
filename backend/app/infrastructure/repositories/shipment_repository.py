from math import asin, cos, radians, sin, sqrt
from uuid import uuid4

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.application.fleet.shipment_schemas import (
    ShipmentAction, ShipmentDetail, ShipmentEvent, ShipmentInput, ShipmentJourney, ShipmentView,
)
from app.core.errors import APIError
from app.core.time import aware, utcnow
from app.infrastructure.database.models.dashboard_model import ShipmentEventModel, ShipmentModel
from app.infrastructure.database.models.fleet_model import JourneyModel

PIN_TOLERANCE_METERS = 25
MANIFEST_OPEN = ("ready", "loaded")


def same_stop(first, second):
    if first is None or second is None:
        return False
    lat1, lat2 = radians(first["lat"]), radians(second["lat"])
    delta_lng = radians(second["lng"] - first["lng"])
    arc = sin((lat2 - lat1) / 2) ** 2 + cos(lat1) * cos(lat2) * sin(delta_lng / 2) ** 2
    return 12_742_000 * asin(sqrt(min(1, max(0, arc)))) <= PIN_TOLERANCE_METERS


def compatible(shipment, pickup, delivery):
    return same_stop(shipment.pickup, pickup) and same_stop(shipment.delivery, delivery)


def record(db, shipment, action, actor, now, note=None):
    shipment.updated_at = now
    db.add(ShipmentEventModel(shipment_id=shipment.id, action=action, status=shipment.status,
                              actor=actor, note=note, at=now))


def open_manifest(db, journey_id):
    return db.scalars(select(ShipmentModel).where(
        ShipmentModel.journey_id == journey_id, ShipmentModel.status.in_(MANIFEST_OPEN),
    ).order_by(ShipmentModel.id))


def sync_journey_shipments(db, journey_id, action, actor, now):
    """Called while the journey is locked, in the journey status transaction."""
    statuses = MANIFEST_OPEN if action == "start" else ("ready", "loaded", "in_transit")
    rows = db.scalars(select(ShipmentModel).where(
        ShipmentModel.journey_id == journey_id, ShipmentModel.status.in_(statuses),
    ).order_by(ShipmentModel.id).with_for_update()).all()
    for shipment in rows:
        if action == "start" and shipment.status == "loaded":
            shipment.status = "in_transit"
            record(db, shipment, "journey_started", actor, now)
        elif action == "complete" and shipment.status == "in_transit":
            shipment.status = "awaiting_delivery"
            record(db, shipment, "journey_completed", actor, now, "Delivery must be confirmed separately.")
        elif action == "cancel" and shipment.status in ("loaded", "in_transit"):
            shipment.status = "exception"
            record(db, shipment, "journey_cancelled", actor, now, "Journey cancelled after loading; verify the cargo.")
        elif action in ("start", "cancel") and shipment.status == "ready":
            shipment.journey_id = None
            record(db, shipment, "unassigned", actor, now, "Journey departed without this shipment." if action == "start" else "Journey cancelled before loading.")


class SQLAlchemyShipmentRepository:
    def __init__(self, db: Session):
        self.db = db

    @staticmethod
    def _journey_view(journey):
        return ShipmentJourney(id=journey.id, route=journey.route, status=journey.status,
                               planned_at=aware(journey.planned_at)) if journey else None

    @classmethod
    def _view(cls, shipment, journey):
        return ShipmentView(
            id=shipment.id, reference=shipment.reference, cargo=shipment.cargo, package_count=shipment.package_count,
            pickup=shipment.pickup, delivery=shipment.delivery, weight_kg=shipment.weight_kg,
            handling_notes=shipment.handling_notes, status=shipment.status, journey=cls._journey_view(journey),
            updated_at=aware(shipment.updated_at),
        )

    def list(self, journey_id=None):
        query = select(ShipmentModel, JourneyModel).outerjoin(JourneyModel, JourneyModel.id == ShipmentModel.journey_id)
        if journey_id is not None:
            query = query.where(ShipmentModel.journey_id == journey_id)
        return [self._view(*row) for row in self.db.execute(query.order_by(ShipmentModel.updated_at.desc(), ShipmentModel.id))]

    def _shipment(self, shipment_id, *, lock=False):
        shipment = self.db.get(ShipmentModel, shipment_id, with_for_update=lock, populate_existing=lock)
        if shipment is None:
            raise APIError(404, "not_found", "Shipment not found.")
        return shipment

    def _journey(self, journey_id, *, lock=False):
        if journey_id is None:
            return None
        journey = self.db.get(JourneyModel, journey_id, with_for_update=lock, populate_existing=lock)
        if journey is None:
            raise APIError(404, "not_found", "Journey not found.")
        return journey

    def get(self, shipment_id):
        shipment = self._shipment(shipment_id)
        view = self._view(shipment, self._journey(shipment.journey_id))
        events = self.db.scalars(select(ShipmentEventModel).where(ShipmentEventModel.shipment_id == shipment_id)
                                 .order_by(ShipmentEventModel.id.desc()))
        return ShipmentDetail(**view.model_dump(), events=[
            ShipmentEvent(id=row.id, action=row.action, status=row.status, actor=row.actor, note=row.note, at=aware(row.at))
            for row in events
        ])

    def _commit_details(self, shipment_id):
        try:
            self.db.commit()
        except IntegrityError as exc:
            self.db.rollback()
            if "reference" not in str(exc.orig):
                raise
            raise APIError(409, "conflict", "A shipment with this reference already exists.") from exc
        return self.get(shipment_id)

    def create(self, data: ShipmentInput, actor):
        identifier = str(uuid4())
        now = utcnow()
        try:
            shipment = ShipmentModel(id=identifier, status="draft", updated_at=now, **data.model_dump())
            self.db.add(shipment)
            self.db.flush()
        except IntegrityError as exc:
            self.db.rollback()
            if "reference" not in str(exc.orig):
                raise
            raise APIError(409, "conflict", "A shipment with this reference already exists.") from exc
        record(self.db, shipment, "created", actor, now)
        return self._commit_details(identifier)

    def edit(self, identifier, data: ShipmentInput, actor):
        shipment = self._shipment(identifier, lock=True)
        if shipment.status != "draft":
            raise APIError(409, "rule", "Only draft shipments can be edited.")
        for key, value in data.model_dump().items():
            setattr(shipment, key, value)
        record(self.db, shipment, "edited", actor, utcnow())
        return self._commit_details(identifier)

    def options(self, identifier):
        shipment = self._shipment(identifier)
        if shipment.status != "ready" or shipment.journey_id is not None:
            return []
        rows = self.db.scalars(select(JourneyModel).where(JourneyModel.status == "scheduled")
                               .order_by(JourneyModel.planned_at, JourneyModel.id))
        return [self._journey_view(row) for row in rows if compatible(shipment, row.pickup, row.delivery)]

    def _lock_linked(self, identifier, target=None):
        # Serialize with journey changes by locking the journey before the shipment.
        linked = self._shipment(identifier).journey_id
        if target is not None and linked not in (None, target):
            raise APIError(409, "rule", "Remove the current assignment before assigning a different journey.")
        journey = self._journey(linked or target, lock=True)
        shipment = self._shipment(identifier, lock=True)
        if shipment.journey_id != linked:
            raise APIError(409, "conflict", "Assignment changed. Refresh the shipment and try again.")
        return shipment, journey

    def assign(self, identifier, target, actor):
        shipment, journey = self._lock_linked(identifier, target)
        if shipment.status != "ready" or (journey is not None and journey.status != "scheduled"):
            raise APIError(409, "rule", "Only ready, unloaded shipments can be assigned to a scheduled journey.")
        if target is not None and not compatible(shipment, journey.pickup, journey.delivery):
            raise APIError(409, "rule", "Pickup and delivery pins must match the journey stops.")
        if target != shipment.journey_id:
            shipment.journey_id = target
            record(self.db, shipment, "assigned" if target else "unassigned", actor, utcnow(), journey.route)
            return self._commit_details(identifier)
        return self.get(identifier)

    def action(self, identifier, command: ShipmentAction, actor):
        shipment, journey = self._lock_linked(identifier)
        action = command.action
        status = shipment.status
        scheduled = journey is not None and journey.status == "scheduled"
        if action == "ready" and status == "draft" and shipment.pickup and shipment.delivery:
            shipment.status = "ready"
        elif action == "load" and status == "ready" and scheduled:
            shipment.status = "loaded"
        elif action == "unload" and status == "loaded" and scheduled:
            shipment.status = "ready"
        elif action == "deliver" and status in ("in_transit", "awaiting_delivery"):
            shipment.status = "delivered"
        elif action == "exception" and status in ("ready", "loaded", "in_transit", "awaiting_delivery"):
            shipment.status = "exception"
        elif action == "cancel" and status in ("draft", "ready"):
            shipment.status = "cancelled"
        else:
            raise APIError(409, "rule", "This action is not available for the shipment's current status.")
        record(self.db, shipment, action, actor, utcnow(), command.note)
        return self._commit_details(identifier)

    def load(self, journey_id, shipment_ids, actor):
        journey = self._journey(journey_id, lock=True)
        rows = self.db.scalars(select(ShipmentModel).where(
            ShipmentModel.journey_id == journey_id, ShipmentModel.id.in_(shipment_ids),
        ).order_by(ShipmentModel.id).with_for_update()).all()
        if journey.status != "scheduled" or len(rows) != len(set(shipment_ids)) or any(row.status != "ready" for row in rows):
            raise APIError(409, "rule", "Select only ready shipments assigned to this scheduled journey.")
        now = utcnow()
        for shipment in rows:
            shipment.status = "loaded"
            record(self.db, shipment, "load", actor, now)
        self.db.commit()
        return self.list(journey_id)
