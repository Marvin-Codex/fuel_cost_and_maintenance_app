import uuid

from django.conf import settings
from django.core.files.storage import storages
from django.db import models
from django.db.models.signals import post_delete
from django.dispatch import receiver


def public_storage():
    """Pictures are meant to be seen by anyone on the map, unlike private payment proofs."""
    return storages['public_media']


# Folder under MEDIA_ROOT (and the bucket) for each kind of picture.
FOLDERS = {'avatar': 'avatars', 'place': 'places', 'report': 'reports', 'vehicle': 'vehicles'}
PUBLIC_FOLDERS = tuple(FOLDERS.values())


def media_path(instance, filename):
    return f'{FOLDERS[instance.purpose]}/{instance.id}/{filename}'


class Media(models.Model):
    """One picture (later also a video) attached to a user, place, report or vehicle."""

    class Kind(models.TextChoices):
        IMAGE = 'image', 'Image'
        VIDEO = 'video', 'Video'

    class Purpose(models.TextChoices):
        AVATAR = 'avatar', 'Profile picture'
        PLACE = 'place', 'Place'
        REPORT = 'report', 'Road report'
        VEHICLE = 'vehicle', 'Vehicle'

    class Status(models.TextChoices):
        APPROVED = 'approved', 'Approved'
        PENDING = 'pending', 'Waiting for review'
        HIDDEN = 'hidden', 'Hidden'
        REJECTED = 'rejected', 'Rejected'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    owner = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='media')
    kind = models.CharField(max_length=8, choices=Kind.choices, default=Kind.IMAGE)
    purpose = models.CharField(max_length=10, choices=Purpose.choices)
    target_id = models.CharField(max_length=64, db_index=True)  # the thing it belongs to
    file = models.FileField(upload_to=media_path, storage=public_storage, max_length=300)
    thumb = models.FileField(upload_to=media_path, storage=public_storage, max_length=300)
    width = models.PositiveIntegerField(default=0)
    height = models.PositiveIntegerField(default=0)
    size_bytes = models.PositiveIntegerField(default=0)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.APPROVED)
    taken_on_site = models.BooleanField(default=False)
    review_note = models.CharField(max_length=280, blank=True)  # moderator's reason when rejected/hidden
    reviewed_at = models.DateTimeField(null=True, blank=True)  # when a moderator last rejected/hid/approved it
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [models.Index(fields=['purpose', 'target_id', 'status'], name='media_target_idx')]


@receiver(post_delete, sender=Media)
def _remove_files(sender, instance, **kwargs):
    for f in {instance.file.name, instance.thumb.name}:
        if f:
            instance.file.storage.delete(f)
