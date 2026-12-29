import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../services/api_service.dart';
import '../../widgets/offline_notice.dart';
import 'map_api.dart';
import 'map_models.dart';

/// Staff view of every road report ever made: how many, which kinds, and which areas keep
/// coming back. Reads `/api/v1/incident-stats/` (staff only on the server too).
class IncidentStatsPage extends StatefulWidget {
  const IncidentStatsPage({super.key, required this.api});
  final ApiService api;

  @override
  State<IncidentStatsPage> createState() => _IncidentStatsPageState();
}

class _IncidentStatsPageState extends State<IncidentStatsPage> {
  static const _periods = {
    'week': 'Week',
    'month': 'Month',
    '3months': '3 months',
    '6months': '6 months',
    'year': 'Year',
    'all': 'All time',
  };

  late final MapApi _map = MapApi(widget.api);
  final MapController _mapController = MapController();
  String _period = 'month';
  String? _kind;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _map.call('GET', '/api/v1/incident-stats/', query: {
        'period': _period,
        if (_kind != null) 'kind': _kind!,
      });
      if (!mounted) return;
      setState(() {
        _data = data is Map ? Map<String, dynamic>.from(data) : null;
        _loading = false;
      });
    } on MapApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> _list(String key) => [
        for (final e in (_data?[key] as List? ?? const []))
          Map<String, dynamic>.from(e as Map)
      ];

  LatLng _at(Map<String, dynamic> m) => LatLng(
      (m['latitude'] as num).toDouble(), (m['longitude'] as num).toDouble());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _data;
    final hotspots = _list('hotspots');
    final points = _list('points');
    final byKind = Map<String, dynamic>.from((data?['by_kind'] as Map?) ?? {});
    final maxKind = byKind.values.fold<int>(1, (m, v) => (v as num).toInt() > m ? (v).toInt() : m);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const OfflineBanner('Incident statistics', margin: EdgeInsets.only(bottom: 12)),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final e in _periods.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _period == e.key,
                onSelected: (_) {
                  _period = e.key;
                  _load();
                },
              ),
          ]),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            value: _kind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Type'),
            items: [
              const DropdownMenuItem(value: null, child: Text('All types')),
              for (final k in reportKinds)
                DropdownMenuItem(value: k.value, child: Text(k.label)),
            ],
            onChanged: (v) {
              _kind = v;
              _load();
            },
          ),
          const SizedBox(height: 16),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          if (data != null) ...[
            Row(children: [
              _tile('Reports', '${data['total']}'),
              const SizedBox(width: 12),
              _tile('Repeat areas', '${data['repeat_areas']}'),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              height: 260,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: hotspots.isNotEmpty
                        ? _at(hotspots.first)
                        : const LatLng(0.3476, 32.5825),
                    initialZoom: 11,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'fuel_cost_and_maintenance_app',
                    ),
                    CircleLayer(circles: [
                      for (final h in hotspots)
                        if (h['repeat'] == true)
                          CircleMarker(
                            point: _at(h),
                            radius: 600,
                            useRadiusInMeter: true,
                            color: Colors.red.withOpacity(0.15),
                            borderColor: Colors.red.withOpacity(0.7),
                            borderStrokeWidth: 2,
                          ),
                      for (final p in points)
                        CircleMarker(
                          point: _at(p),
                          radius: 5,
                          color: reportKindFor('${p['kind']}')
                              .color
                              .withOpacity(p['live'] == true ? 1 : 0.5),
                        ),
                    ]),
                  ],
                ),
              ),
            ),
            if (data['truncated'] == true)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Map shows the most recent reports only.',
                    style: theme.textTheme.bodySmall),
              ),
            const SizedBox(height: 16),
            Text('Areas with the most reports', style: theme.textTheme.titleMedium),
            if (hotspots.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No reports in this period.'),
              ),
            for (final h in hotspots.take(15))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: h['repeat'] == true
                      ? theme.colorScheme.errorContainer
                      : theme.colorScheme.surfaceContainerHighest,
                  child: Text('${h['count']}'),
                ),
                title: Text(h['near'] != null
                    ? 'Near ${h['near']}'
                    : '${(h['latitude'] as num).toStringAsFixed(4)}, ${(h['longitude'] as num).toStringAsFixed(4)}'),
                subtitle: Text(
                    '${(Map<String, dynamic>.from(h['by_kind'] as Map)).entries.map((e) => '${reportKindFor(e.key).label} ×${e.value}').join(', ')}'
                    '${(h['live_now'] as num) > 0 ? ' · live now' : ''}'),
                onTap: () => _mapController.move(_at(h), 15),
              ),
            const SizedBox(height: 12),
            Text('By type', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            for (final e in byKind.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(
                      width: 130,
                      child: Text(reportKindFor(e.key).label,
                          overflow: TextOverflow.ellipsis)),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (e.value as num) / maxKind,
                      color: reportKindFor(e.key).color,
                      minHeight: 10,
                    ),
                  ),
                  SizedBox(
                      width: 40,
                      child: Text('${e.value}', textAlign: TextAlign.end)),
                ]),
              ),
          ],
        ],
      ),
    );
  }

  Widget _tile(String label, String value) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: Theme.of(context).textTheme.headlineSmall),
              Text(label),
            ]),
          ),
        ),
      );
}
