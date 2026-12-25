"""PDF export of the analytics report (same filters as the JSON report)."""
import io
from datetime import datetime

from django.http import HttpResponse
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle
from rest_framework.response import Response

from preferences.models import UserPreference

from .analytics import AnalyticsReportView

KM_PER_MILE = 1.609344
LITRES_PER_GALLON = 3.785411784
MPG_FACTOR = 235.214583


class _Fmt:
    def __init__(self, imperial, currency):
        self.imperial, self.currency = imperial, currency

    def money(self, v):
        return '—' if v is None else f'{self.currency} {round(v):,}'

    def dist(self, km, d=1):
        if km is None:
            return '—'
        v = km / KM_PER_MILE if self.imperial else km
        return f'{v:,.{d}f} {"mi" if self.imperial else "km"}'

    def vol(self, l):
        if l is None:
            return '—'
        v = l / LITRES_PER_GALLON if self.imperial else l
        return f'{v:,.1f} {"gal" if self.imperial else "L"}'

    def speed(self, kmh):
        if kmh is None:
            return '—'
        v = kmh / KM_PER_MILE if self.imperial else kmh
        return f'{v:,.1f} {"mph" if self.imperial else "km/h"}'

    def cons(self, l100):
        if not l100:
            return '—'
        return f'{MPG_FACTOR / l100:.1f} mpg' if self.imperial else f'{l100:.1f} L/100 km'

    def price(self, per_litre):
        if per_litre is None:
            return '—'
        v = per_litre * LITRES_PER_GALLON if self.imperial else per_litre
        return f'{self.currency} {round(v):,}/{"gal" if self.imperial else "L"}'

    def per_dist(self, per_km):
        if per_km is None:
            return '—'
        v = per_km * KM_PER_MILE if self.imperial else per_km
        return f'{self.currency} {round(v):,}/{"mi" if self.imperial else "km"}'

    @staticmethod
    def dur(seconds):
        if not seconds:
            return '—'
        h, m = divmod(int(round(seconds / 60)), 60)
        return f'{h}h {m:02d}m' if h else f'{m}m'


