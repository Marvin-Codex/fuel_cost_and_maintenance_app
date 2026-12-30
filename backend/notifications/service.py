"""The one place that creates notifications: an inbox row, and a phone push when allowed."""
import logging

from django.db import IntegrityError, transaction

from . import fcm
from .models import Notification

log = logging.getLogger(__name__)
KEEP_PER_USER = 200  # older ones are trimmed so the table cannot grow without bound


def notify(user, kind, title, body='', data=None, *, push=True, dedupe_key=''):
    """Adds to the user's inbox and (when push is on and they allow it) pushes to their phones.

    Never raises: a notification problem must not break the action that caused it.
    Returns the Notification, or None when it was a duplicate or could not be saved."""
    # ids may be UUIDs; the inbox stores plain JSON.
    data = {k: v if isinstance(v, (int, float, bool, str, type(None))) else str(v) for k, v in (data or {}).items()}
    try:
        with transaction.atomic():
            item = Notification.objects.create(
                user=user, kind=kind, title=title[:140], body=body[:500],
                data=data, dedupe_key=dedupe_key)
    except IntegrityError:
        return None  # already sent for this event
    except Exception:  # pragma: no cover - defensive
        log.exception('Could not store a notification')
        return None
    _trim(user)
    if push and _wants_push(user, kind):
        try:
            fcm.send_to_user(user, title, body, {'type': kind, 'notification_id': item.pk, **data})
        except Exception:  # pragma: no cover - push is best effort
            log.exception('Push failed')
    return item


def _wants_push(user, kind):
    from preferences.models import UserPreference
    prefs = UserPreference.objects.filter(user=user).first()
    if prefs is None:
        return True
    return prefs.notifications_enabled and kind not in (prefs.muted_notification_kinds or [])


def _trim(user):
    extra = Notification.objects.filter(user=user).order_by('-created_at', '-id').values_list('pk', flat=True)[KEEP_PER_USER:]
    ids = list(extra)
    if ids:
        Notification.objects.filter(pk__in=ids).delete()
