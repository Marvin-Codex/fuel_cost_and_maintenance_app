import uuid

from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models


class Category(models.Model):
    """Kind of place (mechanic, fuel station...). Data-driven so staff can add kinds in the admin."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    slug = models.SlugField(max_length=50, unique=True)
    name = models.CharField(max_length=80)
    icon = models.CharField(max_length=50, blank=True, help_text='Material icon name, e.g. build')
    color = models.CharField(max_length=9, blank=True, help_text='Hex colour, e.g. #0C5B55')
    sort_order = models.PositiveSmallIntegerField(default=0)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['sort_order', 'name']
        verbose_name_plural = 'categories'

    def __str__(self):
        return self.name


class Specialization(models.Model):
    """What a garage is good at (engine, tyres...). Data-driven, managed in the admin."""

    slug = models.SlugField(max_length=40, primary_key=True)
    name = models.CharField(max_length=80)
    sort_order = models.PositiveSmallIntegerField(default=0)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['sort_order', 'name']

    def __str__(self):
        return self.name


class Place(models.Model):
    class Status(models.TextChoices):
        PENDING = 'pending', 'Pending review'
        APPROVED = 'approved', 'Approved'
        HIDDEN = 'hidden', 'Hidden'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    category = models.ForeignKey(Category, on_delete=models.PROTECT, related_name='places')
    name = models.CharField(max_length=150)
    description = models.TextField(blank=True, max_length=2000)
    latitude = models.FloatField(validators=[MinValueValidator(-90), MaxValueValidator(90)])
    longitude = models.FloatField(validators=[MinValueValidator(-180), MaxValueValidator(180)])
    address_text = models.CharField(max_length=255, blank=True)
    phone = models.CharField(max_length=30, blank=True)
    whatsapp = models.CharField(max_length=30, blank=True)
    email = models.EmailField(blank=True)
    hours = models.JSONField(default=dict, blank=True)
    specializations = models.ManyToManyField(Specialization, blank=True, related_name='places')

    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PENDING)
    verified = models.BooleanField(default=False, help_text='Confirmed by staff')
    review_note = models.CharField(max_length=280, blank=True)  # moderator's reason when declined/hidden
    author_deactivated = models.BooleanField(default=False)  # the author took it down themselves
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True,
        on_delete=models.SET_NULL, related_name='created_places',
    )

    # Denormalised from Review; maintained in signals.py.
    rating_avg = models.FloatField(default=0)
    rating_count = models.PositiveIntegerField(default=0)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['name']
        indexes = [
            models.Index(fields=['status', 'latitude', 'longitude'], name='place_status_geo_idx'),
            models.Index(fields=['category', 'status'], name='place_cat_status_idx'),
        ]

    def __str__(self):
        return self.name

    def recompute_rating(self):
        agg = self.reviews.filter(status=Review.Status.PUBLISHED).aggregate(
            avg=models.Avg('rating'), n=models.Count('id')
        )
        Place.objects.filter(pk=self.pk).update(
            rating_avg=round(agg['avg'] or 0, 2), rating_count=agg['n']
        )


class Review(models.Model):
    class Status(models.TextChoices):
        PUBLISHED = 'published', 'Published'
        HIDDEN = 'hidden', 'Hidden'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    place = models.ForeignKey(Place, on_delete=models.CASCADE, related_name='reviews')
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='place_reviews'
    )
    rating = models.PositiveSmallIntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(5)]
    )
    text = models.TextField(blank=True, max_length=2000)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PUBLISHED)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']
        constraints = [
            models.UniqueConstraint(fields=['place', 'user'], name='one_review_per_user_place'),
            models.CheckConstraint(
                condition=models.Q(rating__gte=1) & models.Q(rating__lte=5),
                name='review_rating_1_to_5',
            ),
        ]

    def __str__(self):
        return f'{self.rating}★ {self.place_id}'


class RoadReport(models.Model):
    """A short-lived, crowd-sourced road condition (accident, police, flood...).

    Reports go live immediately because they are only useful while fresh; moderation is after the
    fact (staff can hide). They expire on their own: confirmations extend the life, 'cleared'
    votes end it early.
    """

    class Kind(models.TextChoices):
        ACCIDENT = 'accident', 'Accident'
        POLICE = 'police', 'Police checkpoint'
        ROADBLOCK = 'roadblock', 'Road closed'
        TRAFFIC = 'traffic', 'Heavy traffic'
        POTHOLE = 'pothole', 'Pothole / bad road'
        FLOOD = 'flood', 'Flooding'
        BREAKDOWN = 'breakdown', 'Broken-down vehicle'
        HAZARD = 'hazard', 'Other hazard'
        # Security: areas rather than single spots, and they linger much longer.
        THEFT = 'theft', 'Theft hotspot'
        ROBBERY = 'robbery', 'Robbery / hijacking'
        UNSAFE = 'unsafe', 'Unsafe area'
        SUSPICIOUS = 'suspicious', 'Suspicious activity'

    class Status(models.TextChoices):
        ACTIVE = 'active', 'Active'
        RESOLVED = 'resolved', 'Cleared'
        HIDDEN = 'hidden', 'Hidden by moderator'

    # Hours a fresh report stays visible. Potholes outlive accidents.
    TTL_HOURS = {
        'accident': 3, 'police': 2, 'roadblock': 6, 'traffic': 1,
        'pothole': 24 * 14, 'flood': 12, 'breakdown': 2, 'hazard': 6,
        'theft': 24 * 14, 'robbery': 24 * 14, 'unsafe': 24 * 30, 'suspicious': 24 * 3,
    }
    # Danger zones are drawn as a circle of this radius (metres); other kinds are pins.
    ZONE_RADIUS_M = {'theft': 300, 'robbery': 400, 'unsafe': 500, 'suspicious': 200}
    CLEAR_THRESHOLD = 3   # net 'cleared' votes that end a report early
    MAX_LIFE_FACTOR = 3   # confirmations can stretch life to at most 3x the base TTL

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    kind = models.CharField(max_length=12, choices=Kind.choices)
    note = models.CharField(max_length=280, blank=True)
    latitude = models.FloatField(validators=[MinValueValidator(-90), MaxValueValidator(90)])
    longitude = models.FloatField(validators=[MinValueValidator(-180), MaxValueValidator(180)])
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.ACTIVE)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, on_delete=models.SET_NULL, related_name='road_reports',
    )
    confirm_count = models.PositiveIntegerField(default=0)
    clear_count = models.PositiveIntegerField(default=0)
    review_note = models.CharField(max_length=280, blank=True)
    author_deactivated = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)
    expires_at = models.DateTimeField()

    class Meta:
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['status', 'expires_at', 'latitude', 'longitude'], name='report_live_geo_idx'),
        ]

    def __str__(self):
        return f'{self.kind} @ {self.latitude:.4f},{self.longitude:.4f}'

    @classmethod
    def ttl_for(cls, kind):
        from datetime import timedelta
        return timedelta(hours=cls.TTL_HOURS.get(kind, 6))

    def recount_votes(self):
        """Recompute counters from votes, extend life on confirms, end early on clears."""
        from django.utils import timezone
        agg = self.votes.aggregate(
            c=models.Count('id', filter=models.Q(value=ReportVote.Value.CONFIRM)),
            x=models.Count('id', filter=models.Q(value=ReportVote.Value.CLEAR)),
        )
        self.confirm_count, self.clear_count = agg['c'], agg['x']
        base = self.ttl_for(self.kind)
        # The author counts as the first confirmation, so extra confirms = confirm_count.
        extended = self.created_at + base + (base / 2) * self.confirm_count
        self.expires_at = min(extended, self.created_at + base * self.MAX_LIFE_FACTOR)
        if self.status == self.Status.ACTIVE and (self.clear_count - self.confirm_count) >= self.CLEAR_THRESHOLD:
            self.status = self.Status.RESOLVED
        self.save(update_fields=['confirm_count', 'clear_count', 'expires_at', 'status'])


class ReportVote(models.Model):
    class Value(models.TextChoices):
        CONFIRM = 'confirm', 'Still there'
        CLEAR = 'clear', 'Cleared'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    report = models.ForeignKey(RoadReport, on_delete=models.CASCADE, related_name='votes')
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='report_votes')
    value = models.CharField(max_length=8, choices=Value.choices)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['report', 'user'], name='one_vote_per_user_report'),
        ]


class Flag(models.Model):
    """A user's report that some community content is wrong or abusive. One flag per user per item."""

    class TargetType(models.TextChoices):
        PLACE = 'place', 'Place'
        REVIEW = 'review', 'Review'
        ROAD_REPORT = 'road_report', 'Road report'

    class Reason(models.TextChoices):
        SPAM = 'spam', 'Spam or fake'
        WRONG = 'wrong_info', 'Wrong information'
        CLOSED = 'closed', 'Closed or no longer exists'
        OFFENSIVE = 'offensive', 'Offensive'
        DUPLICATE = 'duplicate', 'Duplicate'
        OTHER = 'other', 'Other'

    class Status(models.TextChoices):
        OPEN = 'open', 'Open'
        ACTIONED = 'actioned', 'Content hidden'
        DISMISSED = 'dismissed', 'Dismissed'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    target_type = models.CharField(max_length=12, choices=TargetType.choices)
    target_id = models.UUIDField()
    reason = models.CharField(max_length=12, choices=Reason.choices)
    note = models.CharField(max_length=280, blank=True)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.OPEN)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='community_flags',
    )
    resolved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name='+',
    )
    resolved_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        constraints = [
            models.UniqueConstraint(fields=['created_by', 'target_type', 'target_id'], name='one_flag_per_user_target'),
        ]
        indexes = [models.Index(fields=['status', 'target_type', 'target_id'], name='flag_queue_idx')]


