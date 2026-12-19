from django.contrib import admin

from .models import Category, Place, Review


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
