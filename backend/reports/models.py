import uuid
from django.db import models
from django.conf import settings
from django.core.validators import MinValueValidator, MaxValueValidator

from places.services.geohash import encode_geohash


class ReportTypeConfig(models.Model):
    type_key = models.SlugField(primary_key=True, max_length=50) # danger, accident, traffic, roadwork, closure, flood, police, hazard
    name = models.CharField(max_length=100)
    default_ttl_hours = models.IntegerField(default=6)
    icon = models.CharField(max_length=50, blank=True)

    def __str__(self):
        return self.name


class Report(models.Model):
    STATUS_ACTIVE = 'active'
    STATUS_EXPIRED = 'expired'
    STATUS_HIDDEN = 'hidden'
    STATUS_CHOICES = [
        (STATUS_ACTIVE, 'Active'),
        (STATUS_EXPIRED, 'Expired'),
        (STATUS_HIDDEN, 'Hidden'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    report_type = models.ForeignKey(ReportTypeConfig, on_delete=models.PROTECT, related_name='reports')
    # Plain lat/lng floats + precision-5 geohash — no PostGIS/GDAL dependency.
    lat = models.FloatField(db_index=True)
    lng = models.FloatField(db_index=True)
    geohash = models.CharField(max_length=12, db_index=True)
    radius_m = models.IntegerField(default=200)
    note = models.TextField(blank=True)
    severity = models.IntegerField(default=1, validators=[MinValueValidator(1), MaxValueValidator(3)])

    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, related_name='created_reports')
    source = models.CharField(max_length=50, default='user')

    created_at = models.DateTimeField(auto_now_add=True, db_index=True)
    expires_at = models.DateTimeField(db_index=True)

    confirmations = models.IntegerField(default=0)
    dismissals = models.IntegerField(default=0)

    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=STATUS_ACTIVE, db_index=True)
    client_id = models.UUIDField(null=True, blank=True, db_index=True)
    server_updated_at = models.DateTimeField(auto_now=True, db_index=True)

    class Meta:
        indexes = [
            models.Index(fields=['status', 'expires_at']),
            models.Index(fields=['server_updated_at']),
            models.Index(fields=['geohash', 'status']),
        ]

    def save(self, *args, **kwargs):
        if self.lat is not None and self.lng is not None:
            self.geohash = encode_geohash(self.lat, self.lng, precision=5)
        super().save(*args, **kwargs)

    def __str__(self):
        return f"{self.report_type} at ({self.lat:.4f}, {self.lng:.4f})"


class ReportVote(models.Model):
    VALUE_CONFIRM = 'confirm'
    VALUE_DISMISS = 'dismiss'
    VALUE_CHOICES = [
        (VALUE_CONFIRM, 'Confirm'),
        (VALUE_DISMISS, 'Dismiss'),
    ]

    report = models.ForeignKey(Report, on_delete=models.CASCADE, related_name='votes')
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='report_votes')
    value = models.CharField(max_length=20, choices=VALUE_CHOICES)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['report', 'user'], name='unique_report_user_vote')
        ]
