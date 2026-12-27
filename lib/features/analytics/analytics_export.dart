import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../services/units.dart';
import 'analytics_engine.dart';

/// Driving-behaviour figures only the server holds; shown when it could be reached.
class Behaviour {
  const Behaviour(
      {this.overspeed = 0,
      this.hardBraking = 0,
      this.idlingSeconds = 0,
      this.maxSpeedKmh});
  final int overspeed;
  final int hardBraking;
  final int idlingSeconds;
  final double? maxSpeedKmh;

  static Behaviour fromJson(Map<String, dynamic> m) => Behaviour(
        overspeed: (m['overspeed_events'] as num?)?.toInt() ?? 0,
        hardBraking: (m['hard_braking_events'] as num?)?.toInt() ?? 0,
        idlingSeconds: (m['idling_seconds'] as num?)?.toInt() ?? 0,
        maxSpeedKmh: (m['max_speed_kmh'] as num?)?.toDouble(),
      );
}

String durationText(num seconds) {
  if (seconds <= 0) return '—';
  final h = seconds ~/ 3600;
  final m = ((seconds % 3600) / 60).round();
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}m' : '${m}m';
}

String moneyText(String currency, double v) {
  final grouped = v
      .round()
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return '$currency $grouped';
}

String _csv(Object? v) => '"${'$v'.replaceAll('"', '""')}"';

/// Rows of the grouped table (shared by the CSV and the PDF).
List<List<String>> tableRows(AnalyticsReport r, String currency) {
  List<String> line(AnalyticsBucket b, String label) => [
        label,
        moneyText(currency, b.totalExpense),
        moneyText(currency, b.fuelCost),
        moneyText(currency, b.maintenanceCost),
        Units.current.volume(b.fuelLitres),
        '${b.tripCount}',
        Units.current.distance(b.distanceKm, digits: 1),
        durationText(b.durationSeconds),
        b.avgSpeedKmh == null ? '—' : Units.current.speed(b.avgSpeedKmh!),
        b.costPerKm == null
            ? '—'
            : '${moneyText(currency, b.costPerKm! / Units.current.distanceValue(1))}/${Units.current.distanceUnit}',
      ];
  return [
    for (final g in r.groups) line(g, g.label),
    line(r.totals, 'TOTAL'),
  ];
}

const tableHeader = [
  'Group',
  'Total spend',
  'Fuel',
  'Service',
  'Fuel bought',
  'Trips',
  'Distance',
  'Travel time',
  'Avg speed',
  'Cost / distance',
];

String buildCsv(AnalyticsReport r, String currency, {Behaviour? behaviour}) {
  final out = StringBuffer()..writeln(tableHeader.map(_csv).join(','));
  for (final row in tableRows(r, currency)) {
    out.writeln(row.map(_csv).join(','));
  }
  if (behaviour != null) {
    out
      ..writeln()
      ..writeln('${_csv('Overspeed events')},${_csv(behaviour.overspeed)}')
      ..writeln('${_csv('Hard braking events')},${_csv(behaviour.hardBraking)}')
      ..writeln(
          '${_csv('Excess idling')},${_csv(durationText(behaviour.idlingSeconds))}');
  }
  return out.toString();
}

Uint8List csvBytes(String csv) => Uint8List.fromList(utf8.encode(csv));

