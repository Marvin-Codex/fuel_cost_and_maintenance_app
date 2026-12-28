from rest_framework_simplejwt.exceptions import InvalidToken
from rest_framework_simplejwt.serializers import TokenRefreshSerializer
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenRefreshView

from .sessions import _assert_not_void


class SessionTokenRefreshSerializer(TokenRefreshSerializer):
    def validate(self, attrs):
        from django.contrib.auth import get_user_model

        refresh = RefreshToken(attrs['refresh'])
        user = get_user_model().objects.filter(pk=refresh.get('user_id')).first()
        if user is None:
            raise InvalidToken('Unknown user.')
        _assert_not_void(user, refresh)
        return super().validate(attrs)


class SessionTokenRefreshView(TokenRefreshView):
    serializer_class = SessionTokenRefreshSerializer
