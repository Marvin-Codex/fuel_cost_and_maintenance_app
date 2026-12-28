"""Brute-force protection for the unauthenticated entry points.

Two limits guard sign-in: one per client address, one per username. The per-username limit is the
one that matters against an attacker who rotates addresses (or spoofs X-Forwarded-For) to dodge
the per-address limit while guessing one account's password.
"""
from django.conf import settings
from rest_framework.throttling import SimpleRateThrottle


class _AuthThrottle(SimpleRateThrottle):
    def get_rate(self):
        return settings.AUTH_THROTTLE_RATES[self.scope]


class LoginAddressThrottle(_AuthThrottle):
    scope = 'login_ip'

    def get_cache_key(self, request, view):
        return self.cache_format % {'scope': self.scope, 'ident': self.get_ident(request)}


class LoginUsernameThrottle(_AuthThrottle):
    scope = 'login_user'

    def get_cache_key(self, request, view):
        username = str(request.data.get('username', '')).strip().lower()[:150]
        if not username:
            return None
        return self.cache_format % {'scope': self.scope, 'ident': username}


class RegisterAddressThrottle(_AuthThrottle):
    scope = 'register_ip'

    def get_cache_key(self, request, view):
        return self.cache_format % {'scope': self.scope, 'ident': self.get_ident(request)}
