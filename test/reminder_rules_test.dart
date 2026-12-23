import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_cost_and_maintenance_app/features/reminders/reminder_rules.dart';

Map<String, dynamic> reminder({
  String id = 'r1',
  String status = 'upcoming',
  int? kmRemaining,
  String? dueDate,
  int? repeatKm,
  int? repeatMonths,
  int beforeDays = 7,
}) =>
    {
      'id': id,
      'vehicle': 'v1',
      'service_type': 'Oil Change',
      'computed_status': status,
      'status': 'open',
      'km_remaining': kmRemaining,
      'due_date': dueDate,
      'repeat_every_km': repeatKm,
      'repeat_every_months': repeatMonths,
      'remind_before_days': beforeDays,
    };

void main() {
  test('repeat label', () {
    expect(repeatLabel(reminder()), '');
    expect(repeatLabel(reminder(repeatKm: 5000)), 'Repeats every 5,000 km');
    expect(repeatLabel(reminder(repeatKm: 5000, repeatMonths: 6)),
        'Repeats every 5,000 km or 6 months');
    expect(repeatLabel(reminder(repeatMonths: 1)), 'Repeats every 1 month');
  });

  test('summary reads naturally', () {
    expect(reminderSummary(reminder(status: 'due_soon', kmRemaining: 420, dueDate: '2027-01-10')),
        'due soon • 420 km left • by 2027-01-10');
    expect(reminderSummary(reminder(status: 'overdue', kmRemaining: -1250)),
        'overdue • 1,250 km overdue');
  });

  test('only overdue and due-soon reminders alert now, once per status', () {
    final alerts = dueAlerts([
      reminder(id: 'a', status: 'upcoming'),
      reminder(id: 'b', status: 'due_soon', kmRemaining: 300),
      reminder(id: 'c', status: 'overdue', kmRemaining: -10),
    ], labelFor: (_) => 'Hilux');
    expect(alerts.map((a) => a.key), ['b:due_soon', 'c:overdue']);
    expect(alerts.first.title, 'Oil Change is due soon');
    expect(alerts.first.body.startsWith('Hilux: '), isTrue);
    expect(alerts[0].id, isNot(alerts[1].id));
  });

  test('scheduled alerts: heads-up and due day at 08:00, future only', () {
    final now = DateTime(2026, 12, 24, 12);
    final list = scheduledAlerts([reminder(dueDate: '2027-01-20')], now);
    expect(list.length, 2);
    expect(list[0].at, DateTime(2027, 1, 13, 8));
    expect(list[1].at, DateTime(2027, 1, 20, 8));
    expect(list[0].id, isNot(list[1].id));
    // Heads-up already passed: only the due day remains.
    expect(scheduledAlerts([reminder(dueDate: '2026-12-28')], now).length, 1);
    // Past, or no date, or finished: nothing.
    expect(scheduledAlerts([reminder(dueDate: '2026-12-01')], now), isEmpty);
    expect(scheduledAlerts([reminder()], now), isEmpty);
    final done = reminder(dueDate: '2027-02-01')..['computed_status'] = 'completed';
    expect(scheduledAlerts([done], now), isEmpty);
  });

  test('ids are stable and differ per kind', () {
    expect(stableId('abc', 1), stableId('abc', 1));
    expect(stableId('abc', 1), isNot(stableId('abc', 2)));
    expect(stableId('abc', 0), greaterThanOrEqualTo(0));
  });
}
