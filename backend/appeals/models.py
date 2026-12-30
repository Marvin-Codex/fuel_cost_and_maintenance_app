import uuid

from django.conf import settings
from django.db import models


class Appeal(models.Model):
    """A person asking moderators to look again at community content of theirs that was hidden."""

    class Status(models.TextChoices):
        OPEN = 'open', 'Waiting for a moderator'
        RESTORED = 'restored', 'Upheld: content restored'
        DENIED = 'denied', 'Declined'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='appeals')
    target_type = models.CharField(max_length=12)  # place | review | road_report | media
    target_id = models.CharField(max_length=40)
    label = models.CharField(max_length=200, blank=True)
    message = models.CharField(max_length=1000)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.OPEN)
    response = models.CharField(max_length=1000, blank=True)
    decided_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name='+')
    created_at = models.DateTimeField(auto_now_add=True)
    decided_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [models.Index(fields=['status', '-created_at'])]
        constraints = [
            models.UniqueConstraint(
                fields=['user', 'target_type', 'target_id'], condition=models.Q(status='open'),
                name='one_open_appeal_per_target'),
        ]
