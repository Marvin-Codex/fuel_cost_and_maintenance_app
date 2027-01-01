import uuid

from django.conf import settings
from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    """Application user; tenancy is represented by memberships, not user roles."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    # Sign-in tokens issued before this moment are void (set when the password changes).
    tokens_valid_after = models.DateTimeField(null=True, blank=True)

    # Suspension: blocked from signing in and from the API until `suspended_until`, or with no end
    # when `suspended_indefinitely`. It lifts itself when the date passes (nothing to schedule).
    # Set when an admin/staff member issues a temporary password: the person must choose their own
    # before anything else works.
    must_change_password = models.BooleanField(default=False)

    # The legal documents this person agreed to when registering (version + when).
    terms_version = models.CharField(max_length=20, blank=True)
    terms_accepted_at = models.DateTimeField(null=True, blank=True)

    suspended_until = models.DateTimeField(null=True, blank=True)
    suspended_indefinitely = models.BooleanField(default=False)
    suspension_reason = models.CharField(max_length=280, blank=True)
    suspended_at = models.DateTimeField(null=True, blank=True)
    suspended_by = models.ForeignKey('self', null=True, blank=True, on_delete=models.SET_NULL, related_name='+')

    @property
    def is_suspended(self):
        from django.utils import timezone
        if self.suspended_indefinitely:
            return True
        return bool(self.suspended_until and self.suspended_until > timezone.now())

    def suspension_message(self):
        if not self.is_suspended:
            return ''
        when = 'until further notice' if self.suspended_indefinitely else \
            f"until {self.suspended_until:%d %b %Y, %H:%M} UTC"
        why = f' Reason: {self.suspension_reason}.' if self.suspension_reason else ''
        return f'Your account is suspended {when}.{why} Contact support if you think this is a mistake.'


class Organization(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=150)
    slug = models.SlugField(max_length=160, unique=True)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name='created_organizations',
    )
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['name']

    def __str__(self):
        return self.name


class Plan(models.Model):
    """A package of features that can be assigned to an organization."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=100)
    slug = models.SlugField(max_length=120, unique=True)
    description = models.TextField(blank=True)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['name']

    def __str__(self):
        return self.name


class PlanFeature(models.Model):
    """A domain feature granted by a plan, such as ``vehicle.view``."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    plan = models.ForeignKey(Plan, on_delete=models.CASCADE, related_name='features')
    code = models.CharField(max_length=100)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['plan', 'code'], name='unique_plan_feature')
        ]
        indexes = [models.Index(fields=['plan', 'code'], name='plan_feature_lookup_idx')]

    def __str__(self):
        return f'{self.plan.slug}: {self.code}'


class Subscription(models.Model):
    """The time window in which an organization can use a plan."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    organization = models.ForeignKey(
        'Organization', on_delete=models.CASCADE, related_name='subscriptions'
    )
    plan = models.ForeignKey(Plan, on_delete=models.PROTECT, related_name='subscriptions')
    starts_at = models.DateTimeField()
    ends_at = models.DateTimeField()
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-starts_at']
        indexes = [
            models.Index(
                fields=['organization', 'is_active', 'starts_at', 'ends_at'],
                name='subscription_org_window_idx',
            )
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(ends_at__gt=models.F('starts_at')),
                name='subscription_end_after_start',
            )
        ]

    def __str__(self):
        return f'{self.organization} — {self.plan}'


class Membership(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)

    OWNER = 'owner'
    ADMIN = 'admin'
    FLEET_MANAGER = 'fleet_manager'
    MAINTENANCE_MANAGER = 'maintenance_manager'
    DRIVER = 'driver'
    VIEWER = 'viewer'
    ROLE_CHOICES = [
        (OWNER, 'Owner'),
        (ADMIN, 'Admin'),
        (FLEET_MANAGER, 'Fleet manager'),
        (MAINTENANCE_MANAGER, 'Maintenance manager'),
        (DRIVER, 'Driver'),
        (VIEWER, 'Viewer'),
    ]

    organization = models.ForeignKey(
        Organization, on_delete=models.CASCADE, related_name='memberships'
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='memberships',
        related_query_name='membership',
    )
    role = models.CharField(max_length=30, choices=ROLE_CHOICES, default=VIEWER)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        indexes = [
            models.Index(fields=['user', 'is_active'], name='membership_user_active_idx'),
            models.Index(fields=['organization', 'is_active'], name='membership_org_active_idx'),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=['organization', 'user'], name='unique_organization_member'
            )
        ]

    def __str__(self):
        return f'{self.user} — {self.organization} ({self.role})'


class UserSession(models.Model):
    """One signed-in device/browser. Its id rides inside the JWTs as the `sid` claim, so revoking
    the row ends both the access and refresh tokens."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='sessions')
    device_label = models.CharField(max_length=120, blank=True)
    user_agent = models.CharField(max_length=300, blank=True)
    ip_address = models.GenericIPAddressField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    last_seen_at = models.DateTimeField(auto_now_add=True)
    revoked_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-last_seen_at']
        indexes = [models.Index(fields=['user', 'revoked_at'])]