class AuditLog(models.Model):
    """Append-only record of moderator actions. Never edited or deleted through the API or admin."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name='+',
    )
    actor_name = models.CharField(max_length=150, blank=True, help_text='Kept even if the account is deleted; "system" for automatic actions')
    action = models.CharField(max_length=40)
    target_type = models.CharField(max_length=12)
    target_id = models.UUIDField()
    target_label = models.CharField(max_length=200, blank=True)
    detail = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [models.Index(fields=['target_type', 'target_id'], name='audit_target_idx')]


class FuelPrice(models.Model):
    """One crowd-sourced price report for a fuel station. The public price is a median of
    recent reports (see prices.py), so a single wrong or malicious value cannot move it."""

    class FuelType(models.TextChoices):
        PETROL = 'petrol', 'Petrol'
        DIESEL = 'diesel', 'Diesel'
        KEROSENE = 'kerosene', 'Kerosene'

    MIN_UGX = 500
    MAX_UGX = 20_000

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    place = models.ForeignKey(Place, on_delete=models.CASCADE, related_name='fuel_prices')
    fuel_type = models.CharField(max_length=10, choices=FuelType.choices)
    price_ugx = models.PositiveIntegerField(help_text='UGX per litre')
    reported_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, on_delete=models.SET_NULL, related_name='fuel_price_reports',
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [models.Index(fields=['place', 'fuel_type', '-created_at'], name='fuelprice_lookup_idx')]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(price_ugx__gte=500) & models.Q(price_ugx__lte=20000),
                name='fuelprice_ugx_range',
            ),
        ]


class PlaceEdit(models.Model):
    """A user's proposed change to an approved place. Nothing changes until a moderator accepts."""

    class Status(models.TextChoices):
        PENDING = 'pending', 'Pending'
        ACCEPTED = 'accepted', 'Accepted'
        REJECTED = 'rejected', 'Rejected'

    EDITABLE = (
        'name', 'description', 'address_text', 'phone', 'whatsapp', 'email', 'hours',
        'specializations', 'latitude', 'longitude',
    )

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    place = models.ForeignKey(Place, on_delete=models.CASCADE, related_name='edits')
    proposed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='place_edits',
    )
    changes = models.JSONField(help_text='Only the fields that differ from the current place')
    note = models.CharField(max_length=280, blank=True)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PENDING)
    reviewed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name='+',
    )
    reviewed_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        constraints = [
            models.UniqueConstraint(
                fields=['place', 'proposed_by'], condition=models.Q(status='pending'),
                name='one_pending_edit_per_user_place',
            ),
        ]
