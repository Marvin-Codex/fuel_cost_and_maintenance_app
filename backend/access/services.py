"""All access decisions live here. Views never look at roles or plans directly."""

import hashlib
import json
import uuid
from dataclasses import dataclass
from typing import Optional

from django.db import models, transaction
from django.db.models import Q

from .models import Membership, Plan, PlanChange, Role, Workspace
from .permissions_catalog import ALL_CODES


class AccessDenied(Exception):
    """Carries a machine-readable `code` the clients can act on."""

    def __init__(self, code, detail=""):
        super().__init__(detail or code)
        self.code = code
        self.extra = {}


class LimitExceeded(AccessDenied):
    def __init__(self, key, limit, used):
        super().__init__("limit_exceeded", f"Package limit reached for '{key}' ({used}/{limit}).")
        self.extra = {"limit_key": key, "limit": limit, "used": used}


class PlanRequired(AccessDenied):
    """The role allows it but the workspace's package does not include it: clients show an upgrade prompt."""

    def __init__(self, code, feature=""):
        super().__init__("plan_required", f"{feature or code} is not included in your package. Upgrade to use it.")
        required = (
            Plan.objects.filter(is_active=True, is_public=True, entitlements__code=code)
            .order_by("id").first()
        )
        self.extra = {
            "permission": code, "feature": feature or code,
            "required_plan": required.key if required else None,
            "required_plan_name": required.name if required else None,
        }


@dataclass(frozen=True)
class Access:
    workspace: Workspace
    membership: Optional[Membership]  # None only for a platform superuser who is not a member
    permissions: frozenset
    is_platform_admin: bool
    # What the role would allow without the package ceiling; lets us tell "ask your admin" from "upgrade".
    role_allowed: frozenset = frozenset()

    def denial(self, code):
        """The right error for a missing permission: upgrade prompt or plain denial."""
        from .permissions_catalog import PERMISSIONS

        if code in self.role_allowed:
            return PlanRequired(code, PERMISSIONS.get(code, ("", code))[1])
        return AccessDenied("permission_denied", f"Your role does not allow this ({code}).")

    def can(self, code):
        return self.is_platform_admin or code in self.permissions

    @property
    def vehicle_scope(self):
        if self.is_platform_admin or self.membership is None:
            return "all"
        return self.membership.effective_vehicle_scope


def _codes(qs):
    return set(qs.values_list("code", flat=True))


def plan_ceiling(workspace):
    """What the package includes for this workspace (plan + per-customer grants - revokes)."""
    base = _codes(workspace.plan.entitlements.all()) | _codes(workspace.entitlement_grants.all())
    return base - _codes(workspace.entitlement_revokes.all())


def resolve_access(user, workspace):
    """
    ceiling   = (plan.entitlements + workspace.grants) - workspace.revokes
    effective = ((role.permissions + membership.grants) & ceiling) - membership.denies
    Platform superuser: everything. No membership and not superuser: AccessDenied. Never 'viewer'.
    """
    if not workspace.is_active:
        raise AccessDenied("workspace_inactive", "This workspace is switched off.")
    workspace = apply_expiry(workspace)  # every code path sees the package as it is right now
    membership = (
        Membership.objects.select_related("role")
        .filter(user=user, workspace=workspace, is_active=True)
        .first()
    )
    if user.is_superuser:
        return Access(workspace, membership, frozenset(ALL_CODES), True)
    if membership is None:
        raise AccessDenied("not_a_member", "You are not a member of this workspace.")
    allowed = _codes(membership.role.permissions.all()) | _codes(membership.grants.all())
    effective = (allowed & plan_ceiling(workspace)) - _codes(membership.denies.all())
    return Access(workspace, membership, frozenset(effective), False, frozenset(allowed - _codes(membership.denies.all())))


# ---- plan lifecycle (expiry / downgrade) ----------------------------------------------------

def default_plan():
    return Plan.objects.filter(is_default=True).first()


def record_plan_change(workspace, kind, from_plan, to_plan, user=None, note="", expires_at=None):
    return PlanChange.objects.create(
        workspace=workspace, kind=kind, from_plan=from_plan, to_plan=to_plan,
        created_by=user, note=note[:300], expires_at=expires_at,
    )


