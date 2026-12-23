import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { CircleMarker, MapContainer, Marker, Polyline, TileLayer, useMap } from 'react-leaflet'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import { getTripTrack } from '../../api/trips'
import './TripReplay.css'

const SPEEDS = [1, 5, 10, 30, 60]
const ROW_H = 30
const VIEW_ROWS = 8
const STEP_MS = 10000

const markerIcon = L.divIcon({ className: 'tr-marker-wrap', html: '<span class="tr-marker"></span>', iconSize: [22, 22], iconAnchor: [11, 11] })
const endIcon = (cls, text) => L.divIcon({ className: 'tr-pin-wrap', html: `<span class="tr-pin ${cls}">${text}</span>`, iconSize: [48, 20], iconAnchor: [24, 10] })
const startPin = endIcon('start', 'START')
const finishPin = endIcon('end', 'END')

const pad = (n) => String(n).padStart(2, '0')
const clock = (ms) => { const d = new Date(ms); return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}` }
const dateOf = (ms) => new Date(ms).toLocaleDateString('en-UG', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' })
const hms = (s) => { const t = Math.max(0, Math.round(s)); return t >= 3600 ? `${Math.floor(t / 3600)}h ${pad(Math.floor((t % 3600) / 60))}m ${pad(t % 60)}s` : `${Math.floor(t / 60)}m ${pad(t % 60)}s` }
const kmh = (v) => (v === null || v === undefined || !Number.isFinite(Number(v)) ? '—' : `${Number(v).toFixed(1)} km/h`)

/** Index of the last point at or before time `t` (ms). */
function indexAt(times, t) {
  let lo = 0
  let hi = times.length - 1
  while (lo < hi) {
    const mid = (lo + hi + 1) >> 1
    if (times[mid] <= t) lo = mid
    else hi = mid - 1
  }
  return lo
}

function FitAndFollow({ bounds, position, follow }) {
  const map = useMap()
  useEffect(() => { if (bounds.length > 1) map.fitBounds(bounds, { padding: [30, 30] }) }, [bounds, map])
  useEffect(() => {
    if (follow && position && !map.getBounds().pad(-0.2).contains(position)) map.panTo(position, { animate: true })
  }, [position, follow, map])
  return null
}

const EVENT_LABEL = { harsh_braking: 'Harsh braking', harsh_acceleration: 'Harsh acceleration', speeding: 'Speeding', idle: 'Idling' }

function Stat({ label, value, sub }) {
  return <div className="tr-stat"><span>{label}</span><strong>{value}</strong>{sub && <small>{sub}</small>}</div>
}

/** Replay of a recorded trip: stats, the trail on a map, play / pause / forward / back, and every point. */
export default function TripReplay({ trip, onClose, preloaded = null }) {
  const [data, setData] = useState(preloaded)
  const [error, setError] = useState(null)
  const [now, setNow] = useState(0) // ms since the first point
  const [dir, setDir] = useState(0) // 1 forward, -1 backward, 0 paused
  const [speed, setSpeed] = useState(10)
  const [follow, setFollow] = useState(true)
  const [scroll, setScroll] = useState(0)
  const rowsRef = useRef(null)

  useEffect(() => {
    if (preloaded) return undefined
    let cancelled = false
    getTripTrack(trip.id).then((d) => { if (!cancelled) setData(d) }).catch((e) => { if (!cancelled) setError(e.message) })
    return () => { cancelled = true }
  }, [trip.id, preloaded])

  const points = useMemo(() => (data?.points ?? []).map((p) => ({ ...p, t: new Date(p.timestamp).getTime() })), [data])
  const t0 = points[0]?.t ?? 0
  const rel = useMemo(() => points.map((p) => p.t - t0), [points, t0])
  const total = rel.length ? rel[rel.length - 1] : 0
  const path = useMemo(() => points.map((p) => [p.latitude, p.longitude]), [points])

  // Animation: advance the replay clock by real elapsed time x speed.
  useEffect(() => {
    if (dir === 0 || total === 0) return undefined
    let raf
    let last = performance.now()
    const tick = (time) => {
      const dt = time - last
      last = time
      setNow((current) => {
        const next = current + dir * dt * speed
        if (next >= total) { setDir(0); return total }
        if (next <= 0) { setDir(0); return 0 }
        return next
      })
      raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(raf)
  }, [dir, speed, total])

  const idx = points.length ? indexAt(rel, now) : 0
  const here = useMemo(() => {
    if (!points.length) return null
    const a = points[idx]
    const b = points[Math.min(idx + 1, points.length - 1)]
    const span = rel[Math.min(idx + 1, points.length - 1)] - rel[idx]
    const f = span > 0 ? Math.min(1, Math.max(0, (now - rel[idx]) / span)) : 0
    return [a.latitude + (b.latitude - a.latitude) * f, a.longitude + (b.longitude - a.longitude) * f]
  }, [points, rel, idx, now])
  const walked = useMemo(() => (points.length ? [...path.slice(0, idx + 1), here] : []), [path, idx, here, points.length])

  const seek = useCallback((ms) => setNow(Math.min(total, Math.max(0, ms))), [total])
  const jumpToRow = useCallback((i) => { setDir(0); seek(rel[i]) }, [rel, seek])

  // Keep the current point inside the table's window while playing.
  useEffect(() => {
    const box = rowsRef.current
    if (!box || dir === 0) return
    box.scrollTop = Math.max(0, idx * ROW_H - ROW_H * 3)
  }, [idx, dir])

  const stats = data?.stats
  const insights = data?.insights
  const events = insights?.events || []
  const fuel = data?.fuel
  const first = Math.max(0, Math.floor(scroll / ROW_H) - 2)
  const visible = points.slice(first, first + VIEW_ROWS + 6)

  if (error) return <div className="tr-panel"><p className="tr-error" role="alert">{error}</p><button type="button" onClick={onClose}>Close</button></div>
  if (!data) return <div className="tr-panel"><p className="tr-muted">Loading trail…</p></div>

  return (
    <div className="tr-panel" role="region" aria-label="Trip replay">
      <header className="tr-head">
        <div><strong>{trip.start_location ? `${trip.start_location} → ${trip.destination || '—'}` : 'Shared trip'}</strong>
          {stats?.started_at && <small>{dateOf(new Date(stats.started_at).getTime())}</small>}</div>
        {onClose && <button type="button" className="tr-close" onClick={onClose} aria-label="Close replay">✕</button>}
      </header>

      {points.length < 2 ? (
        <p className="tr-muted">No trail was saved for this trip, so there is nothing to replay. Trips recorded with GPS keep their full trail.</p>
      ) : (
        <>
          <div className="tr-stats">
            <Stat label="DATE" value={dateOf(points[0].t)} />
            <Stat label="STARTED" value={clock(points[0].t)} />
            <Stat label="ENDED" value={clock(points[points.length - 1].t)} />
            <Stat label="DURATION" value={hms(stats.duration_seconds)} />
            <Stat label="DISTANCE" value={`${stats.distance_km.toFixed(2)} km`} />
            <Stat label="AVG SPEED" value={kmh(stats.avg_speed_kmh)} sub="whole trip" />
            <Stat label="MOVING SPEED" value={kmh(stats.moving_speed_kmh)} sub="while driving" />
            <Stat label="TOP SPEED" value={kmh(stats.max_speed_kmh)} />
            <Stat label="STOPPED" value={hms(stats.stopped_seconds)} />
            <Stat label="POINTS" value={stats.point_count} />
          </div>

          {fuel && fuel.liters !== null && (
            <div className="tr-fuel" aria-label="Fuel efficiency">
              <Stat label={fuel.basis === 'estimated' ? 'FUEL (ESTIMATED)' : 'FUEL USED'} value={`${fuel.liters.toFixed(1)} L`} sub={fuel.basis === 'estimated' ? `from this vehicle's ${fuel.baseline_source === 'refills' ? 'refills' : 'past trips'}` : 'recorded'} />
              <Stat label="EFFICIENCY" value={`${fuel.l_per_100km.toFixed(1)} L/100 km`} sub={fuel.km_per_l ? `${fuel.km_per_l.toFixed(1)} km/L` : undefined} />
              {fuel.cost !== null && <Stat label="FUEL COST" value={`UGX ${Math.round(fuel.cost).toLocaleString('en-UG')}`} />}
              {fuel.vs_baseline_percent !== null && (
                <Stat label="VS USUAL" value={`${fuel.vs_baseline_percent > 0 ? '+' : ''}${fuel.vs_baseline_percent}%`} sub={`usual ${fuel.baseline_l_per_100km} L/100 km`} />
              )}
            </div>
          )}

          {insights && (
            <div className="tr-insights" aria-label="Driving insights">
              <div className="tr-insight-head">
                <Stat label="DRIVING SCORE" value={insights.score === null ? '—' : `${insights.score}/100`} />
                <Stat label="HARSH BRAKING" value={insights.harsh_braking} />
                <Stat label="HARSH ACCEL." value={insights.harsh_acceleration} />
                <Stat label="SPEEDING" value={insights.speeding} />
                <Stat label="IDLING" value={hms(insights.idle_seconds)} sub={`${insights.idle_stops} stop${insights.idle_stops === 1 ? '' : 's'}`} />
              </div>
              {events.length > 0 && (
                <ul className="tr-events">
                  {events.map((e, i) => (
                    <li key={i}>
                      <button type="button" onClick={() => { setDir(0); seek(e.offset_seconds * 1000) }}>
                        <b>{EVENT_LABEL[e.type] || e.type}</b>
                        <span>{clock(new Date(e.timestamp).getTime())}</span>
                        <span>{e.type === 'idle' ? hms(e.duration_seconds) : e.type === 'speeding' ? `${e.speed_kmh} km/h` : `${Math.abs(e.value).toFixed(1)} m/s²`}</span>
                      </button>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          )}

          <div className="tr-map">
            <MapContainer center={path[0]} zoom={14} minZoom={3} maxZoom={19} style={{ height: '100%', width: '100%' }}>
              <TileLayer attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors' url="/osm-tiles/{z}/{x}/{y}.png" />
              <FitAndFollow bounds={path} position={here} follow={follow && dir !== 0} />
              <Polyline positions={path} pathOptions={{ color: '#94a3b8', weight: 5, opacity: 0.7 }} />
              <Polyline positions={walked} pathOptions={{ color: '#0ea5c4', weight: 5 }} />
              {events.filter((e) => e.type !== 'idle').map((e, i) => (
                <CircleMarker key={i} center={[e.latitude, e.longitude]} radius={6}
                  pathOptions={{ color: e.type === 'speeding' ? '#dc2626' : e.type === 'harsh_braking' ? '#ea580c' : '#ca8a04', fillOpacity: 0.85 }} />
              ))}
              <Marker position={path[0]} icon={startPin} interactive={false} />
              <Marker position={path[path.length - 1]} icon={finishPin} interactive={false} />
              {here && <Marker position={here} icon={markerIcon} zIndexOffset={1000} interactive={false} />}
            </MapContainer>
          </div>

          <div className="tr-controls">
            <button type="button" onClick={() => { setDir(0); seek(0) }} aria-label="Go to start" title="Start">⏮</button>
            <button type="button" onClick={() => seek(now - STEP_MS)} aria-label="Back 10 seconds" title="Back 10 s">−10s</button>
            <button type="button" className={dir === -1 ? 'on' : ''} onClick={() => setDir(dir === -1 ? 0 : -1)} aria-label="Play backwards" title="Play backwards">◀</button>
            <button type="button" className={dir === 0 ? 'on' : ''} onClick={() => setDir(0)} aria-label="Pause" title="Pause">⏸</button>
            <button type="button" className={dir === 1 ? 'on' : ''} onClick={() => { if (now >= total) setNow(0); setDir(dir === 1 ? 0 : 1) }} aria-label="Play" title="Play">▶</button>
            <button type="button" onClick={() => seek(now + STEP_MS)} aria-label="Forward 10 seconds" title="Forward 10 s">+10s</button>
            <button type="button" onClick={() => { setDir(0); seek(total) }} aria-label="Go to end" title="End">⏭</button>
            <label className="tr-speed">Speed
              <select value={speed} onChange={(e) => setSpeed(Number(e.target.value))}>{SPEEDS.map((s) => <option key={s} value={s}>{s}×</option>)}</select>
            </label>
            <label className="tr-follow"><input type="checkbox" checked={follow} onChange={(e) => setFollow(e.target.checked)} /> Follow</label>
          </div>

          <div className="tr-scrub">
            <input type="range" min={0} max={Math.max(1, Math.round(total))} step={100} value={Math.round(now)} aria-label="Trip position"
              onChange={(e) => { setDir(0); seek(Number(e.target.value)) }} />
            <div className="tr-now" role="status">
              <span>{clock(points[idx].t)}</span>
              <span>{kmh(points[idx].speed_kmh)}</span>
              <span>{points[idx].latitude.toFixed(5)}, {points[idx].longitude.toFixed(5)}</span>
              <span>{hms(now / 1000)} / {hms(total / 1000)}</span>
            </div>
          </div>

          <div className="tr-table" ref={rowsRef} onScroll={(e) => setScroll(e.currentTarget.scrollTop)} style={{ height: ROW_H * VIEW_ROWS }}>
            <div className="tr-thead"><span>#</span><span>Time</span><span>Speed</span><span>Latitude</span><span>Longitude</span></div>
            <div style={{ height: points.length * ROW_H, position: 'relative' }}>
              {visible.map((p, k) => {
                const i = first + k
                return (
                  <button key={i} type="button" className={`tr-row${i === idx ? ' current' : ''}`} style={{ top: i * ROW_H, height: ROW_H }} onClick={() => jumpToRow(i)}>
                    <span>{i + 1}</span><span>{clock(p.t)}</span><span>{kmh(p.speed_kmh)}</span><span>{p.latitude.toFixed(6)}</span><span>{p.longitude.toFixed(6)}</span>
                  </button>
                )
              })}
            </div>
          </div>
        </>
      )}
    </div>
  )
}
