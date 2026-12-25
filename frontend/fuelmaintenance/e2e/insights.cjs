// Parity with backend/trips/test_insights.py: same cases, same expectations.
;(async () => {
  const { drivingInsights } = await import('../src/utils/drivingInsights.js')
  let fails = 0
  const check = (ok, m) => { console.log((ok ? 'PASS ' : 'FAIL ') + m); if (!ok) fails++ }
  const T0 = Date.parse('2026-12-20T08:00:00Z')
  const pt = (s, lat = 0.3, v = null) => ({ latitude: lat, longitude: 32.6, timestamp: T0 + s * 1000, speed_kmh: v })
  let r = drivingInsights([pt(0, 0.3, 0), pt(2, 0.3, 36), pt(10, 0.3, 36), pt(12, 0.3, 0)], 0.5)
  check(r.harsh_acceleration === 1 && r.harsh_braking === 1 && r.events[1].offset_seconds === 12, 'harsh braking + acceleration')
  check(drivingInsights([pt(0, 0.3, 0), pt(5, 0.3, 18), pt(10, 0.3, 36)], 1).events.length === 0, 'gentle driving not flagged')
  check(drivingInsights([pt(0, 0.3, 0), pt(60, 0.3, 90)], 1).harsh_acceleration === 0, 'sparse fixes ignored')
  check(drivingInsights([pt(0, 0.3, 0), pt(1, 0.3, 200)], 1).harsh_acceleration === 0, 'glitch ignored')
  check(drivingInsights([pt(0, 0.3, 60), pt(1, 0.3, 48), pt(2, 0.3, 36), pt(3, 0.3, 24)], 1).harsh_braking === 1, 'one manoeuvre = one event')
  r = drivingInsights([pt(0, 0.3, 90), pt(5, 0.3, 105), pt(10, 0.3, 112), pt(15, 0.3, 95)], 1)
  check(r.speeding === 1 && r.events[0].speed_kmh === 112 && r.events[0].duration_seconds === 5, 'speeding run')
  check(drivingInsights([pt(0), pt(60), pt(90, 0.302)], 1).idle_seconds === 0, 'short stop not idle')
  r = drivingInsights([pt(0), pt(100), pt(200), pt(260, 0.302)], 1)
  check(r.idle_stops === 1 && r.idle_seconds === 200, 'idle 200 s')
  check(drivingInsights([pt(0, 0.3, 0), pt(10, 0.3, 20)], 5).score === 100, 'clean score 100')
  check(drivingInsights([pt(0, 0.3, 0), pt(2, 0.3, 36), pt(4, 0.3, 0)], 5).score < 100, 'bad score < 100')
  check(drivingInsights([pt(0), pt(5)], 0.05).score === null, 'tiny trip has no score')
  process.exit(fails ? 1 : 0)
})()
