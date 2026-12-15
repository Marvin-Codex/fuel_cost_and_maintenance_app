from datetime import timedelta

from django.db import IntegrityError
from django.db.models import F
from django.utils import timezone
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle
from rest_framework.permissions import IsAuthenticated

from reports.models import Report, ReportTypeConfig, ReportVote
from reports.serializers import ReportSerializer, ReportTypeConfigSerializer, ReportVoteSerializer


class ReportThrottle(UserRateThrottle):
    """Rate limit: 10 reports per hour per user (scope 'reports')."""
    scope = 'reports'


class ReportViewSet(viewsets.ModelViewSet):
    """
    API endpoint for hazard/road reports.
    POST /api/v1/reports/ (rate limited 10/hour)
    """
    queryset = Report.objects.select_related('report_type', 'created_by')
    serializer_class = ReportSerializer
    permission_classes = [IsAuthenticated]
    throttle_classes = [ReportThrottle]
    http_method_names = ['get', 'post', 'head', 'options']

    def get_queryset(self):
        queryset = self.queryset.filter(status=Report.STATUS_ACTIVE)

        bbox = self.request.query_params.get('bbox')
        if bbox:
            try:
                min_lat, min_lng, max_lat, max_lng = map(float, bbox.split(','))
            except ValueError:
                raise ValidationError({'bbox': 'expected min_lat,min_lng,max_lat,max_lng'})
            queryset = queryset.filter(
                lat__gte=min_lat, lat__lte=max_lat,
                lng__gte=min_lng, lng__lte=max_lng
            )

        since = self.request.query_params.get('since')
        if since:
            from datetime import datetime
            try:
                since_dt = datetime.fromisoformat(since.replace('Z', '+00:00'))
            except ValueError:
                raise ValidationError({'since': 'invalid ISO timestamp'})
            queryset = queryset.filter(server_updated_at__gte=since_dt)

        return queryset.order_by('-server_updated_at')

    def perform_create(self, serializer):
        # created_by is set inside ReportSerializer.create() from request context.
        serializer.save()

    @action(detail=True, methods=['post'])
    def vote(self, request, pk=None):
        """
        POST /api/v1/reports/{id}/vote/
        Vote on a report (confirm/dismiss).
        """
        report = self.get_object()
        serializer = ReportVoteSerializer(data=request.data, context={'request': request})
        serializer.is_valid(raise_exception=True)
        try:
            vote = serializer.save(report=report)
        except IntegrityError:
            raise ValidationError({'detail': 'You have already voted on this report.'})

        if vote.value == ReportVote.VALUE_CONFIRM:
            # A confirmation extends the report's remaining life by half its TTL.
            Report.objects.filter(pk=report.pk).update(confirmations=F('confirmations') + 1)
            ttl_hours = report.report_type.default_ttl_hours
            new_expiry = max(
                report.expires_at,
                timezone.now() + timedelta(hours=ttl_hours / 2)
            )
            Report.objects.filter(pk=report.pk).update(expires_at=new_expiry)
            report.refresh_from_db(fields=['confirmations', 'expires_at'])
        else:
            Report.objects.filter(pk=report.pk).update(dismissals=F('dismissals') + 1)
            report.refresh_from_db(fields=['dismissals'])

        # Auto-hide when dismissals clearly outnumber confirmations.
        if report.dismissals >= report.confirmations + 3:
            Report.objects.filter(pk=report.pk).update(status=Report.STATUS_HIDDEN)
            report.refresh_from_db(fields=['status'])

        return Response(serializer.data, status=status.HTTP_201_CREATED)


class ReportTypeConfigViewSet(viewsets.ReadOnlyModelViewSet):
    """
    API endpoint for report type configurations.
    """
    queryset = ReportTypeConfig.objects.all()
    serializer_class = ReportTypeConfigSerializer
    permission_classes = [IsAuthenticated]
