from django.contrib import admin

from .models import Tracker, TrackerPosition


@admin.register(Tracker)
class TrackerAdmin(admin.ModelAdmin):
    list_display = ('name', 'identifier', 'protocol', 'workspace', 'vehicle', 'last_seen_at', 'revoked_at')
    search_fields = ('name', 'identifier')
    readonly_fields = ('token_digest',)


@admin.register(TrackerPosition)
class TrackerPositionAdmin(admin.ModelAdmin):
    list_display = ('tracker', 'observed_at', 'latitude', 'longitude', 'speed_kmh')
    date_hierarchy = 'observed_at'
    readonly_fields = [f.name for f in TrackerPosition._meta.fields]

    def has_add_permission(self, request):
        return False
