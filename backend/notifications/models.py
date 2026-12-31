from django.conf import settings
from django.db import models


class DeviceToken(models.Model):
    """A phone that may be sent push notifications for one account."""
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='device_tokens')
    token = models.CharField(max_length=300, unique=True)
    platform = models.CharField(max_length=10, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    last_seen_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f'{self.user} · {self.platform or "device"}'


class Notification(models.Model):
    """One message in a person's inbox (shown in the apps' bell / inbox, and pushed to phones)."""

    class Kind(models.TextChoices):
        WELCOME = 'welcome', 'Welcome'
        BILLING = 'billing', 'Billing'
        PLAN = 'plan', 'Package'
        REMINDER = 'reminder', 'Service reminder'
        MODERATION = 'moderation', 'Community'
        APPEAL = 'appeal', 'Appeal'
        SYSTEM = 'system', 'Announcement'

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='notifications')
    kind = models.CharField(max_length=20, choices=Kind.choices, default=Kind.SYSTEM)
    title = models.CharField(max_length=140)
    body = models.CharField(max_length=500, blank=True)
    # Where tapping it should go, plus ids the app may need: {"screen": "billing", ...}
    data = models.JSONField(default=dict, blank=True)
    # Stops the same event notifying twice (e.g. "plan ends soon" for one period).
    dedupe_key = models.CharField(max_length=120, blank=True, default='')
    created_at = models.DateTimeField(auto_now_add=True)
    read_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-created_at', '-id']
        indexes = [models.Index(fields=['user', '-created_at'])]
        constraints = [
            models.UniqueConstraint(
                fields=['user', 'dedupe_key'], condition=~models.Q(dedupe_key=''),
                name='unique_notification_dedupe_per_user'),
        ]

    def __str__(self):
        return f'{self.user}: {self.title}'


class Announcement(models.Model):
    """A message from the platform team to everyone, sent from the super-admin screen."""

    title = models.CharField(max_length=140)
    body = models.CharField(max_length=500, blank=True)
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, on_delete=models.SET_NULL, related_name='+')
    created_at = models.DateTimeField(auto_now_add=True)
    recipients = models.PositiveIntegerField(default=0)
    category = models.CharField(max_length=12, default='info')
    audience = models.CharField(max_length=12, default='all')
    screen = models.CharField(max_length=20, blank=True, default='')
    pushed = models.BooleanField(default=True)

    class Meta:
        ordering = ['-created_at']
