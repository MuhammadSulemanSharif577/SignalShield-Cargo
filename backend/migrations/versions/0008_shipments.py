"""Add shipment details and audit history; keep existing dashboard records."""

import sqlalchemy as sa
from alembic import op

revision = "0008_shipments"
down_revision = "0007_staff_roles"
branch_labels = None
depends_on = None

COLUMNS = (
    ("reference", sa.String(64)), ("cargo", sa.String(300)), ("package_count", sa.Integer()),
    ("pickup", sa.JSON()), ("delivery", sa.JSON()), ("weight_kg", sa.Float()), ("handling_notes", sa.Text()),
)


def upgrade():
    with op.batch_alter_table("shipments") as batch:
        for name, kind in COLUMNS:
            batch.add_column(sa.Column(name, kind, nullable=True))
        batch.create_unique_constraint("uq_shipments_reference", ["reference"])
    op.create_table(
        "shipment_events",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("shipment_id", sa.String(64), sa.ForeignKey("shipments.id", ondelete="CASCADE"), nullable=False),
        sa.Column("action", sa.String(32), nullable=False),
        sa.Column("status", sa.String(32), nullable=False),
        sa.Column("actor", sa.String(150), nullable=False),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_shipment_events_shipment_id", "shipment_events", ["shipment_id"])


def downgrade():
    op.drop_index("ix_shipment_events_shipment_id", table_name="shipment_events")
    op.drop_table("shipment_events")
    with op.batch_alter_table("shipments") as batch:
        batch.drop_constraint("uq_shipments_reference", type_="unique")
        for name, _ in reversed(COLUMNS):
            batch.drop_column(name)
