import uuid
from decimal import Decimal, ROUND_HALF_UP

from django.conf import settings
from django.core.validators import MinValueValidator, MaxValueValidator
from django.db import models
from django.utils import timezone

from accounts.models import Organization
from vehicles.models import Vehicle


class Trip(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    owner = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='trips'
    )
    organization = models.ForeignKey(
        Organization, on_delete=models.CASCADE, null=True, blank=True,
        related_name='trips',
    )
    # Empty = a trip in a vehicle that is not stored (an "unknown vehicle"): it never touches a real vehicle's data.
    vehicle = models.ForeignKey(Vehicle, on_delete=models.CASCADE, related_name='trips', null=True, blank=True)
    start_location = models.CharField(max_length=200)
    destination = models.CharField(max_length=200, blank=True)
    started_at = models.DateTimeField(default=timezone.now)
    ended_at = models.DateTimeField(null=True, blank=True)
    distance_km = models.DecimalField(
        max_digits=10, decimal_places=2, null=True, blank=True,
        validators=[MinValueValidator(Decimal('0.01'))],
    )
    start_odometer_km = models.PositiveIntegerField(null=True, blank=True)
    end_odometer_km = models.PositiveIntegerField(null=True, blank=True)
    fuel_consumed_liters = models.DecimalField(
        max_digits=10, decimal_places=3, null=True, blank=True,
        validators=[MinValueValidator(Decimal('0.001'))],
    )
    fuel_price_per_liter = models.DecimalField(
        max_digits=12, decimal_places=2, null=True, blank=True,
        validators=[MinValueValidator(Decimal('0.00'))],
    )
    max_speed_kmh = models.DecimalField(
        max_digits=6,
        decimal_places=2,
        null=True,
        blank=True,
        validators=[MinValueValidator(Decimal('0.01'))],
    )
    overspeed_events = models.PositiveIntegerField(null=True, blank=True)
    hard_braking_events = models.PositiveIntegerField(null=True, blank=True)
    excessive_idling_seconds = models.PositiveIntegerField(null=True, blank=True)
    fuel_cost = models.DecimalField(max_digits=14, decimal_places=2, editable=False)
    notes = models.TextField(blank=True)
    client_id = models.UUIDField(null=True, blank=True)
    # System estimates, recomputed whenever the trip or its refills change and kept as a
    # record of what the system believed (training data for the models). Never overwrite
    # the measured fields above.
    est_fuel_used_liters = models.DecimalField(max_digits=10, decimal_places=3, null=True, blank=True, editable=False)
    est_fuel_cost = models.DecimalField(max_digits=14, decimal_places=2, null=True, blank=True, editable=False)
    est_price_per_liter = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True, editable=False)
    est_consumption_l100 = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True, editable=False)
    est_tank_start_liters = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True, editable=False)
    est_tank_end_liters = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True, editable=False)
    est_basis = models.CharField(max_length=20, blank=True, editable=False)  # refills|trips|vehicle|default
    est_updated_at = models.DateTimeField(null=True, blank=True, editable=False)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-started_at']
        indexes = [
            models.Index(fields=['vehicle', '-started_at'], name='trip_vehicle_started_idx'),
            models.Index(fields=['owner', '-started_at'], name='trip_owner_started_idx'),
            models.Index(fields=['organization', '-started_at'], name='trip_org_started_idx'),
        ]
        constraints = [
            models.CheckConstraint(
                condition=(
                    models.Q(ended_at__isnull=True)
                    | models.Q(ended_at__gt=models.F('started_at'))
                ),
                name='trip_end_after_start',
            ),
            models.CheckConstraint(
                condition=(
                    models.Q(ended_at__isnull=True, distance_km__isnull=True)
                    | models.Q(ended_at__isnull=False, distance_km__gt=0)
                ),
                name='trip_distance_matches_completion_state',
            ),
            models.CheckConstraint(
                condition=(
                    models.Q(start_odometer_km__isnull=True)
                    | models.Q(end_odometer_km__isnull=True)
                    | models.Q(end_odometer_km__gte=models.F('start_odometer_km'))
                ),
                name='trip_odometer_non_decreasing',
            ),
            models.UniqueConstraint(
                fields=['owner', 'client_id'],
                condition=models.Q(client_id__isnull=False),
                name='trip_owner_client_id_unique',
            ),
        ]

    @property
    def duration_seconds(self):
        if self.ended_at is None:
            return None
        return int((self.ended_at - self.started_at).total_seconds())

    @property
    def average_speed_kmh(self):
        duration_seconds = self.duration_seconds
        if not self.distance_km or not duration_seconds:
            return None
        return round(float(self.distance_km) * 3600 / duration_seconds, 1)

    @property
    def fuel_economy_l_per_100km(self):
        if not self.distance_km or self.fuel_consumed_liters is None:
            return None
        return round(float(self.fuel_consumed_liters) / float(self.distance_km) * 100, 2)

    def save(self, *args, **kwargs):
        if self.fuel_consumed_liters is not None and self.fuel_price_per_liter is not None:
            fuel_consumed = Decimal(str(self.fuel_consumed_liters))
            fuel_price = Decimal(str(self.fuel_price_per_liter))
            self.fuel_cost = (
                fuel_consumed * fuel_price
            ).quantize(Decimal('0.01'), rounding=ROUND_HALF_UP)
        else:
            self.fuel_cost = Decimal('0.00')
        super().save(*args, **kwargs)

    def __str__(self):
        return f'{self.start_location} to {self.destination} ({self.started_at:%Y-%m-%d})'



