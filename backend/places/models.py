import uuid
from django.db import models
from django.conf import settings
from django.core.validators import MinValueValidator, MaxValueValidator
from django.db.models import Q

from places.services.geohash import encode_geohash, haversine_m


class Category(models.Model):
    id = models.SlugField(primary_key=True, max_length=50) # mechanic, fuel, ev_charging, battery_swap, lodging
    name = models.CharField(max_length=100)
    icon = models.CharField(max_length=50, blank=True)
    attribute_schema = models.JSONField(default=dict, blank=True) # JSON schema for category attributes
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        verbose_name_plural = 'Categories'

    def __str__(self):
        return self.name


class Specialization(models.Model):
    id = models.SlugField(primary_key=True, max_length=50) # e.g. engine, transmission, electrical
    category = models.ForeignKey(Category, on_delete=models.CASCADE, related_name='specializations')
    name = models.CharField(max_length=100)

    class Meta:
        unique_together = ('category', 'name')

    def __str__(self):
        return f"{self.category.name} - {self.name}"


class Place(models.Model):
    STATUS_PENDING = 'pending'
    STATUS_APPROVED = 'approved'
    STATUS_HIDDEN = 'hidden'
    STATUS_CHOICES = [
        (STATUS_PENDING, 'Pending'),
        (STATUS_APPROVED, 'Approved'),
        (STATUS_HIDDEN, 'Hidden'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    category = models.ForeignKey(Category, on_delete=models.CASCADE, related_name='places')
    specializations = models.ManyToManyField(Specialization, blank=True, related_name='places')
    name = models.CharField(max_length=255)
    description = models.TextField(blank=True)

    # Spatial location. Plain lat/lng floats + precision-5 geohash cell so the
    # schema runs on plain SQLite (local dev) and plain Postgres (Neon) with no
    # PostGIS/GDAL native dependency. The geohash column powers delta sync
    # (cells parameter) and bbox filtering; distance is computed via haversine.
    lat = models.FloatField(db_index=True)
    lng = models.FloatField(db_index=True)
    geohash = models.CharField(max_length=12, db_index=True)

    address_text = models.CharField(max_length=500, blank=True)
    phone = models.CharField(max_length=50, blank=True)
    whatsapp = models.CharField(max_length=50, blank=True)
    email = models.EmailField(blank=True)

    hours = models.JSONField(default=dict, blank=True)
    attributes = models.JSONField(default=dict, blank=True)

    source = models.CharField(max_length=50, default='user') # 'osm', 'ocm', 'user', 'curator'
    external_id = models.CharField(max_length=255, blank=True, null=True, db_index=True)

    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=STATUS_PENDING, db_index=True)
    verified = models.BooleanField(default=False)

    rating_avg = models.FloatField(default=0.0)
    rating_count = models.IntegerField(default=0)

    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name='suggested_places')
    client_id = models.UUIDField(null=True, blank=True, db_index=True) # For client-side idempotency

    server_updated_at = models.DateTimeField(auto_now=True, db_index=True)
    deleted_at = models.DateTimeField(null=True, blank=True, db_index=True) # Soft delete tombstone

    class Meta:
        indexes = [
            models.Index(fields=['status', 'category']),
            models.Index(fields=['server_updated_at']),
            models.Index(fields=['geohash', 'status']),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['source', 'external_id'],
                condition=Q(external_id__isnull=False) & ~Q(external_id=''),
                name='unique_source_external_id'
            ),
            models.UniqueConstraint(
                fields=['created_by', 'client_id'],
                condition=Q(client_id__isnull=False),
                name='unique_user_client_id_place'
            )
        ]

    def save(self, *args, **kwargs):
        if self.lat is not None and self.lng is not None:
            self.geohash = encode_geohash(self.lat, self.lng, precision=5)
        super().save(*args, **kwargs)

    def distance_to(self, lat, lng):
        """Great-circle distance in meters from this place to a point."""
        return haversine_m(self.lat, self.lng, lat, lng)

    def __str__(self):
        return f"{self.name} ({self.category.name})"


class Review(models.Model):
    STATUS_PUBLISHED = 'published'
    STATUS_PENDING = 'pending'
    STATUS_HIDDEN = 'hidden'
    STATUS_CHOICES = [
        (STATUS_PUBLISHED, 'Published'),
        (STATUS_PENDING, 'Pending'),
        (STATUS_HIDDEN, 'Hidden'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    place = models.ForeignKey(Place, on_delete=models.CASCADE, related_name='reviews')
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='place_reviews')
    rating = models.IntegerField(validators=[MinValueValidator(1), MaxValueValidator(5)])
    text = models.TextField(blank=True)
    visited_verified = models.BooleanField(default=False)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=STATUS_PUBLISHED)
    client_id = models.UUIDField(null=True, blank=True, db_index=True)

    server_updated_at = models.DateTimeField(auto_now=True, db_index=True)
    deleted_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['place', 'user'], name='unique_place_user_review')
        ]
        indexes = [
            models.Index(fields=['place', 'status']),
            models.Index(fields=['server_updated_at']),
        ]

    def __str__(self):
        return f"Review {self.rating}★ for {self.place.name} by {self.user}"