List<(String, String)> kpiList(AnalyticsReport r, String currency,
    {Behaviour? behaviour}) {
  final t = r.totals;
  final u = Units.current;
  return [
    ('Total expense', moneyText(currency, t.totalExpense)),
    ('Fuel spend', moneyText(currency, t.fuelCost)),
    ('Service spend', moneyText(currency, t.maintenanceCost)),
    ('Fill-ups', '${t.fillUps}'),
    ('Fuel bought', u.volume(t.fuelLitres)),
    (
      'Avg fuel price',
      t.avgFuelPrice == null
          ? '—'
          : '${moneyText(currency, u.pricePerVolumeValue(t.avgFuelPrice!))}${u.pricePerVolumeUnit}'
    ),
    ('Services', '${t.serviceCount}'),
    ('Trips', '${t.tripCount}'),
    ('Distance', u.distance(t.distanceKm, digits: 1)),
    (
      'Avg trip',
      t.avgTripKm == null ? '—' : u.distance(t.avgTripKm!, digits: 1)
    ),
    (
      'Longest trip',
      t.longestTripKm > 0 ? u.distance(t.longestTripKm, digits: 1) : '—'
    ),
    ('Travel time', durationText(t.durationSeconds)),
    ('Avg speed', t.avgSpeedKmh == null ? '—' : u.speed(t.avgSpeedKmh!)),
    (
      'Consumption',
      t.consumptionL100 == null ? '—' : u.consumption(t.consumptionL100!)
    ),
    if (behaviour != null) ...[
      (
        'Top speed',
        behaviour.maxSpeedKmh == null ? '—' : u.speed(behaviour.maxSpeedKmh!)
      ),
      ('Overspeed events', '${behaviour.overspeed}'),
      ('Hard brakes', '${behaviour.hardBraking}'),
      ('Excess idling', durationText(behaviour.idlingSeconds)),
    ],
  ];
}

/// A PDF built on the phone, so it works offline. Same sections as the web/server export.
Future<Uint8List> buildPdf(
  AnalyticsReport r,
  AnalyticsFilter f,
  String currency, {
  Behaviour? behaviour,
  required String periodText,
  required String scopeText,
}) async {
  final doc = pw.Document(title: 'Expense & usage report');
  final kpis = kpiList(r, currency, behaviour: behaviour);
  const head = pw.TextStyle(fontSize: 8, color: PdfColors.grey700);

  pw.Widget breakdown(String title, List<AnalyticsBucket> rows,
      double Function(AnalyticsBucket) v) {
    final shown = rows.where((b) => v(b) > 0).toList();
    return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(height: 10),
          pw.Text(title,
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          if (shown.isEmpty)
            pw.Text('None in this period.', style: head)
          else
            pw.TableHelper.fromTextArray(
              headers: ['', 'Spend'],
              data: [
                for (final b in shown) [b.label, moneyText(currency, v(b))]
              ],
              cellStyle: const pw.TextStyle(fontSize: 8),
              headerStyle:
                  pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
              cellAlignments: {1: pw.Alignment.centerRight},
            ),
        ]);
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(28),
    build: (context) => [
      pw.Text('Expense & usage report',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.Text(
          'Period: $periodText · Vehicles: $scopeText'
          '${f.fuelType != null ? ' · Fuel type: ${f.fuelType}' : ''}'
          ' · Grouped by ${f.group.name}',
          style: head),
      pw.Text('Prepared ${DateTime.now().toString().substring(0, 16)}',
          style: head),
      pw.SizedBox(height: 10),
      pw.Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (k, v) in kpis)
          pw.Container(
            width: 190,
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                border: pw.Border.all(color: PdfColors.grey400, width: 0.4)),
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(k.toUpperCase(),
                      style: const pw.TextStyle(
                          fontSize: 6.5, color: PdfColors.grey700)),
                  pw.Text(v,
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ]),
          ),
      ]),
      pw.SizedBox(height: 12),
      pw.Text('Breakdown by ${f.group.name}',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      if (r.groups.isEmpty)
        pw.Text('Nothing recorded for these filters.', style: head)
      else
        pw.TableHelper.fromTextArray(
          headers: tableHeader,
          data: tableRows(r, currency),
          cellStyle: const pw.TextStyle(fontSize: 7.5),
          headerStyle: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white),
          headerDecoration:
              const pw.BoxDecoration(color: PdfColor.fromInt(0xFF12304A)),
          cellAlignments: {
            for (var i = 1; i < tableHeader.length; i++)
              i: pw.Alignment.centerRight
          },
          oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
        ),
      breakdown('Fuel spend by fuel type', r.fuelByType, (b) => b.fuelCost),
      breakdown('Service spend by service', r.serviceByType,
          (b) => b.maintenanceCost),
    ],
  ));
  return doc.save();
}
