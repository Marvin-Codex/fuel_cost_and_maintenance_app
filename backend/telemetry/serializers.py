import math
from datetime import timedelta

from django.conf import settings
from django.utils import timezone
from rest_framework import serializers

from .models import TelemetryReading
from .signals import SIGNAL_DEFINITIONS


class TelemetrySampleSerializer(serializers.Serializer):
    event_id = serializers.UUIDField()
    code = serializers.ChoiceField(choices=tuple(SIGNAL_DEFINITIONS))
    value = serializers.FloatField()
    observed_at = serializers.DateTimeField()

    def validate(self, attrs):
        value = attrs['value']
        if not math.isfinite(value):
            raise serializers.ValidationError('Value must be finite.')
        definition = SIGNAL_DEFINITIONS[attrs['code']]
        if value < definition['minimum'] or value > definition['maximum']:
            raise serializers.ValidationError({
                'value': 'Value is outside the signal range.'
            })
        return attrs

    def validate_observed_at(self, value):
        now = timezone.now()
        max_age = timedelta(
            days=getattr(settings, 'TELEMETRY_MAX_BACKFILL_DAYS', 30)
        )
        future_tolerance = timedelta(
            seconds=getattr(settings, 'TELEMETRY_FUTURE_TOLERANCE_SECONDS', 300)
        )
        if value < now - max_age or value > now + future_tolerance:
            raise serializers.ValidationError('Timestamp is outside the accepted window.')
        return value


class TelemetryBatchSerializer(serializers.Serializer):
    readings = TelemetrySampleSerializer(many=True, allow_empty=False, max_length=200)


class TelemetryReadingSerializer(serializers.ModelSerializer):
    label = serializers.SerializerMethodField()
    unit = serializers.SerializerMethodField()

    class Meta:
        model = TelemetryReading
        fields = ['event_id', 'code', 'label', 'value', 'unit', 'observed_at', 'received_at']

    def get_label(self, obj):
        return SIGNAL_DEFINITIONS[obj.code]['label']

    def get_unit(self, obj):
        return SIGNAL_DEFINITIONS[obj.code]['unit']