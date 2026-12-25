import uuid
from decimal import Decimal, ROUND_HALF_UP

from django.conf import settings
from django.core.validators import MinValueValidator
from django.db import models
from django.utils import timezone

from accounts.models import Organization
from vehicles.models import Vehicle


class FuelRecord(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    owner = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='fuel_records'
    )
    organization = models.ForeignKey(
        Organization, on_delete=models.CASCADE, null=True, blank=True,
        related_name='fuel_records',
    )
    vehicle = models.ForeignKey(
        Vehicle, on_delete=models.CASCADE, related_name='fuel_records'
    )
    date = models.DateField()
    purchased_at = models.DateTimeField(null=True, blank=True)
    # Optional: a fill-up is useful without a dashboard reading.
    odometer_km = models.PositiveIntegerField(null=True, blank=True)
    quantity_liters = models.DecimalField(
        max_digits=10, decimal_places=3,
        validators=[MinValueValidator(Decimal('0.001'))],
    )
    unit_price = models.DecimalField(
        max_digits=12, decimal_places=2,
        validators=[MinValueValidator(Decimal('0.00'))],
    )
    total_cost = models.DecimalField(max_digits=14, decimal_places=2, editable=False)
    fuel_type = models.CharField(max_length=10, choices=Vehicle.FUEL_TYPES, default='petrol')
    station = models.CharField(max_length=150, blank=True)
    receipt_reference = models.CharField(max_length=120, blank=True)
    notes = models.TextField(blank=True)
    is_full_tank = models.BooleanField(default=False)
    # The trip this refill was bought for / during (optional). Lets the system tie litres to
    # distance covered; deleting the trip keeps the refill.
    trip = models.ForeignKey(
        'trips.Trip', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='fuel_records',
    )
    client_id = models.UUIDField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-date', '-created_at']
        indexes = [
            models.Index(fields=['vehicle', '-date'], name='fuel_vehicle_date_idx'),
            models.Index(fields=['owner', '-date'], name='fuel_owner_date_idx'),
            models.Index(fields=['organization', '-date'], name='fuel_org_date_idx'),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['owner', 'client_id'],
                condition=models.Q(client_id__isnull=False),
                name='fuel_owner_client_id_unique',
            ),
        ]

    def save(self, *args, **kwargs):
        if self.purchased_at is not None:
            if timezone.is_naive(self.purchased_at):
                self.purchased_at = timezone.make_aware(
                    self.purchased_at,
                    timezone.get_current_timezone(),
                )
            self.date = timezone.localtime(self.purchased_at).date()
        explicit_total = getattr(self, '_explicit_total', None)
        if explicit_total is not None:
            # The person typed the total (e.g. the pump receipt): keep it exactly.
            self.total_cost = Decimal(str(explicit_total)).quantize(
                Decimal('0.01'), rounding=ROUND_HALF_UP
            )
        else:
            amount = Decimal(str(self.quantity_liters)) * Decimal(str(self.unit_price))
            self.total_cost = amount.quantize(
                Decimal('0.01'), rounding=ROUND_HALF_UP
            )
        super().save(*args, **kwargs)

    def __str__(self):
        return f'{self.vehicle} fuel on {self.date}'


class FuelPrice(models.Model):
    """A person's own price per litre for one fuel type, effective from a moment on.

    Rows are never rewritten: a new price is a new row, so history is kept and old
    fuel records (which store their own unit price) are never touched.
    """
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    owner = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='fuel_prices'
    )
    fuel_type = models.CharField(max_length=10, choices=Vehicle.FUEL_TYPES)
    price_per_litre = models.DecimalField(
        max_digits=12, decimal_places=2, validators=[MinValueValidator(Decimal('0.01'))]
    )
    effective_from = models.DateTimeField(default=timezone.now)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-effective_from', '-created_at']
        indexes = [models.Index(fields=['owner', 'fuel_type', '-effective_from'],
                                name='myfuelprice_lookup_idx')]

    @classmethod
    def price_at(cls, owner, fuel_type, moment=None):
        moment = moment or timezone.now()
        row = cls.objects.filter(
            owner=owner, fuel_type=fuel_type, effective_from__lte=moment
        ).first()
        return row.price_per_litre if row else None
