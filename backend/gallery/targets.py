"""What a picture can be attached to, and the rules for each kind of target."""
import math
from dataclasses import dataclass

from django.core.exceptions import ObjectDoesNotExist, ValidationError
from django.http import Http404

from .models import Media

ON_SITE_METRES = 300


@dataclass
class Target:
    point: tuple | None          # where the thing is, to judge "taken on site"
    status: str                  # status a new picture from this user starts with
    per_user: int                # pictures one person may attach
    total: int                   # pictures the thing may hold
    video_per_user: int = 0      # short clips one person may attach (0 = none)
    video_total: int = 0


def metres(a, b):
    kx = 111320 * math.cos(math.radians(a[0]))
    return math.hypot((a[1] - b[1]) * kx, (a[0] - b[0]) * 110540)


def access_for(request):
    """The caller's access in the active workspace (same rules as the vehicle endpoints)."""
    from access.drf import WORKSPACE_HEADER
    from access.services import get_active_workspace, resolve_access
    if not request.user.is_authenticated:
        return None
    workspace = get_active_workspace(request.user, request.headers.get(WORKSPACE_HEADER))
    return resolve_access(request.user, workspace)


def is_staff(user):
    return bool(user.is_staff or user.is_superuser)


def resolve(purpose, target_id, user, access=None) -> Target:
    """Returns the rules for attaching to this target, or raises Http404 if the user may not."""
    from places.models import Place, RoadReport

    try:
        if purpose == Media.Purpose.PLACE:
            place = Place.objects.get(pk=target_id)
            mine_pending = place.status == Place.Status.PENDING and place.created_by_id == user.pk
            if not (place.status == Place.Status.APPROVED or mine_pending or is_staff(user)):
                raise Http404
            # Public place pictures wait for a moderator, unless a moderator added them.
            status = Media.Status.APPROVED if is_staff(user) else Media.Status.PENDING
            return Target((place.latitude, place.longitude), status, per_user=5, total=30,
                          video_per_user=1, video_total=6)
        if purpose == Media.Purpose.VEHICLE:
            from vehicles.scoping import vehicles_for
            if access is None or not access.can('vehicles.edit'):
                raise Http404
            vehicles_for(access).get(pk=target_id)
            return Target(None, Media.Status.APPROVED, per_user=8, total=8)
        if purpose == Media.Purpose.REPORT:
            report = RoadReport.objects.get(pk=target_id)
            if report.status != RoadReport.Status.ACTIVE:
                raise Http404
            return Target((report.latitude, report.longitude), Media.Status.APPROVED,
                          per_user=3, total=12, video_per_user=1, video_total=3)
    except (Place.DoesNotExist, RoadReport.DoesNotExist, ObjectDoesNotExist, ValueError, ValidationError):
        raise Http404
    raise Http404


def visible_to(qs, user):
    """Approved pictures for everyone; your own pending ones; everything for moderators."""
    from django.db.models import Q
    if user.is_authenticated and is_staff(user):
        return qs
    q = Q(status=Media.Status.APPROVED)
    if user.is_authenticated:
        q |= Q(owner=user)
    return qs.filter(q)