class ReviewVote(models.Model):
    review = models.ForeignKey(Review, on_delete=models.CASCADE, related_name='votes')
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='review_votes')
    helpful = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['review', 'user'], name='unique_review_user_vote')
        ]


class FuelPriceReport(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    place = models.ForeignKey(Place, on_delete=models.CASCADE, related_name='fuel_price_reports')
    fuel_type = models.CharField(max_length=50) # petrol, diesel, ev, etc.
    price = models.DecimalField(max_digits=10, decimal_places=2, validators=[MinValueValidator(0)])
    currency = models.CharField(max_length=10, default='USD')
    reported_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, related_name='fuel_price_reports')
    reported_at = models.DateTimeField(auto_now_add=True, db_index=True)
    client_id = models.UUIDField(null=True, blank=True, db_index=True)
    server_updated_at = models.DateTimeField(auto_now=True, db_index=True)

    class Meta:
        indexes = [
            models.Index(fields=['place', 'fuel_type', 'reported_at']),
        ]


class PlaceEditProposal(models.Model):
    STATUS_PENDING = 'pending'
    STATUS_ACCEPTED = 'accepted'
    STATUS_REJECTED = 'rejected'
    STATUS_CHOICES = [
        (STATUS_PENDING, 'Pending'),
        (STATUS_ACCEPTED, 'Accepted'),
        (STATUS_REJECTED, 'Rejected'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    place = models.ForeignKey(Place, on_delete=models.CASCADE, related_name='edit_proposals')
    proposed_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='place_edit_proposals')
    changes = models.JSONField(default=dict) # Dict of proposed field changes
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=STATUS_PENDING, db_index=True)
    reviewed_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name='reviewed_proposals')
    reviewed_at = models.DateTimeField(null=True, blank=True)
    reason = models.TextField(blank=True) # Reason for acceptance/rejection
    client_id = models.UUIDField(null=True, blank=True, db_index=True)
    server_updated_at = models.DateTimeField(auto_now=True, db_index=True)

    class Meta:
        indexes = [
            models.Index(fields=['status', 'server_updated_at']),
        ]


class Flag(models.Model):
    TARGET_PLACE = 'place'
    TARGET_REVIEW = 'review'
    TARGET_REPORT = 'report'
    TARGET_CHOICES = [
        (TARGET_PLACE, 'Place'),
        (TARGET_REVIEW, 'Review'),
        (TARGET_REPORT, 'Report'),
    ]

    STATUS_OPEN = 'open'
    STATUS_UPHELD = 'upheld'
    STATUS_DISMISSED = 'dismissed'
    STATUS_CHOICES = [
        (STATUS_OPEN, 'Open'),
        (STATUS_UPHELD, 'Upheld'),
        (STATUS_DISMISSED, 'Dismissed'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    target_type = models.CharField(max_length=20, choices=TARGET_CHOICES)
    target_id = models.UUIDField(db_index=True)
    reason = models.CharField(max_length=100)
    note = models.TextField(blank=True)
    flagged_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='content_flags')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=STATUS_OPEN, db_index=True)
    handled_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name='handled_flags')
    handled_at = models.DateTimeField(null=True, blank=True)
    resolution_note = models.TextField(blank=True)
    client_id = models.UUIDField(null=True, blank=True, db_index=True)
    server_updated_at = models.DateTimeField(auto_now=True, db_index=True)

    class Meta:
        indexes = [
            models.Index(fields=['target_type', 'target_id', 'status']),
            models.Index(fields=['status', 'server_updated_at']),
        ]


class ModerationAction(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    moderator = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, related_name='moderation_actions')
    target_type = models.CharField(max_length=20)
    target_id = models.UUIDField(db_index=True)
    action = models.CharField(max_length=50) # hide, restore, approve, reject, edit, suspend
    notes = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)


class UserTrust(models.Model):
    LEVEL_NEW = 0
    LEVEL_TRUSTED = 1
    LEVEL_EXPERT = 2
    LEVEL_CHOICES = [
        (LEVEL_NEW, 'New Contributor'),
        (LEVEL_TRUSTED, 'Trusted Contributor'),
        (LEVEL_EXPERT, 'Expert Curator'),
    ]

    user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='trust_profile')
    level = models.IntegerField(choices=LEVEL_CHOICES, default=LEVEL_NEW)
    approved_count = models.IntegerField(default=0)
    rejected_count = models.IntegerField(default=0)
    upheld_flags_count = models.IntegerField(default=0)
    suspended_until = models.DateTimeField(null=True, blank=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.user} - Level {self.level}"
