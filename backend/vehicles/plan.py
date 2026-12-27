"""Plan rules that depend on vehicles: the slot count and the read-only rule.

Only ACTIVE vehicles use a slot, so deactivating or deleting one frees it. If a workspace ends
up over its vehicle limit (package expired or downgraded) nothing is deleted: the oldest
`limit` active vehicles stay editable and the rest become read-only until space is freed or the
package is upgraded.
"""
from access.services import AccessDenied, get_limit


class VehicleReadOnly(AccessDenied):
    def __init__(self, vehicle=None):
        super().__init__(
            "vehicle_read_only",
            "This vehicle is read-only because your package allows fewer vehicles. "
            "Upgrade, or deactivate another vehicle, to edit it again.",
        )
        self.extra = {"vehicle": str(vehicle.pk) if vehicle is not None else None}


def active_vehicles(workspace):
    from .models import Vehicle

    return Vehicle.objects.filter(workspace=workspace, is_active=True)


def read_only_vehicle_ids(workspace):
    """Set of vehicle ids (as str) that exceed the plan's vehicle limit."""
    limit = get_limit(workspace, "vehicles")
    if limit is None:
        return set()
    ids = list(active_vehicles(workspace).order_by("created_at", "pk").values_list("pk", flat=True))
    return {str(pk) for pk in ids[max(limit, 0):]}


def is_read_only(vehicle):
    if vehicle is None or vehicle.workspace_id is None or not vehicle.is_active:
        return False
    return str(vehicle.pk) in read_only_vehicle_ids(vehicle.workspace)


def ensure_writable(vehicle):
    if is_read_only(vehicle):
        raise VehicleReadOnly(vehicle)
