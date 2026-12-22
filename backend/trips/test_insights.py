from datetime import datetime, timedelta, timezone

from django.test import SimpleTestCase

from .insights import driving_insights

T0 = datetime(2026, 12, 20, 8, 0, 0, tzinfo=timezone.utc)


def pt(sec, lat=0.3, speed=None):
    return {'latitude': lat, 'longitude': 32.6, 'timestamp': T0 + timedelta(seconds=sec), 'speed_kmh': speed}


class DrivingInsightsTests(SimpleTestCase):
    def test_harsh_braking_and_acceleration_from_reported_speed(self):
        # 0 -> 36 km/h in 2 s = 5 m/s^2 (harsh); 36 -> 0 in 2 s = -5 m/s^2 (harsh).
        r = driving_insights([pt(0, speed=0), pt(2, speed=36), pt(10, speed=36), pt(12, speed=0)], 0.5)
        self.assertEqual((r['harsh_acceleration'], r['harsh_braking']), (1, 1))
        kinds = [e['type'] for e in r['events']]
        self.assertEqual(kinds, ['harsh_acceleration', 'harsh_braking'])
        self.assertEqual(r['events'][1]['offset_seconds'], 12.0)

    def test_gentle_driving_is_not_flagged(self):
        r = driving_insights([pt(0, speed=0), pt(5, speed=18), pt(10, speed=36)], 1)
        self.assertEqual(r['events'], [])

    def test_sparse_fixes_and_glitches_are_ignored(self):
        self.assertEqual(driving_insights([pt(0, speed=0), pt(60, speed=90)], 1)['harsh_acceleration'], 0)
        # 0 -> 200 km/h in 1 s is a GPS glitch, not an acceleration.
        self.assertEqual(driving_insights([pt(0, speed=0), pt(1, speed=200)], 1)['harsh_acceleration'], 0)

    def test_one_manoeuvre_is_one_event(self):
        r = driving_insights([pt(0, speed=60), pt(1, speed=48), pt(2, speed=36), pt(3, speed=24)], 1)
        self.assertEqual(r['harsh_braking'], 1)

    def test_speeding_run_is_one_event_with_its_peak(self):
        r = driving_insights([pt(0, speed=90), pt(5, speed=105), pt(10, speed=112), pt(15, speed=95)], 1)
        self.assertEqual(r['speeding'], 1)
        ev = r['events'][0]
        self.assertEqual(ev['speed_kmh'], 112.0)
        self.assertEqual(ev['duration_seconds'], 5)

    def test_idle_needs_two_minutes(self):
        short = driving_insights([pt(0), pt(60), pt(90, 0.302)], 1)
        self.assertEqual(short['idle_seconds'], 0)
        long = driving_insights([pt(0), pt(100), pt(200), pt(260, 0.302)], 1)
        self.assertEqual((long['idle_stops'], long['idle_seconds']), (1, 200))

    def test_score_drops_with_events_and_is_none_for_tiny_trips(self):
        clean = driving_insights([pt(0, speed=0), pt(10, speed=20)], 5)
        self.assertEqual(clean['score'], 100)
        bad = driving_insights([pt(0, speed=0), pt(2, speed=36), pt(4, speed=0)], 5)
        self.assertLess(bad['score'], 100)
        self.assertIsNone(driving_insights([pt(0), pt(5)], 0.05)['score'])
        self.assertIsNone(driving_insights([pt(0)], None)['score'])
