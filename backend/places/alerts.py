"""Tells the person who added a place or road report when other people engage with it.
Never names the other person, never raises, and one event notifies once."""
from notifications.service import notify


def tell_owner(obj, actor, title, body, key, kind_label=''):
    """obj is a Place or RoadReport; actor is whoever did it (never told about themselves)."""
    owner = getattr(obj, 'created_by', None)
    if owner is None or owner.pk == getattr(actor, 'pk', None) or not owner.is_active:
        return
    is_place = hasattr(obj, 'category_id')
    notify(owner, 'moderation', title, body,
           {'screen': 'contributions', 'target_type': 'place' if is_place else 'road_report', 'target_id': str(obj.pk)},
           dedupe_key=f'{key}'[:120])


def place_name(place):
    return f'"{place.name}"'


def tell_staff(actor, title, body, key, target_type, target_id):
    """Moderators hear about new reviews and pictures so they can look at them. Not the actor."""
    from django.contrib.auth import get_user_model
    from django.db.models import Q
    staff = get_user_model().objects.filter(is_active=True).filter(Q(is_staff=True) | Q(is_superuser=True))
    for user in staff.exclude(pk=getattr(actor, 'pk', None)).iterator():
        notify(user, 'moderation', title, body,
               {'screen': 'moderation', 'target_type': target_type, 'target_id': str(target_id)},
               dedupe_key=key[:120])
