"""Staff console for clients: look people up and suspend or reinstate them.

Staff see and act on CLIENTS only (no staff, no platform admins). Platform admins manage everyone
from the super-admin console. The API enforces this; hiding buttons is only a convenience."""
from django.contrib.auth import get_user_model
from django.db.models import Q
from rest_framework import status
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from places.paging import page_of, paged_response
from places.permissions import IsModerator

from .passwords import reset_password
from .suspension import apply_suspension, lift_suspension

User = get_user_model()


def _row(u):
    return {
        'id': str(u.pk), 'username': u.get_username(), 'email': u.email,
        'name': f'{u.first_name} {u.last_name}'.strip(), 'is_active': u.is_active,
        'date_joined': u.date_joined, 'last_login': u.last_login,
        'is_suspended': u.is_suspended, 'suspended_until': u.suspended_until,
        'suspended_indefinitely': u.suspended_indefinitely, 'suspension_reason': u.suspension_reason,
        'suspended_at': u.suspended_at,
        'suspended_by': u.suspended_by.get_username() if u.suspended_by_id else None,
    }


def _clients():
    return User.objects.filter(is_staff=False, is_superuser=False).select_related('suspended_by')


class ClientListView(APIView):
    permission_classes = [IsModerator]

    def get(self, request):
        """?q= username/email/name  ?filter=all|suspended|active|inactive  ?sort=newest|oldest|username|last_login"""
        p = request.query_params
        qs = _clients()
        for word in (p.get('q') or '').split():
            qs = qs.filter(Q(username__icontains=word) | Q(email__icontains=word)
                           | Q(first_name__icontains=word) | Q(last_name__icontains=word))
        from django.utils import timezone
        flt = p.get('filter')
        if flt == 'suspended':
            qs = qs.filter(Q(suspended_indefinitely=True) | Q(suspended_until__gt=timezone.now()))
        elif flt == 'active':
            qs = qs.filter(is_active=True).exclude(Q(suspended_indefinitely=True) | Q(suspended_until__gt=timezone.now()))
        elif flt == 'inactive':
            qs = qs.filter(is_active=False)
        order = {'oldest': 'date_joined', 'username': 'username', 'last_login': '-last_login'}.get(p.get('sort'), '-date_joined')
        meta, rows = page_of(request, qs.order_by(order, 'pk'))
        return paged_response(meta, [_row(u) for u in rows])


class ClientDetailView(APIView):
    permission_classes = [IsModerator]

    def _user(self, pk):
        user = _clients().filter(pk=pk).first()
        if user is None:
            # Same answer for "does not exist" and "is staff/admin": staff learn nothing about admins.
            from django.http import Http404
            raise Http404
        return user

    def get(self, request, pk):
        return Response(_row(self._user(pk)))


class ClientPasswordView(ClientDetailView):
    def post(self, request, pk):
        user = self._user(pk)
        temp = reset_password(request.user, user, clients_only=True)
        return Response({'username': user.get_username(), 'temporary_password': temp})


class ClientSuspendView(ClientDetailView):
    def post(self, request, pk):
        user = apply_suspension(request.user, self._user(pk), request.data, clients_only=True)
        return Response(_row(user))

    def delete(self, request, pk):
        return Response(_row(lift_suspension(request.user, self._user(pk), clients_only=True)))
