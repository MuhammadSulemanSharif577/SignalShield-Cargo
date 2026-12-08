"""Store exact pickup and delivery stops without guessing legacy coordinates."""

import sqlalchemy as sa
from alembic import op

revision = "0006_journey_stops"
down_revision = "0005_journey_tracking"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("journeys", sa.Column("pickup", sa.JSON(), nullable=True))
    op.add_column("journeys", sa.Column("delivery", sa.JSON(), nullable=True))


def downgrade():
    op.drop_column("journeys", "delivery")
    op.drop_column("journeys", "pickup")
