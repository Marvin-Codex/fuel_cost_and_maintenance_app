"""Sending push notifications through Firebase Cloud Messaging.

Credentials come from the environment, never from the repository:
  FIREBASE_CREDENTIALS_JSON  the whole service-account JSON, as one string, or
  FIREBASE_CREDENTIALS_FILE  a path to that file.
Without either, sending is switched off and every call is a harmless no-op, so development and
tests need nothing.
"""
import json
import logging
import os

from .models import DeviceToken

log = logging.getLogger(__name__)
_app = None
CHANNEL_ID = 'service_reminders'  # matches the channel the Flutter app creates


def _credentials():
    raw = os.environ.get('FIREBASE_CREDENTIALS_JSON', '').strip()
    if raw:
        return json.loads(raw)
    path = os.environ.get('FIREBASE_CREDENTIALS_FILE', '').strip()
    if path and os.path.exists(path):
        with open(path, encoding='utf-8') as handle:
            return json.load(handle)
    return None


def enabled():
    return bool(os.environ.get('FIREBASE_CREDENTIALS_JSON', '').strip() or os.environ.get('FIREBASE_CREDENTIALS_FILE', '').strip())


def _firebase():
    global _app
    if _app is None:
        import firebase_admin
        from firebase_admin import credentials
        info = _credentials()
        if info is None:
            return None
        _app = firebase_admin.initialize_app(credentials.Certificate(info))
    return _app


def problem():
    """Why pushes cannot be sent right now (a sentence), or None when they can."""
    if not enabled():
        return 'Firebase credentials are not set: set FIREBASE_CREDENTIALS_FILE or FIREBASE_CREDENTIALS_JSON.'
    path = os.environ.get('FIREBASE_CREDENTIALS_FILE', '').strip()
    if not os.environ.get('FIREBASE_CREDENTIALS_JSON', '').strip() and not os.path.exists(path):
        return f'FIREBASE_CREDENTIALS_FILE points to a file that does not exist: {path}'
    try:
        return None if _firebase() is not None else 'Firebase credentials could not be loaded.'
    except Exception as exc:  # bad JSON, wrong key type, missing package
        return f'Firebase credentials are not usable: {exc}'


_warned = False


def _warn_once():
    global _warned
    if not _warned:
        _warned = True
        log.warning('Push notifications are switched off: %s', problem())


def send_to_user(user, title, body, data=None):
    """Push to every phone the user signed in on. Returns how many were accepted."""
    tokens = list(DeviceToken.objects.filter(user=user).values_list('token', flat=True))
    if not tokens:
        return 0
    if not enabled():
        _warn_once()  # tokens exist but nothing can be sent: someone should know
        return 0
    try:
        app = _firebase()
        if app is None:
            return 0
        from firebase_admin import messaging
    except Exception:  # a bad key or missing package must never break the caller
        log.exception('Firebase is not usable')
        return 0
    sent = 0
    for token in tokens:
        message = messaging.Message(
            token=token,
            notification=messaging.Notification(title=title, body=body),
            data={k: str(v) for k, v in (data or {}).items()},
            android=messaging.AndroidConfig(priority='high', notification=messaging.AndroidNotification(channel_id=CHANNEL_ID)),
        )
        try:
            messaging.send(message, app=app)
            sent += 1
        except (messaging.UnregisteredError, messaging.SenderIdMismatchError):
            DeviceToken.objects.filter(token=token).delete()  # the app was removed or the token replaced
        except Exception:
            log.exception('Push failed')
    return sent
