"""Deleting an account and everything that belongs to it.

What goes: the profile and sign-ins, vehicles, fuel, trips (and any share links), service records,
reminders, trackers, your places, road reports, reviews, votes, flags, pictures and videos (files
included), payment screenshots, notifications, devices and appeals.
What stays: moderation history written by staff (the log of who did what), with no link to an account,
and short-lived backups until they are overwritten. Both are in the Privacy Policy."""
from django.core import signing
from django.db import transaction
from rest_framework.exceptions import PermissionDenied, ValidationError

import secrets

CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'  # no look-alikes
CHALLENGE_SECONDS = 600
_SALT = 'account-deletion'


def new_challenge(user):
    """A random text to retype, plus a signed token that proves the server issued it to this user."""
    code = ''.join(secrets.choice(CODE_ALPHABET) for _ in range(6))
    token = signing.dumps({'uid': str(user.pk), 'code': code}, salt=_SALT)
    return {'code': code, 'token': token, 'expires_in': CHALLENGE_SECONDS}


def check_challenge(user, token, typed):
    try:
        data = signing.loads(str(token or ''), salt=_SALT, max_age=CHALLENGE_SECONDS)
    except signing.BadSignature:  # includes expiry
        raise ValidationError({'detail': 'The confirmation expired. Start again.'})
    if data.get('uid') != str(user.pk):
        raise ValidationError({'detail': 'The confirmation does not belong to this account.'})
    if str(typed or '').strip().upper() != data['code']:
        raise ValidationError({'detail': 'The text you typed does not match.'})


def blockers(user):
    """Reasons this account cannot be deleted yet, as plain sentences (empty list = can delete)."""
    from access.models import Membership
    out = []
    if user.is_superuser:
        out.append('Platform admin accounts cannot be deleted here. Ask another admin to remove your admin rights first.')
    mine = Membership.objects.filter(user=user, is_active=True, role__key='owner').select_related('workspace')
    for m in mine:
        ws = m.workspace
        others = Membership.objects.filter(workspace=ws, is_active=True).exclude(user=user)
        other_owner = others.filter(role__key='owner').exists()
        if others.exists() and not other_owner:
            out.append(f'You are the only owner of "{ws.name}", which has other members. '
                       'Make someone else an owner, or remove the other members, first.')
    return out


def _heir(workspace, leaving):
    """Another active member to take over things a leaving person created: an owner first."""
    from access.models import Membership
    rest = Membership.objects.filter(workspace=workspace, is_active=True).exclude(user=leaving).select_related('user')
    m = rest.filter(role__key='owner').first() or rest.first()
    return m.user if m else None


@transaction.atomic
def delete_account(user):
    """Removes the user and their data. Call blockers() first; this raises if any remain."""
    from access.models import Membership, Workspace
    from gallery.models import Media
    from places.models import FuelPrice as PlaceFuelPrice, Place, RoadReport
    from trackers.models import Tracker
    from telemetry.models import TelemetryDevice
    from trips.models import TripShare
    from accounts.models import Membership as OrgMembership, Organization
    from places import moderation

    if blockers(user):
        raise PermissionDenied('This account cannot be deleted yet.')
    uid = str(user.pk)

    # 1. Workspaces nobody else belongs to go with the person (their vehicles, trackers, everything in them).
    memberships = list(Membership.objects.filter(user=user).select_related('workspace'))
    alone = [m.workspace_id for m in memberships
             if not Membership.objects.filter(workspace_id=m.workspace_id, is_active=True).exclude(user=user).exists()]
    Tracker.objects.filter(workspace_id__in=alone).delete()
    TelemetryDevice.objects.filter(workspace_id__in=alone).delete()

    # 2. Shared workspaces: hand what the person registered to someone who stays, so nobody else loses it.
    for model in (Tracker, TelemetryDevice):
        for item in model.objects.filter(created_by=user):
            heir = _heir(item.workspace, user)
            if heir is None:
                item.delete()
            else:
                item.created_by = heir
                item.save(update_fields=['created_by'])
    for org in Organization.objects.filter(created_by=user):
        others = OrgMembership.objects.filter(organization=org).exclude(user=user).select_related('user').first()
        if others is None:
            org.delete()
        else:
            org.created_by = others.user
            org.save(update_fields=['created_by'])

    # 3. Community contributions, with the pictures and videos people attached to them.
    place_ids = [str(p) for p in Place.objects.filter(created_by=user).values_list('pk', flat=True)]
    report_ids = [str(r) for r in RoadReport.objects.filter(created_by=user).values_list('pk', flat=True)]
    Media.objects.filter(purpose=Media.Purpose.PLACE, target_id__in=place_ids).delete()
    Media.objects.filter(purpose=Media.Purpose.REPORT, target_id__in=report_ids).delete()
    Place.objects.filter(pk__in=place_ids).delete()
    RoadReport.objects.filter(pk__in=report_ids).delete()
    PlaceFuelPrice.objects.filter(reported_by=user).delete()
    TripShare.objects.filter(created_by=user).delete()  # shared links stop working immediately

    # Payments are kept for accounting, unlinked (the foreign keys are SET_NULL). Nothing is left to review on
    # open requests, and the screenshots are personal, so those go; the amounts, references and dates stay.
    from billing.models import PaymentProof, PaymentRequest
    mine = PaymentRequest.objects.filter(user=user)
    mine.filter(status='pending').delete()
    for proof in PaymentProof.objects.filter(request__in=mine):
        proof.delete()

    # 4. Now the workspaces and then the account itself; everything that points at the user cascades.
    Workspace.objects.filter(pk__in=alone).delete()
    moderation.record(None, 'account.delete', 'user', uid, 'Deleted account')
    user.delete()
