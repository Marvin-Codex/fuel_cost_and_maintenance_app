from django.apps import AppConfig


class ReportsConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'reports'
    verbose_name = 'Hazard and Road Reports'
    # No signal wiring needed: report voting/expiry is handled in views and
    # services; flag auto-hide for reports is handled by places.signals.