def _tell_owners(workspace, kind, title, body, key):
    """Inbox message for each owner of a workspace (best effort, once per key)."""
    try:
        from notifications.service import notify
        for m in workspace.memberships.filter(role__key="owner").select_related("user"):
            notify(m.user, kind, title, body, {"screen": "billing"}, dedupe_key=key)
    except Exception:  # pragma: no cover
        pass


def notify_expiring(days=3, now=None):
    """Tells owners their paid period ends within `days`. Once per period. Returns workspaces told."""
    from datetime import timedelta
    from django.utils import timezone

    now = now or timezone.now()
    soon = Workspace.objects.filter(plan_expires_at__gt=now, plan_expires_at__lte=now + timedelta(days=days)).select_related("plan")
    n = 0
    for ws in soon:
        left = max(0, (ws.plan_expires_at - now).days)
        _tell_owners(ws, "plan", f"{ws.plan.name} ends soon",
                     f"Your package ends on {ws.plan_expires_at:%d %b %Y} ({left} day{'s' if left != 1 else ''} left). Renew in Billing to keep it.",
                     f"plan-expiring-{ws.pk}-{ws.plan_expires_at:%Y%m%d}")
        n += 1
    return n


def apply_expiry(workspace, now=None):
    """Lazy expiry: a paid period that ended moves the workspace to its scheduled plan (or the
    default free plan). Safe to call on every request; returns the up-to-date workspace."""
    from django.utils import timezone

    now = now or timezone.now()
    if workspace.plan_expires_at is None or workspace.plan_expires_at > now:
        return workspace
    with transaction.atomic():
        locked = Workspace.objects.select_for_update().select_related("plan").get(pk=workspace.pk)
        if locked.plan_expires_at is None or locked.plan_expires_at > now:
            return locked
        old, ended = locked.plan, locked.plan_expires_at
        scheduled = locked.scheduled_plan
        target = scheduled or default_plan() or old
        locked.plan, locked.plan_expires_at, locked.scheduled_plan = target, None, None
        locked.save(update_fields=["plan", "plan_expires_at", "scheduled_plan"])
        if target.pk != old.pk:
            record_plan_change(
                locked, PlanChange.Kind.DOWNGRADE if scheduled else PlanChange.Kind.EXPIRED, old, target,
                note="Your paid period ended." if not scheduled else "Scheduled downgrade applied.",
                expires_at=ended,
            )
            _tell_owners(locked, "plan", f"{old.name} has ended",
                         f"{locked.name} is now on the {target.name} package. Renew in Billing to get it back.",
                         f"plan-ended-{locked.pk}-{ended:%Y%m%d}")
        return locked


def get_active_workspace(user, requested=None):
    """Header X-Workspace picks one. Without it: the user's personal workspace, else their first."""
    mine = Workspace.objects.filter(
        is_active=True, memberships__user=user, memberships__is_active=True
    ).select_related("plan")
    if requested:
        try:
            wid = uuid.UUID(str(requested))
        except ValueError:
            raise AccessDenied("invalid_workspace", "X-Workspace must be a workspace id.")
        ws = mine.filter(pk=wid).first()
        if ws is None and user.is_superuser:
            ws = Workspace.objects.filter(pk=wid, is_active=True).select_related("plan").first()
        if ws is None:
            raise AccessDenied("not_a_member", "You are not a member of this workspace.")
        return apply_expiry(ws)
    ws = mine.order_by(models.Case(models.When(kind="personal", then=0), default=1), "created_at").first()
    if ws is None:
        raise AccessDenied("no_workspace", "This account has no workspace yet.")
    return apply_expiry(ws)


# ---- limits ---------------------------------------------------------------------------------

USAGE = {}  # key -> fn(workspace) -> int. Apps register what they count.


def register_usage(key, fn):
    USAGE[key] = fn


register_usage("members", lambda ws: ws.memberships.filter(is_active=True).count())


def get_limit(workspace, key):
    """None = unlimited. Missing everywhere = 0, so a new limit never silently becomes free."""
    if key in workspace.limit_overrides:
        return workspace.limit_overrides[key]
    return workspace.plan.limits.get(key, 0)


def get_usage(workspace, key):
    return USAGE.get(key, lambda ws: 0)(workspace)


def get_limit_map(workspace):
    keys = sorted(set(workspace.plan.limits) | set(workspace.limit_overrides))
    return {k: {"limit": get_limit(workspace, k), "used": get_usage(workspace, k)} for k in keys}


