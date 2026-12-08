from importlib import import_module

import pytest
import sqlalchemy as sa
from alembic.migration import MigrationContext
from alembic.operations import Operations

from app.domain.authentication.permissions import PERMISSIONS, STAFF_PRESET_ROLE_IDS
from tests.conftest import PASSWORD

migration = import_module("migrations.versions.0007_staff_roles")
ADMIN_ONLY = {"driver:access", "drivers:credentials", "users:view", "users:manage",
              "roles:manage", "settings:manage", "audit:view"}


@pytest.fixture
def presets(db_factory):
    with db_factory() as db:
        with Operations.context(MigrationContext.configure(db.connection())):
            migration.upgrade()
        db.commit()


@pytest.mark.parametrize(("role_id", "required", "excluded", "tracking", "manages_journeys"), [
    ("builtin-fleet-dispatcher", {"tracking:view", "journeys:manage", "vehicles:view", "drivers:view"},
     {"vehicles:manage", "drivers:manage", "analysis:view", "warehouse:manage"}, 200, 200),
    ("builtin-cargo-warehouse-coordinator", {"shipments:manage", "warehouse:manage", "journeys:view"},
     {"tracking:view", "journeys:manage", "analysis:view"}, 403, 403),
    ("builtin-gnss-security-analyst", {"gnss:view", "analysis:view", "alerts:manage", "incidents:manage", "reports:security"},
     {"tracking:view", "journeys:manage", "warehouse:manage"}, 403, 403),
    ("builtin-fleet-operations-manager", {"drivers:manage", "vehicles:manage", "tracking:view", "journeys:manage", "reports:operational"},
     {"warehouse:manage", "shipments:manage", "analysis:view", "alerts:manage"}, 200, 200),
])
def test_admin_provisions_staff_with_only_their_role_access(
    client, admin, presets, role_id, required, excluded, tracking, manages_journeys,
):
    _, _, headers = admin
    roles = {role["id"]: role for role in client.get("/api/v1/roles", headers=headers).json()}
    assert STAFF_PRESET_ROLE_IDS <= roles.keys()
    role = roles[role_id]
    grants = set(role["permissions"])
    assert required <= grants <= PERMISSIONS
    assert grants.isdisjoint(ADMIN_ONLY | excluded)
    assert role["builtIn"] and set(role["lockedPermissions"]) == grants
    assert client.put(f"/api/v1/roles/{role_id}", headers=headers, json={
        "name": role["name"], "description": role["description"], "permissions": [*role["permissions"], "users:manage"],
    }).status_code == 409
    assert client.delete(f"/api/v1/roles/{role_id}", headers=headers).status_code == 409

    body = {"name": "Staff User", "email": "operator@example.com", "password": PASSWORD, "roleIds": [role_id]}
    created = client.post("/api/v1/users", headers=headers, json=body)
    assert created.status_code == 201, created.text
    user = created.json()
    assert user["status"] == "pending" and user["mustChangePassword"] and user["driverId"] is None
    credentials = {"email": body["email"], "password": PASSWORD}
    assert client.post("/api/v1/auth/login", json=credentials).json()["code"] == "pending"
    assert client.patch(f"/api/v1/users/{user['id']}", headers=headers, json={"status": "active"}).status_code == 200
    temporary = client.post("/api/v1/auth/login", json=credentials).json()
    assert temporary["permissions"] == []
    temp_headers = {"Authorization": f"Bearer {temporary['token']}"}
    assert client.get("/api/v1/dashboard/summary", headers=temp_headers).json()["code"] == "password_change_required"
    changed = client.post("/api/v1/auth/change-password", headers=temp_headers, json={
        "currentPassword": PASSWORD, "newPassword": "PermanentPassword42",
    })
    assert changed.status_code == 200, changed.text
    session = changed.json()
    assert session["roleNames"] == [role["name"]] and set(session["permissions"]) == grants
    staff = {"Authorization": f"Bearer {session['token']}"}
    assert client.get("/api/v1/dashboard/summary", headers=staff).status_code == 200
    assert client.get("/api/v1/tracking/drivers", headers=staff).status_code == tracking
    assert client.get("/api/v1/journeys/options", headers=staff).status_code == manages_journeys
    assert client.get("/api/v1/tracking/me/assignments", headers=staff).status_code == 403
    assert client.get("/api/v1/users", headers=staff).status_code == 403
    assert client.post("/api/v1/users", headers=staff, json=body).status_code == 403


def test_seed_keeps_existing_custom_role_with_matching_name(db_factory):
    with db_factory() as db:
        roles = sa.Table("roles", sa.MetaData(), autoload_with=db.connection())
        db.execute(roles.insert().values(
            id="custom-dispatcher", name="Fleet Dispatcher", name_key="fleet dispatcher",
            description="Existing custom grants", built_in=False, permissions=["dashboard:view"], locked_permissions=[],
        ))
        with Operations.context(MigrationContext.configure(db.connection())):
            migration.upgrade()
        by_id = {row.id: row for row in db.execute(roles.select())}
        assert by_id["custom-dispatcher"].permissions == ["dashboard:view"]
        assert by_id["builtin-fleet-dispatcher"].name == "Fleet Dispatcher (built-in)"
        with Operations.context(MigrationContext.configure(db.connection())):
            migration.downgrade()
        assert set(db.scalars(sa.select(roles.c.id))) == {"builtin-driver", "custom-dispatcher"}
