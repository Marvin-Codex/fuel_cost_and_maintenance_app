/// Pure helpers for service reminders: wording, repeat rules and what to notify about.
/// A reminder is the server's JSON map (see MaintenanceReminderSerializer).
library;

import '../../services/units.dart';

String reminderStatus(Map<String, dynamic> r) =>
    (r['computed_status'] ?? r['status'] ?? 'upcoming').toString();

bool isOpenReminder(Map<String, dynamic> r) {
  final s = reminderStatus(r);
  return s != 'completed' && s != 'dismissed';
}

int? _int(dynamic v) => v == null ? null : int.tryParse('$v');

/// "Repeats every 5,000 km or 6 months", or '' when the reminder does not repeat.
String repeatLabel(Map<String, dynamic> r) {
  final km = _int(r['repeat_every_km']);
  final months = _int(r['repeat_every_months']);
  final parts = <String>[
    if (km != null && km > 0) '${_grouped(Units.current.distanceValue(km.toDouble()).round())} ${Units.current.distanceUnit}',
    if (months != null && months > 0) '$months month${months == 1 ? '' : 's'}',
  ];
  return parts.isEmpty ? '' : 'Repeats every ${parts.join(' or ')}';
}

String _grouped(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// One-line description: "due soon • 420 km left • by 2027-01-10 • Repeats every 5,000 km".
String reminderSummary(Map<String, dynamic> r) {
  final km = _int(r['km_remaining']);
  final parts = <String>[reminderStatus(r).replaceAll('_', ' ')];
  if (km != null) {
    parts.add(km >= 0 ? '${_grouped(Units.current.distanceValue(km.toDouble()).round())} ${Units.current.distanceUnit} left' : '${_grouped(Units.current.distanceValue(-km.toDouble()).round())} ${Units.current.distanceUnit} overdue');
  }
  final date = r['due_date']?.toString();
  if (date != null && date.isNotEmpty) parts.add('by $date');
  final repeat = repeatLabel(r);
  if (repeat.isNotEmpty) parts.add(repeat);
  return parts.join(' • ');
}

DateTime? _date(dynamic v) {
  final s = v?.toString();
  if (s == null || s.length < 10) return null;
  final p = s.substring(0, 10).split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// Stable across app runs (String.hashCode is not).
int stableId(String text, int kind) {
  var h = 17;
  for (final c in text.codeUnits) {
    h = (h * 31 + c) & 0x1fffffff;
  }
  return (h * 3 + kind) & 0x7fffffff;
}

class ReminderAlert {
  const ReminderAlert({required this.key, required this.id, required this.title, required this.body});
  final String key; // reminder id + status: notify once per status
  final int id;
  final String title;
  final String body;
}

/// Reminders that are overdue or due soon right now.
List<ReminderAlert> dueAlerts(List<Map<String, dynamic>> reminders,
    {String Function(String? vehicleId)? labelFor}) {
  final out = <ReminderAlert>[];
  for (final r in reminders) {
    final status = reminderStatus(r);
    if (status != 'overdue' && status != 'due_soon') continue;
    final id = r['id']?.toString();
    if (id == null) continue;
    final name = (r['service_type'] ?? 'Service').toString();
    final vehicle = labelFor?.call(r['vehicle']?.toString()) ?? '';
    out.add(ReminderAlert(
      key: '$id:$status',
      id: stableId(id, 0),
      title: '$name ${status == 'overdue' ? 'is overdue' : 'is due soon'}',
      body: vehicle.isEmpty ? reminderSummary(r) : '$vehicle: ${reminderSummary(r)}',
    ));
  }
  return out;
}

class ScheduledAlert {
  const ScheduledAlert({required this.id, required this.at, required this.title, required this.body});
  final int id;
  final DateTime at; // local time
  final String title;
  final String body;
}

/// Notifications to schedule for date-based reminders: a heads-up `remind_before_days` ahead and
/// one on the due day, both at 08:00 local time, and only if still in the future.
List<ScheduledAlert> scheduledAlerts(List<Map<String, dynamic>> reminders, DateTime now,
    {String Function(String? vehicleId)? labelFor}) {
  final out = <ScheduledAlert>[];
  for (final r in reminders) {
    if (!isOpenReminder(r)) continue;
    final id = r['id']?.toString();
    final due = _date(r['due_date']);
    if (id == null || due == null) continue;
    final name = (r['service_type'] ?? 'Service').toString();
    final vehicle = labelFor?.call(r['vehicle']?.toString()) ?? '';
    final prefix = vehicle.isEmpty ? '' : '$vehicle: ';
    final before = _int(r['remind_before_days']) ?? 7;
    final headsUp = DateTime(due.year, due.month, due.day, 8).subtract(Duration(days: before));
    final dueDay = DateTime(due.year, due.month, due.day, 8);
    if (before > 0 && headsUp.isAfter(now)) {
      out.add(ScheduledAlert(
        id: stableId(id, 1),
        at: headsUp,
        title: '$name is due in $before day${before == 1 ? '' : 's'}',
        body: '$prefix${reminderSummary(r)}',
      ));
    }
    if (dueDay.isAfter(now)) {
      out.add(ScheduledAlert(
        id: stableId(id, 2),
        at: dueDay,
        title: '$name is due today',
        body: '$prefix${reminderSummary(r)}',
      ));
    }
  }
  return out;
}