def render_pdf(report, f, who, title='Expense & usage report'):
    buf = io.BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=landscape(A4), leftMargin=12 * mm, rightMargin=12 * mm,
                            topMargin=12 * mm, bottomMargin=12 * mm, title=title, author='Fuel & Maintenance')
    styles = getSampleStyleSheet()
    small = ParagraphStyle('small', parent=styles['Normal'], fontSize=8, textColor=colors.HexColor('#5a6578'))
    h2 = ParagraphStyle('h2', parent=styles['Heading2'], spaceBefore=10, spaceAfter=4)
    fl = report['filters']
    vehicles = report['vehicles']
    scope = ('all vehicles' if fl['vehicles'] == 'all'
             else ', '.join(v['name'] for v in vehicles if v['id'] in fl['vehicles']))
    story = [
        Paragraph(title, styles['Title']),
        Paragraph(
            f"Period: {fl['from'] or 'start'} to {fl['to'] or 'today'} · Vehicles: {scope or 'all vehicles'}"
            f"{' · Fuel type: ' + fl['fuel_type'] if fl['fuel_type'] else ''}"
            f" · Grouped by {fl['group_by'].replace('_', ' ')}", small),
        Paragraph(f"Prepared for {who} on {datetime.now():%d %b %Y %H:%M}", small),
        Spacer(1, 6),
    ]
    t = report['totals']
    kpis = [
        ('Total expense', f.money(t['total_expense'])), ('Fuel spend', f.money(t['fuel_cost'])),
        ('Service spend', f.money(t['maintenance_cost'])), ('Cost / distance', f.per_dist(t['cost_per_km'])),
        ('Fill-ups', str(t['fuel_fill_ups'])), ('Fuel bought', f.vol(t['fuel_liters'])),
        ('Avg fuel price', f.price(t['avg_fuel_price'])), ('Services', str(t['maintenance_count'])),
        ('Trips', str(t['trip_count'])), ('Distance', f.dist(t['distance_km'])),
        ('Avg trip', f.dist(t['avg_trip_km'])), ('Longest trip', f.dist(t['longest_trip_km'])),
        ('Travel time', f.dur(t['duration_seconds'])), ('Avg speed', f.speed(t['avg_speed_kmh'])),
        ('Top speed', f.speed(t['max_speed_kmh'])), ('Consumption', f.cons(t['avg_consumption_l100'])),
        ('Overspeed events', str(t['overspeed_events'])), ('Hard brakes', str(t['hard_braking_events'])),
        ('Excess idling', f.dur(t['idling_seconds'])), ('Fuel cost / distance', f.per_dist(t['fuel_cost_per_km'])),
    ]
    rows = []
    for i in range(0, len(kpis), 4):
        chunk = kpis[i:i + 4]
        rows.append([Paragraph(f'<font size=7 color="#5a6578">{k.upper()}</font><br/><b>{v}</b>', styles['Normal'])
                     for k, v in chunk])
    kt = Table(rows, colWidths=[(landscape(A4)[0] - 24 * mm) / 4] * 4)
    kt.setStyle(TableStyle([('GRID', (0, 0), (-1, -1), 0.4, colors.HexColor('#d5dbe6')),
                            ('BACKGROUND', (0, 0), (-1, -1), colors.HexColor('#f5f8fc')),
                            ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'), ('TOPPADDING', (0, 0), (-1, -1), 6),
                            ('BOTTOMPADDING', (0, 0), (-1, -1), 6)]))
    story += [kt, Paragraph(f"Breakdown by {fl['group_by'].replace('_', ' ')}", h2)]

    head = ['Group', 'Total spend', 'Fuel', 'Service', 'Fuel bought', 'Trips', 'Distance', 'Travel time', 'Avg speed', 'Cost/dist.']

    def line(g):
        return [str(g['label']), f.money(g['total_expense']), f.money(g['fuel_cost']), f.money(g['maintenance_cost']),
                f.vol(g['fuel_liters']), str(g['trip_count']), f.dist(g['distance_km']), f.dur(g['duration_seconds']),
                f.speed(g['avg_speed_kmh']), f.per_dist(g['cost_per_km'])]

    data = [head] + [line(g) for g in report['groups']] + [line({**t, 'label': 'TOTAL'})]
    gt = Table(data, repeatRows=1)
    gt.setStyle(TableStyle([
        ('FONTSIZE', (0, 0), (-1, -1), 7.5), ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#12304a')),
        ('TEXTCOLOR', (0, 0), (-1, 0), colors.white), ('ALIGN', (1, 0), (-1, -1), 'RIGHT'),
        ('ROWBACKGROUNDS', (0, 1), (-1, -2), [colors.white, colors.HexColor('#f5f8fc')]),
        ('FONTNAME', (0, -1), (-1, -1), 'Helvetica-Bold'), ('LINEABOVE', (0, -1), (-1, -1), 1, colors.HexColor('#12304a')),
        ('GRID', (0, 0), (-1, -1), 0.25, colors.HexColor('#d5dbe6')),
    ]))
    story.append(gt if report['groups'] else Paragraph('Nothing recorded for these filters.', small))

    for title2, items, key in (('Fuel spend by fuel type', report['fuel_by_type'], 'fuel_cost'),
                               ('Service spend by service', report['service_by_type'], 'maintenance_cost')):
        story.append(Paragraph(title2, h2))
        if not items:
            story.append(Paragraph('None in this period.', small))
            continue
        bt = Table([['', 'Spend']] + [[i['label'], f.money(i[key])] for i in items], colWidths=[90 * mm, 40 * mm])
        bt.setStyle(TableStyle([('FONTSIZE', (0, 0), (-1, -1), 8), ('ALIGN', (1, 0), (1, -1), 'RIGHT'),
                                ('GRID', (0, 0), (-1, -1), 0.25, colors.HexColor('#d5dbe6')),
                                ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#eef2f8'))]))
        story.append(bt)
    doc.build(story)
    return buf.getvalue()


class AnalyticsPdfView(AnalyticsReportView):
    """Same filters as the JSON report; needs analytics.export on top of analytics.view."""

    def permission_for_action(self):
        return 'analytics.export'

    def get(self, request):
        data = self.build(request)
        if isinstance(data, Response):
            return data
        prefs = UserPreference.objects.filter(user=request.user).first()
        units = request.query_params.get('units') or getattr(prefs, 'units', 'metric')
        currency = (getattr(prefs, 'currency', None) or 'UGX')
        pdf = render_pdf(data, _Fmt(units == 'imperial', currency),
                         request.user.get_full_name() or request.user.get_username())
        response = HttpResponse(pdf, content_type='application/pdf')
        response['Content-Disposition'] = 'attachment; filename="analytics-report.pdf"'
        return response
