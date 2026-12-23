from django.db import IntegrityError
from django.db.models import Sum
from django.utils import timezone
from rest_framework.decorators import action
from rest_framework.response import Response

from vehicles.resource_api import VehicleScopedViewSet

from .models import MaintenanceRecord, MaintenanceReminder
from .reminders import finish_reminder, roll_reminders_for_record
from .serializers import MaintenanceRecordSerializer, MaintenanceReminderSerializer


class MaintenanceRecordViewSet(VehicleScopedViewSet):
    queryset = MaintenanceRecord.objects.all()
    serializer_class = MaintenanceRecordSerializer
    resource_name = 'maintenance'

    def get_queryset(self):
        queryset = super().get_queryset()
        vehicle_id = self.request.query_params.get('vehicle')
        if vehicle_id:
            queryset = queryset.filter(vehicle_id=vehicle_id)
        date_from = self.request.query_params.get('date_from')
        date_to = self.request.query_params.get('date_to')
        if date_from:
            queryset = queryset.filter(service_date__gte=date_from)
        if date_to:
            queryset = queryset.filter(service_date__lte=date_to)
        return queryset

    def perform_create(self, serializer):
        super().perform_create(serializer)
        record = serializer.instance
        if record is not None:
            roll_reminders_for_record(record)

    @action(detail=False, methods=['get'])
    def summary(self, _request):
        queryset = self.get_queryset()
        today = timezone.localdate()
        month_start = today.replace(day=1)
        year_start = today.replace(month=1, day=1)
        return Response({
            'record_count': queryset.count(),
            'total_cost': queryset.aggregate(value=Sum('cost'))['value'] or 0,
            'this_month_cost': queryset.filter(
                service_date__gte=month_start
            ).aggregate(value=Sum('cost'))['value'] or 0,
            'this_year_cost': queryset.filter(
                service_date__gte=year_start
            ).aggregate(value=Sum('cost'))['value'] or 0,
            'average_cost': queryset.aggregate(value=Sum('cost'))['value'] / queryset.count()
            if queryset.count() else 0,
        })


class MaintenanceReminderViewSet(VehicleScopedViewSet):
    queryset = MaintenanceReminder.objects.select_related('vehicle')
    serializer_class = MaintenanceReminderSerializer
    resource_name = 'maintenance'

    def permission_for_action(self, action=None):
        if (action or getattr(self, 'action', '')) in {'complete', 'dismiss'}:
            return 'maintenance.edit'
        return super().permission_for_action(action)

    def get_queryset(self):
        queryset = super().get_queryset()
        vehicle_id = self.request.query_params.get('vehicle')
        if vehicle_id:
            queryset = queryset.filter(vehicle_id=vehicle_id)
        status = self.request.query_params.get('status')
        if status in MaintenanceReminder.STATUS_CHOICES_DICT:
            queryset = queryset.filter(status=status)
        return queryset

    def perform_create(self, serializer):
        client_id = serializer.validated_data.get('client_id')
        if client_id is not None:
            existing = self.get_queryset().filter(
                owner=self.request.user,
                client_id=client_id,
            ).first()
            if existing is not None:
                serializer.instance = existing
                return
        try:
            super().perform_create(serializer)
        except IntegrityError:
            if client_id is None:
                raise
            existing = self.get_queryset().filter(
                owner=self.request.user,
                client_id=client_id,
            ).first()
            if existing is None:
                raise
            serializer.instance = existing

    @action(detail=False, methods=['get'])
    def upcoming(self, _request):
        reminders = self.get_queryset().filter(status=MaintenanceReminder.OPEN)
        records = [
            reminder for reminder in reminders
            if MaintenanceReminderSerializer(reminder).data['computed_status']
            in {'overdue', 'due_soon', 'upcoming'}
        ]
        return Response(self.get_serializer(records, many=True).data)

    @action(detail=True, methods=['post'])
    def complete(self, _request, pk=None):
        reminder = self.get_object()
        if reminder.status == MaintenanceReminder.OPEN:
            # Done now: a repeating reminder schedules the next one from today's odometer.
            finish_reminder(reminder, reminder.vehicle.odometer_km, timezone.localdate())
            reminder.refresh_from_db()
        return Response(self.get_serializer(reminder).data)

    @action(detail=True, methods=['post'])
    def dismiss(self, _request, pk=None):
        reminder = self.get_object()
        if reminder.status == MaintenanceReminder.OPEN:
            reminder.status = MaintenanceReminder.DISMISSED
            reminder.save(update_fields=['status', 'updated_at'])
        return Response(self.get_serializer(reminder).data)
