import json
from datetime import timedelta

from django.utils import timezone
from rest_framework import serializers

MAX_BATCH = 500
MAX_EXTRA_BYTES = 2048
MAX_AGE = timedelta(days=30)  # older fixes are almost certainly a clock fault
MAX_FUTURE = timedelta(minutes=5)


class PositionSerializer(serializers.Serializer):
    """The normalized position every gateway/device sends. See docs/TRACKERS.md."""

    latitude = serializers.FloatField(min_value=-90, max_value=90)
    longitude = serializers.FloatField(min_value=-180, max_value=180)
    observed_at = serializers.DateTimeField()
    speed_kmh = serializers.FloatField(min_value=0, max_value=400, required=False, allow_null=True)
    heading = serializers.FloatField(min_value=0, max_value=360, required=False, allow_null=True)
    altitude_m = serializers.FloatField(min_value=-500, max_value=20000, required=False, allow_null=True)
    satellites = serializers.IntegerField(min_value=0, max_value=100, required=False, allow_null=True)
    hdop = serializers.FloatField(min_value=0, max_value=1000, required=False, allow_null=True)
    ignition = serializers.BooleanField(required=False, allow_null=True)
    odometer_m = serializers.IntegerField(min_value=0, required=False, allow_null=True)
    battery_v = serializers.FloatField(min_value=0, max_value=100, required=False, allow_null=True)
    extra = serializers.DictField(required=False)

    def validate_observed_at(self, value):
        now = timezone.now()
        if value > now + MAX_FUTURE:
            raise serializers.ValidationError('Timestamp is in the future.')
        if value < now - MAX_AGE:
            raise serializers.ValidationError('Timestamp is too old.')
        return value

    def validate_extra(self, value):
        if len(json.dumps(value, default=str)) > MAX_EXTRA_BYTES:
            raise serializers.ValidationError(f'extra must be under {MAX_EXTRA_BYTES} bytes.')
        return value


class PositionBatchSerializer(serializers.Serializer):
    positions = PositionSerializer(many=True, allow_empty=False, max_length=MAX_BATCH)
