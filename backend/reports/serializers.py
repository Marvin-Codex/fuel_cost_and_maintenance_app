from rest_framework import serializers
from django.utils import timezone
from datetime import timedelta

from reports.models import Report, ReportVote, ReportTypeConfig


class ReportTypeConfigSerializer(serializers.ModelSerializer):
    class Meta:
        model = ReportTypeConfig
        fields = ['type_key', 'name', 'default_ttl_hours', 'icon']


class ReportSerializer(serializers.ModelSerializer):
    report_type = ReportTypeConfigSerializer(read_only=True)
    report_type_id = serializers.SlugField(write_only=True, required=True)
    lat = serializers.FloatField(required=True)
    lng = serializers.FloatField(required=True)
    client_id = serializers.UUIDField(required=False, allow_null=True)

    class Meta:
        model = Report
        fields = [
            'id', 'report_type', 'report_type_id', 'lat', 'lng',
            'radius_m', 'note', 'severity', 'created_by', 'source', 'client_id',
            'created_at', 'expires_at', 'confirmations', 'dismissals', 'status'
        ]
        read_only_fields = ['id', 'created_by', 'source', 'created_at',
                           'expires_at', 'confirmations', 'dismissals', 'status']

    def validate_report_type_id(self, value):
        if not ReportTypeConfig.objects.filter(type_key=value).exists():
            raise serializers.ValidationError(f'Unknown report type: {value}')
        return value

    def validate(self, attrs):
        lat, lng = attrs.get('lat'), attrs.get('lng')
        if lat is not None and lng is not None:
            if not (-90 <= lat <= 90) or not (-180 <= lng <= 180):
                raise serializers.ValidationError({'lat': 'lat/lng out of range'})
        return attrs

    def create(self, validated_data):
        report_type_obj = ReportTypeConfig.objects.get(type_key=validated_data.pop('report_type_id'))
        ttl_hours = report_type_obj.default_ttl_hours

        request = self.context.get('request')
        user = getattr(request, 'user', None) if request else None

        return Report.objects.create(
            report_type=report_type_obj,
            expires_at=timezone.now() + timedelta(hours=ttl_hours),
            created_by=user,
            source='user',
            **validated_data
        )


class ReportVoteSerializer(serializers.ModelSerializer):
    class Meta:
        model = ReportVote
        fields = ['report', 'value']
        read_only_fields = ['report']
