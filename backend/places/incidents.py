"""Incident history and hotspot statistics for staff / superadmin.

Road reports are never deleted when they expire, are cleared or hidden: they stay in the table as
history. This view aggregates that history over a period and groups reports into ~1 km grid cells
so repeat trouble spots stand out.
"""
import math
from collections import Counter, defaultdict
from datetime import timedelta

from django.db.models import Count
from django.db.models.functions import TruncDate
from django.utils import timezone
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Place, RoadReport
from .permissions import IsModerator

PERIODS = {'week': 7, 'month': 30, '3months': 90, '6months': 182, 'year': 365, 'all': None}
CELL_DEGREES = 0.01        # about 1.1 km of latitude
MAX_POINTS = 2000          # keep the map responsive
MAX_HOTSPOTS = 30


def cell_of(lat, lng):
    return (math.floor(lat / CELL_DEGREES), math.floor(lng / CELL_DEGREES))


class IncidentStatsView(APIView):
    """GET /api/v1/incident-stats/?period=week|month|3months|6months|year|all[&kind=a,b][&status=x]"""

    permission_classes = [IsModerator]

    def get(self, request):
        period = request.query_params.get('period', 'month')
        days = PERIODS.get(period, PERIODS['month'])
        period = period if period in PERIODS else 'month'
        since = timezone.now() - timedelta(days=days) if days else None

        qs = RoadReport.objects.all()
        if since:
            qs = qs.filter(created_at__gte=since)
        kinds = [k for k in request.query_params.get('kind', '').split(',') if k in RoadReport.Kind.values]
        if kinds:
            qs = qs.filter(kind__in=kinds)
        statuses = [s for s in request.query_params.get('status', '').split(',') if s in RoadReport.Status.values]
        if statuses:
            qs = qs.filter(status__in=statuses)

        rows = list(qs.order_by('-created_at').values(
            'id', 'kind', 'status', 'note', 'latitude', 'longitude', 'created_at',
            'confirm_count', 'clear_count',
        ))
        now = timezone.now()
        active_ids = set(
            RoadReport.objects.filter(
                id__in=[r['id'] for r in rows], status=RoadReport.Status.ACTIVE, expires_at__gt=now
            ).values_list('id', flat=True)
        )

        cells = defaultdict(list)
        for row in rows:
            row['live'] = row['id'] in active_ids
            cells[cell_of(row['latitude'], row['longitude'])].append(row)

        hotspots = []
        for members in cells.values():
            lat = sum(m['latitude'] for m in members) / len(members)
            lng = sum(m['longitude'] for m in members) / len(members)
            hotspots.append({
                'latitude': round(lat, 5),
                'longitude': round(lng, 5),
                'count': len(members),
                'repeat': len(members) >= 2,
                'by_kind': dict(Counter(m['kind'] for m in members)),
                'first_at': min(m['created_at'] for m in members),
                'last_at': max(m['created_at'] for m in members),
                'live_now': sum(1 for m in members if m['live']),
            })
        hotspots = sorted(hotspots, key=lambda h: (-h['count'], -h['last_at'].timestamp()))[:MAX_HOTSPOTS]
        for spot in hotspots:
            near = Place.objects.filter(
                status=Place.Status.APPROVED,
                latitude__range=(spot['latitude'] - CELL_DEGREES, spot['latitude'] + CELL_DEGREES),
                longitude__range=(spot['longitude'] - CELL_DEGREES, spot['longitude'] + CELL_DEGREES),
            ).values_list('name', flat=True).first()
            spot['near'] = near

        daily = (
            qs.annotate(day=TruncDate('created_at')).values('day').annotate(n=Count('id')).order_by('day')
        )
        return Response({
            'period': period,
            'days': days,
            'since': since,
            'total': len(rows),
            'repeat_areas': sum(1 for h in hotspots if h['repeat']),
            'by_kind': dict(Counter(r['kind'] for r in rows)),
            'by_status': dict(Counter(r['status'] for r in rows)),
            'daily': [{'day': d['day'], 'count': d['n']} for d in daily],
            'hotspots': hotspots,
            'points': rows[:MAX_POINTS],
            'truncated': len(rows) > MAX_POINTS,
            'kinds': [{'value': v, 'label': label} for v, label in RoadReport.Kind.choices],
        })
