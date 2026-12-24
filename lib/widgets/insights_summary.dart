import '../services/units.dart';
import 'package:flutter/material.dart';

import '../features/trips/trip_insights.dart';

/// Compact live view of [TripInsights]. With [asOf] (time of the newest fix), an event from the
/// last [alertWithin] is shown as an alert.
class InsightsSummary extends StatelessWidget {
  const InsightsSummary({
    super.key,
    required this.insights,
    this.asOf,
    this.alertWithin = const Duration(seconds: 15),
    this.limit = 4,
  });

  final TripInsights insights;
  final DateTime? asOf;
  final Duration alertWithin;
  final int limit;

  String _clock(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
  }

  String _idle(int s) => s >= 60 ? '${s ~/ 60}m ${s % 60}s' : '${s}s';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final driving = insights.events.where((e) => e.type != 'idle').toList();
    final newest = driving.isEmpty ? null : driving.last;
    final fresh = newest != null &&
            asOf != null &&
            asOf!.difference(newest.timestamp) <= alertWithin
        ? newest
        : null;
    final recent = insights.events.reversed.take(limit).toList();
    Widget metric(String label, String value) => Padding(
          padding: const EdgeInsets.only(right: 16, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (fresh != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              fresh.type == 'speeding' && fresh.speedKmh != null
                  ? '${fresh.label} · ${Units.current.speed(fresh.speedKmh!)}'
                  : fresh.label,
              style: TextStyle(
                  color: scheme.onErrorContainer, fontWeight: FontWeight.w700),
            ),
          ),
        Wrap(children: [
          metric('Score', insights.score == null ? '—' : '${insights.score}'),
          metric('Braking', '${insights.harshBraking}'),
          metric('Accel.', '${insights.harshAcceleration}'),
          metric('Speeding', '${insights.speeding}'),
          metric('Idle', _idle(insights.idleSeconds)),
        ]),
        for (final e in recent)
          Text('${e.label} · ${_clock(e.timestamp)}',
              style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
