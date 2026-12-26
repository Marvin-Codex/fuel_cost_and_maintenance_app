from rest_framework import serializers, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from .models import DeviceToken


class TokenSerializer(serializers.Serializer):
    token = serializers.CharField(max_length=300)
    platform = serializers.ChoiceField(choices=['android', 'ios', 'web'], required=False, allow_blank=True)


@api_view(['POST', 'DELETE'])
@permission_classes([IsAuthenticated])
def devices(request):
    """Register this phone for push (POST), or stop pushing to it (DELETE), e.g. on sign-out."""
    serializer = TokenSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    token = serializer.validated_data['token']
    if request.method == 'DELETE':
        DeviceToken.objects.filter(user=request.user, token=token).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
    # A token belongs to one account: signing in as someone else on the same phone moves it.
    DeviceToken.objects.update_or_create(
        token=token, defaults={'user': request.user, 'platform': serializer.validated_data.get('platform', '')})
    return Response({'registered': True}, status=status.HTTP_201_CREATED)