def check_limit(workspace, key, adding=1):
    limit = get_limit(workspace, key)
    if limit is None:
        return
    used = get_usage(workspace, key)
    if used + adding > limit:
        raise LimitExceeded(key, limit, used)


# ---- lifecycle ------------------------------------------------------------------------------

@transaction.atomic
def create_personal_workspace(user):
    existing = Workspace.objects.filter(memberships__user=user, kind="personal").first()
    if existing:
        return existing
    plan = Plan.objects.filter(is_default=True).first()
    if plan is None:
        # Seed data may not exist yet (e.g. mid-migration signals) — skip
        # quietly; the backfill command covers users created in that window.
        if Plan.objects.exists() and Role.objects.filter(workspace=None, key="owner").exists():
            raise RuntimeError("No default plan. Run migrate (seeds it) or mark a plan as default.")
        return None
    try:
        owner_role = Role.objects.get(workspace=None, key="owner")
    except Role.DoesNotExist:
        if Plan.objects.exists():
            raise RuntimeError("No owner role template. Run migrate to seed roles.")
        return None
    username = getattr(user, "username", None) or getattr(user, "get_username", lambda: str(user.pk))()
    ws = Workspace.objects.create(name=f"{username}'s account", kind="personal", plan=plan)
    Membership.objects.create(user=user, workspace=ws, role=owner_role)
    return ws


@transaction.atomic
def add_member(workspace, user, role_key, **extra):
    Workspace.objects.select_for_update().get(pk=workspace.pk)
    candidates = Role.objects.filter(Q(workspace=workspace) | Q(workspace__isnull=True), key=role_key)
    role = sorted(candidates, key=lambda r: r.workspace_id is None)[0] if candidates else None
    if role is None:
        raise ValueError(f"Unknown role '{role_key}' for this workspace.")
    existing = Membership.objects.filter(user=user, workspace=workspace).first()
    if existing and existing.is_active:
        raise ValueError("Already a member.")
    check_limit(workspace, "members")
    if extra.get("vehicle_scope", role.default_vehicle_scope) == "assigned":
        check_limit(workspace, "drivers")
    if existing:
        existing.role, existing.is_active = role, True
        existing.save()
        return existing
    return Membership.objects.create(user=user, workspace=workspace, role=role, **extra)


# ---- what offline clients cache -------------------------------------------------------------

def access_snapshot(user):
    """One entry per workspace the user belongs to. `version` changes only when rights or limit
    values change (not when usage changes), so a client can cheaply tell if its cache is stale."""
    out = []
    memberships = Membership.objects.filter(
        user=user, is_active=True, workspace__is_active=True
    ).select_related("workspace__plan", "role")
    for m in memberships:
        ws = apply_expiry(m.workspace)
        acc = resolve_access(user, ws)
        keys = sorted(set(ws.plan.limits) | set(ws.limit_overrides))
        from vehicles.plan import read_only_vehicle_ids

        read_only = sorted(read_only_vehicle_ids(ws))
        limits = {k: {"limit": get_limit(ws, k), "used": get_usage(ws, k)} for k in keys}
        stable = {
            "plan": ws.plan.key,
            "role": m.role.key,
            "permissions": sorted(acc.permissions),
            "vehicle_scope": acc.vehicle_scope,
            "limits": {k: v["limit"] for k, v in limits.items()},
            "read_only_vehicles": read_only,
            "plan_expires_at": ws.plan_expires_at.isoformat() if ws.plan_expires_at else None,
        }
        version = hashlib.sha1(json.dumps(stable, sort_keys=True).encode()).hexdigest()[:12]
        out.append({
            "workspace": {"id": str(ws.pk), "name": ws.name, "kind": ws.kind},
            "plan": {"key": ws.plan.key, "name": ws.plan.name},
            "role": {"key": m.role.key, "name": m.role.name},
            "permissions": stable["permissions"],
            "vehicle_scope": stable["vehicle_scope"],
            "limits": limits,
            "read_only_vehicles": read_only,
            "plan_expires_at": stable["plan_expires_at"],
            "scheduled_plan": ws.scheduled_plan.key if ws.scheduled_plan_id else None,
            "version": version,
        })
    return out
