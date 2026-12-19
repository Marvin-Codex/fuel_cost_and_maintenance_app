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

    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PENDING)
    verified = models.BooleanField(default=False, help_text='Confirmed by staff')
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
