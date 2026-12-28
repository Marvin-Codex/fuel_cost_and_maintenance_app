from django.contrib import admin
from django.contrib.auth.admin import UserAdmin

from .models import CompromisedDevice, User

admin.site.register(User, UserAdmin)


@admin.register(CompromisedDevice)
class CompromisedDeviceAdmin(admin.ModelAdmin):
    list_display = ('install_id', 'platform', 'reason', 'user', 'reports', 'first_seen_at', 'last_seen_at')
    search_fields = ('install_id', 'user__username', 'user__email')
    readonly_fields = ('first_seen_at', 'last_seen_at')