class GpsPoint(models.Model):
    """GPS coordinate point collected for a trip.
    
    Points are controlled by the client and should be batch-loaded 
    through POST /api/v1/trips/{trip_id}/gps-points/batch/ to avoid 
    overwhelming the database with individual point inserts.
    """
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    trip = models.ForeignKey(
        Trip,
        on_delete=models.CASCADE,
        related_name='gps_points',
    )
    vehicle = models.ForeignKey(
        Vehicle,
        on_delete=models.CASCADE,
        related_name='gps_points',
        null=True,
        blank=True,
    )
    # Coordinates
    latitude = models.DecimalField(
        max_digits=9, decimal_places=6,
        validators=[MinValueValidator(-90), MaxValueValidator(90)],
    )
    longitude = models.DecimalField(
        max_digits=9, decimal_places=6,
        validators=[MinValueValidator(-180), MaxValueValidator(180)],
    )
    altitude = models.DecimalField(
        max_digits=8, decimal_places=2,
        null=True, blank=True,
        help_text='Altitude in metres above sea level'
    )
    speed_kmh = models.DecimalField(
        max_digits=6, decimal_places=2,
        null=True, blank=True,
        help_text='Current speed in km/h'
    )
    heading = models.DecimalField(
        max_digits=5, decimal_places=1,
        null=True, blank=True,
        help_text='Direction in degrees (0 = north, 90 = east)'
    )
    # Odometer reading at capture time
    odometer = models.PositiveIntegerField(
        null=True, blank=True,
    )
    # Quality and timing
    speed_accuracy_kmh = models.DecimalField(
        max_digits=6, decimal_places=2,
        null=True, blank=True,
        help_text='Speed measurement accuracy'
    )
    horizontal_accuracy = models.DecimalField(
        max_digits=7, decimal_places=2,
        null=True, blank=True,
        help_text='Horizontal position error in metres'
    )
    timestamp = models.DateTimeField(
        default=timezone.now,
        db_index=True,
    )
    created_at = models.DateTimeField(auto_now_add=True)
    
    class Meta:
        ordering = ['timestamp']
        indexes = [
            models.Index(fields=['vehicle', '-timestamp'], name='gps_vehicle_time_idx'),
            models.Index(fields=['trip', '-timestamp'], name='gps_trip_time_idx'),
            models.Index(fields=['vehicle', 'timestamp'], name='gps_vehicle_idx'),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(latitude__gte=-90) & models.Q(latitude__lte=90),
                name='gps_latitude_valid',
            ),
            models.CheckConstraint(
                condition=models.Q(longitude__gte=-180) & models.Q(longitude__lte=180),
                name='gps_longitude_valid',
            ),
        ]
    
    def __str__(self):
        return f'GPS {self.latitude},{self.longitude} [{self.timestamp:%H:%M:%S}]'



class TripShare(models.Model):
    """A read-only, expiring public link to one trip's trail. Only a hash of the token is stored."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    trip = models.ForeignKey(Trip, on_delete=models.CASCADE, related_name='shares')
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, related_name='+')
    token_hash = models.CharField(max_length=64, unique=True)
    expires_at = models.DateTimeField()
    revoked_at = models.DateTimeField(null=True, blank=True)
    # Privacy: trim the start/end of the path (home, office) and hide the place names by default.
    trim_ends = models.BooleanField(default=True)
    show_places = models.BooleanField(default=False)
    view_count = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    @property
    def is_active(self):
        return self.revoked_at is None and self.expires_at > timezone.now()
