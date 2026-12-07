"""Add explicit GNSS journey bindings and latest journey positions."""

import sqlalchemy as sa
from alembic import op

revision = "0005_journey_tracking"
down_revision = "fa459f48e1cc"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("gnss_raw_sessions", sa.Column("journey_id", sa.String(64), nullable=True))
    op.create_table(
        "journey_latest_locations",
        sa.Column("journey_id", sa.String(64), sa.ForeignKey("journeys.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("driver_id", sa.String(64), sa.ForeignKey("drivers.id"), nullable=False),
        sa.Column("lat", sa.Float(), nullable=False),
        sa.Column("lng", sa.Float(), nullable=False),
        sa.Column("recorded_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("received_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("accuracy_meters", sa.Float(), nullable=True),
        sa.Column("speed_mps", sa.Float(), nullable=True),
    )


def downgrade():
    op.drop_table("journey_latest_locations")
    op.drop_column("gnss_raw_sessions", "journey_id")
