"""Backend-owned permission keys shared by authorization and role validation."""

DRIVER_ROLE_ID = "builtin-driver"
STAFF_PRESET_ROLE_IDS = frozenset({
    "builtin-fleet-dispatcher",
    "builtin-cargo-warehouse-coordinator",
    "builtin-gnss-security-analyst",
    "builtin-fleet-operations-manager",
})

PERMISSIONS = frozenset({
    "driver:access",
    "dashboard:view", "tracking:view",
    "users:view", "users:manage",
    "roles:manage", "settings:manage", "audit:view",
    "vehicles:view", "vehicles:manage",
    "drivers:view", "drivers:manage", "drivers:credentials",
    "journeys:view", "journeys:manage", "shipments:view", "shipments:manage",
    "warehouse:view", "warehouse:manage", "gnss:view", "analysis:view",
    "alerts:view", "alerts:manage", "incidents:view", "incidents:manage",
    "reports:operational", "reports:security",
})
