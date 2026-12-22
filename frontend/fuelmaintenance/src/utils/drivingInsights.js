// Driving insights for live use (an in-progress trip, a live tracker). Same rules and thresholds as
// backend/trips/insights.py, which is what saved trips show; keep the two in step.
export const HARSH_ACCEL_MS2 = 2.8
export const HARSH_BRAKE_MS2 = -3.0
export const MAX_PLAUSIBLE_MS2 = 10
export const SPEEDING_KMH = 100
export const IDLE_MIN_SECONDS = 120
const MIN_DT = 0.5
const MAX_DT = 10
const MERGE_WITHIN_S = 3
const STOPPED_KMH = 2

const toMs = (v) => (typeof v === 'number' ? v : new Date(v).getTime())

function haversineM(lat1, lng1, lat2, lng2) {
  const r = Math.PI / 180
  const a = Math.sin(((lat2 - lat1) * r) / 2) ** 2
    + Math.cos(lat1 * r) * Math.cos(lat2 * r) * Math.sin(((lng2 - lng1) * r) / 2) ** 2
  return 2 * 6371000 * Math.asin(Math.sqrt(a))
}

// points: [{ latitude, longitude, timestamp | observed_at, speed_kmh? }] oldest first.
export function drivingInsights(raw, distanceKm = null) {
  const pts = (raw || []).map((p) => ({
    lat: Number(p.latitude), lng: Number(p.longitude), t: toMs(p.timestamp ?? p.observed_at),
    v: p.speed_kmh === null || p.speed_kmh === undefined ? null : Number(p.speed_kmh),
  })).filter((p) => Number.isFinite(p.lat) && Number.isFinite(p.lng) && Number.isFinite(p.t))
  const result = { events: [], harsh_braking: 0, harsh_acceleration: 0, speeding: 0, idle_seconds: 0, idle_stops: 0, score: null }
  if (pts.length < 2) return result
  const start = pts[0].t
  const ev = (type, p, extra) => ({ type, timestamp: p.t, offset_seconds: Math.round((p.t - start) / 100) / 10, latitude: p.lat, longitude: p.lng, ...extra })

  const speeds = pts.map((p, i) => {
    if (p.v !== null) return p.v
    if (i === 0) return 0
    const a = pts[i - 1]
    const dt = (p.t - a.t) / 1000
    return dt > 0 ? (haversineM(a.lat, a.lng, p.lat, p.lng) / dt) * 3.6 : null
  })

  const events = []
  for (let i = 1; i < pts.length; i++) {
    const v1 = speeds[i - 1]; const v2 = speeds[i]
    const dt = (pts[i].t - pts[i - 1].t) / 1000
    if (v1 === null || v2 === null || dt < MIN_DT || dt > MAX_DT) continue
    const a = (v2 - v1) / 3.6 / dt
    if (Math.abs(a) > MAX_PLAUSIBLE_MS2) continue
    const type = a >= HARSH_ACCEL_MS2 ? 'harsh_acceleration' : a <= HARSH_BRAKE_MS2 ? 'harsh_braking' : null
    if (!type) continue
    const e = ev(type, pts[i], { value: Math.round(a * 100) / 100, speed_kmh: Math.round(v2 * 10) / 10 })
    let last = null
    for (let k = events.length - 1; k >= 0; k--) if (events[k].type === type) { last = k; break }
    if (last !== null && (e.timestamp - events[last].timestamp) / 1000 <= MERGE_WITHIN_S) {
      if (Math.abs(e.value) > Math.abs(events[last].value)) events[last] = e
      continue
    }
    events.push(e)
  }

  let run = null
  const closeRun = () => {
    if (!run) return
    events.push(ev('speeding', run.at, { speed_kmh: Math.round(run.max * 10) / 10, limit_kmh: SPEEDING_KMH, duration_seconds: Math.floor((run.last.t - run.first.t) / 1000) }))
    run = null
  }
  pts.forEach((p, i) => {
    const v = speeds[i]
    if (v !== null && v > SPEEDING_KMH) {
      if (!run) run = { first: p, last: p, at: p, max: v }
      else { run.last = p; if (v > run.max) { run.max = v; run.at = p } }
    } else closeRun()
  })
  closeRun()

  let idleTotal = 0; let idleStops = 0; let firstI = null
  const close = (endI) => {
    const secs = (pts[endI].t - pts[firstI].t) / 1000
    if (secs >= IDLE_MIN_SECONDS) { idleTotal += secs; idleStops += 1; events.push(ev('idle', pts[firstI], { duration_seconds: Math.floor(secs) })) }
  }
  for (let i = 1; i < pts.length; i++) {
    const a = pts[i - 1]; const b = pts[i]
    const dt = (b.t - a.t) / 1000
    const kmh = dt > 0 ? (haversineM(a.lat, a.lng, b.lat, b.lng) / dt) * 3.6 : 0
    if (kmh < STOPPED_KMH) { if (firstI === null) firstI = i - 1 } else if (firstI !== null) { close(i - 1); firstI = null }
  }
  if (firstI !== null) close(pts.length - 1)

  events.sort((a, b) => a.timestamp - b.timestamp)
  const count = (t) => events.filter((e) => e.type === t).length
  Object.assign(result, {
    events, harsh_braking: count('harsh_braking'), harsh_acceleration: count('harsh_acceleration'),
    speeding: count('speeding'), idle_seconds: Math.floor(idleTotal), idle_stops: idleStops,
  })
  if (distanceKm !== null && distanceKm >= 0.2) {
    const weighted = 3 * result.harsh_braking + 2 * result.harsh_acceleration + 2 * result.speeding
    result.score = Math.max(0, Math.round(100 - 10 * (weighted / Math.max(distanceKm / 10, 1))))
  }
  return result
}

export function pathDistanceKm(raw) {
  let m = 0
  for (let i = 1; i < (raw || []).length; i++) m += haversineM(Number(raw[i - 1].latitude), Number(raw[i - 1].longitude), Number(raw[i].latitude), Number(raw[i].longitude))
  return m / 1000
}
