from django.apps import AppConfig


class AccessConfig(AppConfig):
    name = "access"
    default_auto_field = "django.db.models.BigAutoField"

    def ready(self):
        from django.db.models.signals import post_migrate, post_save

        from . import signals
        from .services import register_usage

        post_migrate.connect(signals.seed_after_migrate, sender=self)
        # Connect lazily: AUTH_USER_MODEL (accounts.User) may not be loaded
        # yet when this app is ready (app order), so resolve the sender at
        # signal time instead of connect time. weak=False keeps the receiver
        # alive across test DB flushes.
        post_save.connect(
            signals.bootstrap_user_lazy, sender=None, weak=False,
            dispatch_uid='access.bootstrap_user',
        )

        # Active vehicle head-count (deactivated/deleted vehicles free their slot) for the "vehicles" limit key.
        def _vehicle_count(workspace):
            from vehicles.models import Vehicle

            return Vehicle.objects.filter(workspace=workspace, is_active=True).count()

        register_usage("vehicles", _vehicle_count)

        def _drivers(workspace):
            from .models import Membership

            rows = Membership.objects.filter(workspace=workspace, is_active=True).select_related("role")
            return sum(1 for m in rows if m.effective_vehicle_scope == "assigned")

        def _devices(workspace):
            from telemetry.models import TelemetryDevice

            from trackers.models import Tracker

            return (
                TelemetryDevice.objects.filter(workspace=workspace, revoked_at__isnull=True).count()
                + Tracker.objects.filter(workspace=workspace, revoked_at__isnull=True).count()
            )

        def _share_links(workspace):
            from django.utils import timezone
            from trips.models import TripShare

            return TripShare.objects.filter(
                trip__vehicle__workspace=workspace, revoked_at__isnull=True, expires_at__gt=timezone.now(),
            ).count()

        register_usage("drivers", _drivers)
        register_usage("devices", _devices)
        register_usage("share_links", _share_links)
