from django.contrib import admin
from places.models import Category, Specialization, Place, Review, FuelPriceReport, PlaceEditProposal, Flag, UserTrust, ModerationAction

class SpecializationInline(admin.TabularInline):
    model = Specialization
    extra = 1

@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ('id', 'name', 'icon')
    inlines = [SpecializationInline]

@admin.register(Place)
class PlaceAdmin(admin.ModelAdmin):
    list_display = ('name', 'category', 'status', 'verified', 'rating_avg', 'rating_count', 'created_by')
    list_filter = ('status', 'category', 'verified', 'source')
    search_fields = ('name', 'address_text', 'id')
    actions = ['approve_places', 'hide_places']

    def approve_places(self, request, queryset):
        queryset.update(status=Place.STATUS_APPROVED)
    approve_places.short_description = 'Approve selected places'

    def hide_places(self, request, queryset):
        queryset.update(status=Place.STATUS_HIDDEN)
    hide_places.short_description = 'Hide selected places'

@admin.register(Review)
class ReviewAdmin(admin.ModelAdmin):
    list_display = ('place', 'user', 'rating', 'status', 'visited_verified', 'server_updated_at')
    list_filter = ('status', 'visited_verified')

@admin.register(FuelPriceReport)
class FuelPriceReportAdmin(admin.ModelAdmin):
    list_display = ('place', 'fuel_type', 'price', 'currency', 'reported_by', 'reported_at')
    list_filter = ('fuel_type',)

@admin.register(PlaceEditProposal)
class PlaceEditProposalAdmin(admin.ModelAdmin):
    list_display = ('place', 'proposed_by', 'status', 'server_updated_at')
    list_filter = ('status',)

@admin.register(Flag)
class FlagAdmin(admin.ModelAdmin):
    list_display = ('target_type', 'target_id', 'reason', 'status', 'flagged_by', 'server_updated_at')
    list_filter = ('status', 'target_type')

@admin.register(UserTrust)
class UserTrustAdmin(admin.ModelAdmin):
    list_display = ('user', 'level', 'approved_count', 'rejected_count', 'upheld_flags_count')
    list_filter = ('level',)

@admin.register(ModerationAction)
class ModerationActionAdmin(admin.ModelAdmin):
    list_display = ('moderator', 'target_type', 'target_id', 'action', 'created_at')
    list_filter = ('action', 'target_type')
