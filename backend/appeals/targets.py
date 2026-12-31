"""Finding the thing being appealed: who made it, whether it is hidden, and how to put it back."""
from dataclasses import dataclass
from typing import Callable

from gallery.models import Media
from places import moderation

TYPES = ('place', 'review', 'road_report', 'media')


@dataclass
class Target:
    obj: object
    author: object
    label: str
    hidden: bool
    restore: Callable[[], None]


def _media_restore(m):
    def go():
        m.status = Media.Status.APPROVED
        m.save(update_fields=['status'])
    return go


def find(target_type, target_id):
    if target_type == 'media':
        m = Media.objects.filter(pk=target_id).select_related('owner').first() if _is_uuid(target_id) else None
        if m is None:
            return None
        noun = 'video' if m.kind == Media.Kind.VIDEO else 'picture'
        return Target(m, m.owner, f'{noun} ({m.purpose})', m.status in (Media.Status.HIDDEN, Media.Status.REJECTED), _media_restore(m))
    if target_type not in TYPES or not _is_uuid(target_id):
        return None
    obj = moderation.get_target(target_type, target_id)
    if obj is None:
        return None
    author = getattr(obj, 'created_by', None) or getattr(obj, 'user', None)
    return Target(obj, author, moderation.label_for(obj), getattr(obj, 'status', '') == 'hidden' and not getattr(obj, 'author_deactivated', False),
                  lambda: moderation.unhide_target(obj))


def _is_uuid(value):
    import uuid
    try:
        uuid.UUID(str(value))
        return True
    except ValueError:
        return False
