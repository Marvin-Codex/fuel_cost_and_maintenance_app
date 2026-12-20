from django.contrib import admin

from .models import AuditLog, Category, Flag, FuelPrice, Place, PlaceEdit, Review, RoadReport, Specialization


@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ('name', 'slug', 'sort_order', 'is_active')
    list_editable = ('sort_order', 'is_active')
    prepopulated_fields = {'slug': ('name',)}


@admin.action(description='Approve selected places')
def approve(modeladmin, request, queryset):
    queryset.update(status=Place.Status.APPROVED)


@admin.action(description='Hide selected places')
def hide(modeladmin, request, queryset):
    queryset.update(status=Place.Status.HIDDEN)


@admin.register(Place)
class PlaceAdmin(admin.ModelAdmin):
    list_display = ('name', 'category', 'status', 'verified', 'rating_avg', 'rating_count', 'created_by')
    list_filter = ('status', 'verified', 'category')
    search_fields = ('name', 'address_text', 'phone')
    readonly_fields = ('rating_avg', 'rating_count', 'created_at', 'updated_at')
    actions = [approve, hide]


@admin.register(Review)
class ReviewAdmin(admin.ModelAdmin):
    list_display = ('place', 'user', 'rating', 'status', 'created_at')
    list_filter = ('status', 'rating')
    search_fields = ('place__name', 'user__username', 'text')


@admin.register(RoadReport)
class RoadReportAdmin(admin.ModelAdmin):
    list_display = ('kind', 'status', 'confirm_count', 'clear_count', 'created_by', 'created_at', 'expires_at')
    list_filter = ('kind', 'status')
    readonly_fields = ('confirm_count', 'clear_count', 'created_at')


@admin.register(Flag)
class FlagAdmin(admin.ModelAdmin):
    list_display = ('target_type', 'reason', 'status', 'created_by', 'created_at')
    list_filter = ('status', 'target_type', 'reason')


@admin.register(AuditLog)
class AuditLogAdmin(admin.ModelAdmin):
    """Read-only on purpose: an audit trail that can be edited is not an audit trail."""

    list_display = ('created_at', 'actor_name', 'action', 'target_type', 'target_label')
    list_filter = ('action', 'target_type')
    search_fields = ('actor_name', 'target_label')

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(Specialization)
class SpecializationAdmin(admin.ModelAdmin):
    list_display = ('name', 'slug', 'sort_order', 'is_active')
    list_editable = ('sort_order', 'is_active')


@admin.register(FuelPrice)
class FuelPriceAdmin(admin.ModelAdmin):
    list_display = ('place', 'fuel_type', 'price_ugx', 'reported_by', 'created_at')
    list_filter = ('fuel_type',)


@admin.register(PlaceEdit)
class PlaceEditAdmin(admin.ModelAdmin):
    list_display = ('place', 'proposed_by', 'status', 'created_at')
    list_filter = ('status',)
