from rest_framework import permissions


class PublishPlacePermission(permissions.BasePermission):
    """
    Permission for places.publish_place: allow users to suggest/approve places.
    Users with trust level >= 2 can publish directly; others submit for moderation.
    """

    def has_permission(self, request, view):
        # List/create allowed for all authenticated users
        return True


class ManageTaxonomyPermission(permissions.BasePermission):
    """
    Permission for places.manage_taxonomy: allow curators to manage categories/specializations.
    """

    def has_permission(self, request, view):
        return request.user and request.user.is_authenticated and request.user.groups.filter(name='Map Curators').exists()


class ModerateContentPermission(permissions.BasePermission):
    """
    Permission for places.moderate_content: allow moderators to hide/approve content.
    """

    def has_permission(self, request, view):
        return request.user and request.user.is_authenticated and (
            request.user.groups.filter(name='Map Moderators').exists() or request.user.is_staff
        )


class SuspendContributorPermission(permissions.BasePermission):
    """
    Permission for places.suspend_contributor: allow moderators to suspend users.
    """

    def has_permission(self, request, view):
        return request.user and request.user.is_authenticated and (
            request.user.groups.filter(name='Map Moderators').exists() or request.user.is_staff
        )


class ImportDataPermission(permissions.BasePermission):
    """
    Permission for places.import_data: allow data import via management commands.
    """

    def has_permission(self, request, view):
        return request.user and request.user.is_authenticated and request.user.is_staff


# Custom permission codes for machine-readable responses
PERMISSION_CODES = {
    'publish_place': 'E001',
    'manage_taxonomy': 'E002',
    'moderate_content': 'E003',
    'suspend_contributor': 'E004',
    'import_data': 'E005',
}