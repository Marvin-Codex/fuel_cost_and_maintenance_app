import uuid

from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models
from django.db.models import Q


class Permission(models.Model):
    """Catalog row, synced from permissions_catalog.py. Read-only in the admin."""

    code = models.CharField(max_length=64, unique=True)
    group = models.CharField(max_length=40)
    label = models.CharField(max_length=120)

    class Meta:
        ordering = ["group", "code"]

    def __str__(self):
        return self.code


class Plan(models.Model):
    """A package. `key` is the stable id used by code and seeds; `name` is what people see
    and is freely editable. Custom packages are just more rows (is_public=False)."""

    class Kind(models.TextChoices):
        PERSONAL = "personal", "Personal"
        GROUP = "group", "Group"
        ORGANIZATION = "organization", "Organization"

    key = models.SlugField(unique=True)
    name = models.CharField(max_length=80)
    kind = models.CharField(max_length=20, choices=Kind.choices, default=Kind.PERSONAL)
    description = models.TextField(blank=True)
    is_public = models.BooleanField(default=True, help_text="Off = custom package for specific customers")
    is_default = models.BooleanField(default=False, help_text="Given to every new signup. Only one.")
    is_system = models.BooleanField(default=False, help_text="Seeded default. Editable, not deletable.")
    is_active = models.BooleanField(default=True)
    # {"vehicles": 1, "members": 1}. null = unlimited. A key that is missing = 0 (deny by default).
    limits = models.JSONField(default=dict, blank=True)
    # The feature CEILING of the package: nobody on this plan can ever exceed it.
    entitlements = models.ManyToManyField(Permission, blank=True, related_name="plans")
    # Reserved for billing later, e.g. {"base": 0, "per_vehicle": 5000, "included_vehicles": 1}
    price_config = models.JSONField(default=dict, blank=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=["is_default"], condition=Q(is_default=True), name="one_default_plan")
        ]

    def save(self, *args, **kwargs):
        if self.is_default:
            Plan.objects.exclude(pk=self.pk).filter(is_default=True).update(is_default=False)
        super().save(*args, **kwargs)

    def __str__(self):
        return self.name


