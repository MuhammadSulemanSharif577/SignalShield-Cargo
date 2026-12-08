"""Seed four least-privilege staff roles without modifying existing accounts."""

from alembic import op
import sqlalchemy as sa

revision = "0007_staff_roles"
down_revision = "0006_journey_stops"
branch_labels = None
depends_on = None

# Snapshot of the presets at this revision; change grants in a new migration.
ROLE_PRESETS = (
    ("builtin-fleet-dispatcher", "Fleet Dispatcher",
     "Assign and manage journeys, view live tracking, and read driver, vehicle and shipment information.",
     ("dashboard:view", "tracking:view", "journeys:view", "journeys:manage",
      "drivers:view", "vehicles:view", "shipments:view")),
    ("builtin-cargo-warehouse-coordinator", "Cargo / Warehouse Coordinator",
     "Manage shipments, warehouse and inventory; view journeys for pickup and delivery coordination.",
     ("dashboard:view", "journeys:view", "shipments:view", "shipments:manage",
      "warehouse:view", "warehouse:manage")),
    ("builtin-gnss-security-analyst", "GNSS Security Analyst",
     "Review GNSS recordings and integrity analysis; investigate alerts and incidents and view security reports.",
     ("dashboard:view", "gnss:view", "analysis:view", "alerts:view", "alerts:manage",
      "incidents:view", "incidents:manage", "reports:security")),
    ("builtin-fleet-operations-manager", "Fleet Operations Manager",
     "Manage vehicles, driver profiles and journeys; oversee live tracking and read cargo, incidents and operational reports.",
     ("dashboard:view", "tracking:view", "vehicles:view", "vehicles:manage",
      "drivers:view", "drivers:manage", "journeys:view", "journeys:manage", "shipments:view",
      "warehouse:view", "alerts:view", "incidents:view", "reports:operational")),
)
ROLE_IDS = tuple(role[0] for role in ROLE_PRESETS)


def upgrade():
    connection = op.get_bind()
    roles = sa.Table("roles", sa.MetaData(), autoload_with=connection)
    existing = connection.execute(sa.select(roles.c.id, roles.c.name_key)).all()
    occupied_ids = {row.id for row in existing}
    names = {row.name_key for row in existing}
    if occupied_ids.intersection(ROLE_IDS):
        raise RuntimeError("A reserved staff role ID is already in use. Resolve it before upgrading; no roles were overwritten.")

    for identifier, label, description, grants in ROLE_PRESETS:
        name = label
        suffix = 1
        while name.casefold() in names:
            name = f"{label} (built-in{f' {suffix}' if suffix > 1 else ''})"
            suffix += 1
        names.add(name.casefold())
        connection.execute(roles.insert().values(
            id=identifier, name=name, name_key=name.casefold(), description=description,
            permissions=list(grants), built_in=True, locked_permissions=list(grants),
        ))


def downgrade():
    connection = op.get_bind()
    metadata = sa.MetaData()
    links = sa.Table("user_roles", metadata, autoload_with=connection)
    if connection.execute(sa.select(links.c.role_id).where(links.c.role_id.in_(ROLE_IDS)).limit(1)).first():
        raise RuntimeError("Reassign users holding the built-in staff roles before downgrading. No assignments were removed.")
    roles = sa.Table("roles", metadata, autoload_with=connection)
    connection.execute(roles.delete().where(roles.c.id.in_(ROLE_IDS)))
