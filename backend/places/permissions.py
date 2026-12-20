"""Community data is global (shared by every workspace), so these checks deliberately do NOT use
WorkspacePermission / X-Workspace. Reads are public, writes need a login, curation needs is_staff."""
from rest_framework.permissions import SAFE_METHODS, BasePermission

STAFF_ACTIONS = {'update', 'partial_update', 'destroy', 'approve', 'hide'}


class CommunityPermission(BasePermission):
    def has_permission(self, request, view):
        user = request.user
        if request.method in SAFE_METHODS:
            return True
        if not (user and user.is_authenticated):
            return False
        if getattr(view, 'action', None) in STAFF_ACTIONS:
            return bool(user.is_staff or user.is_superuser)
        return True


class IsModerator(BasePermission):
    """Django staff or superuser. Used for the flag queue and the audit log: nothing public."""

    def has_permission(self, request, view):
        user = request.user
        return bool(user and user.is_authenticated and (user.is_staff or user.is_superuser))