class Workspace(models.Model):
    """The tenant. Personal accounts, groups and organizations are all Workspaces.
    `kind` is only a label for the UI; behaviour comes from the plan, limits and roles."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=120)
    kind = models.CharField(max_length=20, choices=Plan.Kind.choices, default=Plan.Kind.PERSONAL)
    plan = models.ForeignKey(Plan, on_delete=models.PROTECT, related_name="workspaces")
    # Per-customer exceptions on top of the plan (this is how a "custom package" is tuned):
    limit_overrides = models.JSONField(default=dict, blank=True)
    entitlement_grants = models.ManyToManyField(Permission, blank=True, related_name="+")
    entitlement_revokes = models.ManyToManyField(Permission, blank=True, related_name="+")
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    # Billing: a paid plan runs until this moment, then the workspace falls back to the default
    # (free) plan. NULL = no expiry (free plan, or a plan an admin granted without a period).
    plan_expires_at = models.DateTimeField(null=True, blank=True)
    # A downgrade the owner asked for; applied when the paid period ends.
    scheduled_plan = models.ForeignKey(Plan, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")

    def __str__(self):
        return f"{self.name} ({self.plan.name})"


class Role(models.Model):
    """workspace=None  -> platform template, shared by every workspace (edit once, applies everywhere).
    workspace=<ws>    -> custom role that exists only in that workspace."""

    class Scope(models.TextChoices):
        ALL = "all", "All vehicles"
        ASSIGNED = "assigned", "Only assigned vehicles"

    workspace = models.ForeignKey(Workspace, null=True, blank=True, on_delete=models.CASCADE, related_name="custom_roles")
    key = models.SlugField()
    name = models.CharField(max_length=80)
    permissions = models.ManyToManyField(Permission, blank=True, related_name="roles")
    default_vehicle_scope = models.CharField(max_length=10, choices=Scope.choices, default=Scope.ALL)
    is_system = models.BooleanField(default=False)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=["workspace", "key"], name="uniq_role_key_per_workspace"),
            models.UniqueConstraint(fields=["key"], condition=Q(workspace__isnull=True), name="uniq_template_role_key"),
        ]

    def __str__(self):
        return self.name if self.workspace_id is None else f"{self.name} [{self.workspace.name}]"


class VehiclePreset(models.Model):
    """Platform-managed vehicle definition available to dashboard users."""

    FUEL_TYPES = [
        ('petrol', 'Petrol'),
        ('diesel', 'Diesel'),
        ('electric', 'Electric'),
        ('hybrid', 'Hybrid'),
        ('lpg', 'LPG'),
        ('cng', 'CNG'),
        ('other', 'Other'),
    ]
    TRANSMISSION_TYPES = [
        ('manual', 'Manual'),
        ('automatic', 'Automatic'),
        ('cvt', 'CVT'),
        ('dct', 'Dual-Clutch (DCT)'),
        ('amt', 'AMT'),
        ('other', 'Other'),
    ]
    DRIVE_TYPES = [
        ('fwd', 'Front-Wheel Drive (FWD)'),
        ('rwd', 'Rear-Wheel Drive (RWD)'),
        ('awd', 'All-Wheel Drive (AWD)'),
        ('4wd', 'Four-Wheel Drive (4WD)'),
        ('other', 'Other'),
    ]
    BODY_TYPES = [
        ('sedan', 'Sedan'),
        ('hatchback', 'Hatchback'),
        ('suv', 'SUV'),
        ('crossover', 'Crossover'),
        ('wagon', 'Wagon/Station Wagon'),
        ('pickup', 'Pickup/Truck'),
        ('van', 'Van/Minivan'),
        ('coupe', 'Coupe'),
        ('convertible', 'Convertible'),
        ('bus', 'Bus'),
        ('naked', 'Naked/Street'),
        ('sport', 'Sport'),
        ('cruiser', 'Cruiser'),
        ('touring', 'Touring'),
        ('adventure', 'Adventure/ADV'),
        ('dual_sport', 'Dual Sport/Enduro'),
        ('scooter', 'Scooter/Moped'),
        ('commuter', 'Commuter'),
        ('offroad', 'Off-Road'),
        ('other', 'Other'),
    ]
    VEHICLE_CATEGORIES = [
        ('car', 'Car'),
        ('bike', 'Motorcycle/Bike'),
        ('scooter', 'Scooter/Moped'),
        ('atv', 'ATV/Quad'),
        ('truck', 'Truck/Lorry'),
        ('bus', 'Bus'),
        ('tricycle', 'Tricycle/Tuk-Tuk'),
        ('other', 'Other'),
    ]
    STROKE_TYPES = [
        ('2_stroke', '2-Stroke'),
        ('4_stroke', '4-Stroke'),
        ('electric', 'Electric'),
        ('other', 'Other'),
    ]
    COOLING_TYPES = [
        ('air', 'Air Cooled'),
        ('oil', 'Oil Cooled'),
        ('liquid', 'Liquid Cooled'),
        ('air_oil', 'Air/Oil Cooled'),
        ('other', 'Other'),
    ]
    DRIVE_SYSTEM_TYPES = [
        ('chain', 'Chain Drive'),
        ('belt', 'Belt Drive'),
        ('shaft', 'Shaft Drive'),
        ('other', 'Other'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    category = models.CharField(max_length=15, choices=VEHICLE_CATEGORIES, default='car')
    name = models.CharField(max_length=100)
    make = models.CharField(max_length=50)
    model = models.CharField(max_length=50)
    year = models.PositiveSmallIntegerField(null=True, blank=True)
    fuel_type = models.CharField(max_length=10, choices=FUEL_TYPES, default='petrol')
    engine = models.CharField(max_length=80, blank=True)
    engine_capacity_cc = models.PositiveIntegerField(null=True, blank=True)
    displacement_cc = models.PositiveIntegerField(null=True, blank=True)
    cylinders = models.PositiveSmallIntegerField(null=True, blank=True)
    stroke = models.CharField(max_length=10, choices=STROKE_TYPES, blank=True)
    engine_type = models.CharField(max_length=60, blank=True)
    cooling_system = models.CharField(max_length=15, choices=COOLING_TYPES, blank=True)
    transmission = models.CharField(max_length=30, choices=TRANSMISSION_TYPES, blank=True)
    drive_type = models.CharField(max_length=10, choices=DRIVE_TYPES, blank=True)
    drive_system = models.CharField(max_length=15, choices=DRIVE_SYSTEM_TYPES, blank=True)
    body_type = models.CharField(max_length=20, choices=BODY_TYPES, blank=True)
    doors = models.PositiveSmallIntegerField(null=True, blank=True)
    seats = models.PositiveSmallIntegerField(null=True, blank=True)
    color = models.CharField(max_length=30, blank=True)
    power_hp = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    power_kw = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    power_rpm = models.PositiveIntegerField(null=True, blank=True)
    torque_nm = models.DecimalField(max_digits=8, decimal_places=2, null=True, blank=True)
    torque_rpm = models.PositiveIntegerField(null=True, blank=True)
    top_speed_kmh = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    wheelbase_mm = models.PositiveIntegerField(null=True, blank=True)
    seat_height_mm = models.PositiveIntegerField(null=True, blank=True)
    ground_clearance_mm = models.PositiveIntegerField(null=True, blank=True)
    curb_weight_kg = models.DecimalField(max_digits=8, decimal_places=2, null=True, blank=True)
    dry_weight_kg = models.DecimalField(max_digits=8, decimal_places=2, null=True, blank=True)
    wet_weight_kg = models.DecimalField(max_digits=8, decimal_places=2, null=True, blank=True)
    gross_weight_kg = models.DecimalField(max_digits=8, decimal_places=2, null=True, blank=True)
    tank_capacity_l = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    tank_capacity_liters = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    fuel_capacity_liters = models.DecimalField(max_digits=7, decimal_places=2, null=True, blank=True)
    combined_fuel_consumption_l_100km = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True)
    city_fuel_consumption_l_100km = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True)
    highway_fuel_consumption_l_100km = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True)
    battery_capacity_kwh = models.DecimalField(max_digits=8, decimal_places=2, null=True, blank=True)
    electric_range_km = models.PositiveIntegerField(null=True, blank=True)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['category', 'make', 'model', '-year']

    def __str__(self):
        return self.name


class Membership(models.Model):
    """A user's seat in a workspace. One user can have many (personal + group + org)."""

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="workspace_memberships")
    workspace = models.ForeignKey(Workspace, on_delete=models.CASCADE, related_name="memberships")
    role = models.ForeignKey(Role, on_delete=models.PROTECT, related_name="memberships")
    # blank = inherit from the role
    vehicle_scope = models.CharField(max_length=10, choices=Role.Scope.choices, blank=True, default="")
    # Per-user tweaks. Grants are still capped by the plan ceiling; denies always win.
    grants = models.ManyToManyField(Permission, blank=True, related_name="+")
    denies = models.ManyToManyField(Permission, blank=True, related_name="+")
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=["user", "workspace"], name="one_membership_per_user_workspace")]

    @property
    def effective_vehicle_scope(self):
        return self.vehicle_scope or self.role.default_vehicle_scope

    def clean(self):
        if self.role.workspace_id not in (None, self.workspace_id):
            raise ValidationError("That role belongs to a different workspace.")

    def __str__(self):
        return f"{self.user} @ {self.workspace.name} as {self.role.name}"


class PlanChange(models.Model):
    """History of a workspace's package: what the Billing screen shows as plans/upgrades/downgrades."""

    class Kind(models.TextChoices):
        UPGRADE = "upgrade", "Upgrade"
        RENEWAL = "renewal", "Renewal"
        CHANGE = "change", "Plan change"
        DOWNGRADE_SCHEDULED = "downgrade_scheduled", "Downgrade scheduled"
        DOWNGRADE_CANCELLED = "downgrade_cancelled", "Downgrade cancelled"
        DOWNGRADE = "downgrade", "Downgrade"
        EXPIRED = "expired", "Expired"
        MANUAL = "manual", "Set by an administrator"

    workspace = models.ForeignKey(Workspace, on_delete=models.CASCADE, related_name="plan_changes")
    kind = models.CharField(max_length=24, choices=Kind.choices)
    from_plan = models.ForeignKey(Plan, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    to_plan = models.ForeignKey(Plan, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    expires_at = models.DateTimeField(null=True, blank=True)
    note = models.CharField(max_length=300, blank=True)
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at", "-id"]
