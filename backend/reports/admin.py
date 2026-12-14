from django.contrib import admin
from reports.models import Report, ReportVote, ReportTypeConfig


@admin.register(ReportTypeConfig)
class ReportTypeConfigAdmin(admin.ModelAdmin):
    list_display = ('type_key', 'name', 'default_ttl_hours', 'icon')


@admin.register(Report)
class ReportAdmin(admin.ModelAdmin):
    list_display = ('report_type', 'lat', 'lng', 'status', 'confirmations', 'dismissals', 'expires_at', 'created_by')
    list_filter = ('status', 'report_type')
    actions = ['hide_reports', 'expire_reports_now']

    def hide_reports(self, request, queryset):
        queryset.update(status='hidden')
    hide_reports.short_description = 'Hide selected reports'

    def expire_reports_now(self, request, queryset):
        queryset.update(status='expired')
    expire_reports_now.short_description = 'Expire selected reports'


@admin.register(ReportVote)
class ReportVoteAdmin(admin.ModelAdmin):
    list_display = ('report', 'user', 'value', 'created_at')
    list_filter = ('value',)
