import { fmtSpeed, useUnits } from '../utils/units'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { MapContainer, Marker, Polyline, Popup, TileLayer, useMap } from 'react-leaflet'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import InsightsSummary from '../components/ui/InsightsSummary'
import { drivingInsights, pathDistanceKm } from '../utils/drivingInsights'
import { fleetPositions, listTrackers, registerTracker, revokeTracker, trackerHistory, updateTracker } from '../api/trackers'
import './Tracking.css'

const KAMPALA = [0.3476, 32.5825]
const POLL_MS = 15000
const STATE_COLOR = { moving: '#16a34a', idle: '#d97706', offline: '#64748b' }
const STATE_LABEL = { moving: 'Moving', idle: 'Idle', offline: 'Offline' }
const RANGES = [{ id: 1, label: '1 h' }, { id: 6, label: '6 h' }, { id: 24, label: '24 h' }]

const pinIcon = (state) => L.divIcon({
  className: 'tk-pin-wrap',
  html: `<span class="tk-pin" style="background:${STATE_COLOR[state] ?? STATE_COLOR.offline}"></span>`,
  iconSize: [22, 22],
  iconAnchor: [11, 11],
})

function ago(iso) {
  if (!iso) return 'never'
  const s = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 1000))
  if (s < 60) return 'just now'
  if (s < 3600) return `${Math.round(s / 60)} min ago`
  if (s < 86400) return `${Math.round(s / 3600)} h ago`
  return `${Math.round(s / 86400)} d ago`
}

function FlyTo({ target }) {
  const map = useMap()
  useEffect(() => { if (target) map.flyTo([target.lat, target.lng], Math.max(map.getZoom(), 15), { duration: 0.6 }) }, [target, map])
  return null
}

function FitTrail({ points }) {
  const map = useMap()
  useEffect(() => { if (points.length > 1) map.fitBounds(points, { padding: [40, 40] }) }, [points, map])
  return null
}

function AddTracker({ vehicles, onCreated, onCancel }) {
  const [form, setForm] = useState({ name: '', identifier: '', protocol: '', vehicle: '' })
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const set = (k) => (e) => setForm((f) => ({ ...f, [k]: e.target.value }))

  async function submit(e) {
    e.preventDefault()
    setBusy(true); setError(null)
    try {
      onCreated(await registerTracker({ ...form, vehicle: form.vehicle || null }))
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="tk-form" onSubmit={submit}>
      <h3>Add a tracker</h3>
      <label>Name<input value={form.name} onChange={set('name')} placeholder="Hilux tracker" required maxLength={100} /></label>
      <label>IMEI or serial number<input value={form.identifier} onChange={set('identifier')} placeholder="356307042441013" required minLength={4} maxLength={64} /></label>
      <label>Vehicle
        <select value={form.vehicle} onChange={set('vehicle')} required>
          <option value="" disabled>Choose a vehicle</option>
          {vehicles.map((v) => <option key={v.id} value={v.id}>{v.name}{v.license_plate ? ` · ${v.license_plate}` : ''}</option>)}
        </select>
      </label>
      <label>Model or protocol (optional)<input value={form.protocol} onChange={set('protocol')} placeholder="gt06, teltonika, osmand…" maxLength={30} /></label>
      {error && <p className="tk-error" role="alert">{error}</p>}
      <div className="tk-actions">
        <button type="submit" disabled={busy}>{busy ? 'Saving…' : 'Add tracker'}</button>
        <button type="button" className="tk-ghost" onClick={onCancel}>Cancel</button>
      </div>
    </form>
  )
}

function TokenCard({ created, onDone }) {
  const origin = typeof window !== 'undefined' ? window.location.origin : ''
  const url = `${origin}/api/v1/trackers/osmand/?id=${created.tracker.identifier}&token=${created.token}&lat={lat}&lon={lon}&timestamp={time}&speed={speed}&bearing={bearing}`
  const [copied, setCopied] = useState(false)
  async function copy() {
    try { await navigator.clipboard.writeText(created.token); setCopied(true) } catch { /* clipboard unavailable */ }
  }
  return (
    <div className="tk-token" role="status">
      <h3>Tracker added</h3>
      <p>Copy this key now. It is shown <strong>once</strong>. You only need it for trackers that call the API themselves (HTTP/OsmAnd or custom firmware); trackers connected through the gateway are matched by their IMEI.</p>
      <code>{created.token}</code>
      <div className="tk-actions">
        <button type="button" onClick={copy}>{copied ? 'Copied' : 'Copy key'}</button>
        <button type="button" className="tk-ghost" onClick={onDone}>Done</button>
      </div>
      <details><summary>OsmAnd / HTTP address</summary><code>{url}</code></details>
    </div>
  )
}

export default function Tracking({ vehicles = [], access, onBack }) {
  useUnits()
  const canManage = Boolean(access?.can('telemetry.manage'))
  const [trackers, setTrackers] = useState([])
  const [fleet, setFleet] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [adding, setAdding] = useState(false)
  const [created, setCreated] = useState(null)
  const [focus, setFocus] = useState(null)
  const [trail, setTrail] = useState({ vehicle: null, points: [], hours: 1, insights: null })
  const [trailNote, setTrailNote] = useState(null)
  const [busyId, setBusyId] = useState(null)
  const trailRequest = useRef(0)
  const trailRef = useRef(trail)
  useEffect(() => { trailRef.current = trail }, [trail])

  const load = useCallback(async (signal) => {
    try {
      const [all, live] = await Promise.all([listTrackers(signal), fleetPositions(signal)])
      setTrackers(all); setFleet(live); setError(null)
    } catch (err) {
      if (err.name !== 'AbortError') setError(err.message)
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    const controller = new AbortController()
    load(controller.signal)
    const timer = setInterval(() => { if (!document.hidden) load(controller.signal) }, POLL_MS)
    return () => { clearInterval(timer); controller.abort() }
  }, [load])

  // While a route is shown, refresh it (and its insights) whenever the live positions refresh.
  useEffect(() => {
    const cur = trailRef.current
    if (cur.vehicle) showTrail({ vehicle: cur.vehicle }, cur.hours, true)
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [fleet])

  const liveById = useMemo(() => Object.fromEntries(fleet.map((t) => [t.id, t])), [fleet])
  const rows = trackers.map((t) => liveById[t.id] ?? t)

  async function showTrail(tracker, hours, quiet = false) {
    if (!tracker.vehicle) return
    const mine = ++trailRequest.current
    if (!quiet) setTrailNote('Loading route…')
    try {
      const to = new Date()
      const from = new Date(to.getTime() - hours * 3600 * 1000)
      const data = await trackerHistory(tracker.vehicle, from.toISOString(), to.toISOString())
      if (mine !== trailRequest.current) return
      setTrail({
        vehicle: tracker.vehicle, hours,
        points: data.positions.map((p) => [p.latitude, p.longitude]),
        insights: drivingInsights(data.positions, pathDistanceKm(data.positions)),
      })
      setTrailNote(data.count === 0 ? `No movement recorded in the last ${hours} h.` : data.truncated ? 'Showing the first part of a long route.' : null)
    } catch (err) {
      if (mine === trailRequest.current) setTrailNote(err.message)
    }
  }

  async function assign(tracker, vehicle) {
    setBusyId(tracker.id)
    try {
      await updateTracker(tracker.id, { vehicle: vehicle || null })
      await load()
    } catch (err) { setError(err.message) } finally { setBusyId(null) }
  }

  async function revoke(tracker) {
    if (!window.confirm(`Remove ${tracker.name}? It will stop reporting here.`)) return
    setBusyId(tracker.id)
    try { await revokeTracker(tracker.id); await load() } catch (err) { setError(err.message) } finally { setBusyId(null) }
  }

  const located = rows.filter((t) => t.last)

  return (
    <section className="tk-page">
      <header className="tk-head">
        <button type="button" className="tk-back" onClick={onBack} aria-label="Back to overview">←</button>
        <div><p className="tk-eyebrow">REMOTE MONITORING</p><h2>Vehicle tracking</h2></div>
        {canManage && !adding && !created && <button type="button" className="tk-add" onClick={() => setAdding(true)}>+ ADD TRACKER</button>}
      </header>

      {error && <p className="tk-error" role="alert">{error}</p>}
      {created && <TokenCard created={created} onDone={() => { setCreated(null); load() }} />}
      {adding && <AddTracker vehicles={vehicles} onCancel={() => setAdding(false)} onCreated={(c) => { setAdding(false); setCreated(c) }} />}

      <div className="tk-body">
        <div className="tk-map">
          <MapContainer center={KAMPALA} zoom={12} minZoom={3} maxZoom={19} style={{ height: '100%', width: '100%' }}>
            <TileLayer attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors' url="/osm-tiles/{z}/{x}/{y}.png" />
            <FlyTo target={focus} />
            <FitTrail points={trail.points} />
            {trail.points.length > 1 && <Polyline positions={trail.points} pathOptions={{ color: '#0ea5c4', weight: 4, opacity: 0.8 }} />}
            {located.map((t) => (
              <Marker key={t.id} position={[t.last.latitude, t.last.longitude]} icon={pinIcon(t.state)} title={t.vehicle_name || t.name}>
                <Popup>
                  <strong>{t.vehicle_name || t.name}{t.vehicle_plate ? ` · ${t.vehicle_plate}` : ''}</strong><br />
                  {STATE_LABEL[t.state]}{t.last.speed_kmh != null && t.state === 'moving' ? ` · ${fmtSpeed(t.last.speed_kmh)}` : ''}<br />
                  {t.last.ignition === true ? 'Ignition on' : t.last.ignition === false ? 'Ignition off' : ''}
                  {t.last.battery_v != null ? ` · ${t.last.battery_v.toFixed(1)} V` : ''}<br />
                  Updated {ago(t.last.observed_at)}
                </Popup>
              </Marker>
            ))}
          </MapContainer>
        </div>

        <aside className="tk-list" aria-label="Trackers">
          {loading ? <p className="tk-muted">Loading…</p> : rows.length === 0 ? (
            <p className="tk-muted">No trackers yet.{canManage ? ' Add one to see your vehicles live on the map.' : ' Ask an administrator to add one.'}</p>
          ) : (
            <ul>
              {rows.map((t) => (
                <li key={t.id} className="tk-item">
                  <button type="button" className="tk-item-main" disabled={!t.last} onClick={() => t.last && setFocus({ lat: t.last.latitude, lng: t.last.longitude, at: Date.now() })}>
                    <span className="tk-dot" style={{ background: STATE_COLOR[t.state] }} aria-hidden="true" />
                    <span className="tk-item-text">
                      <strong>{t.vehicle_name || t.name}{t.vehicle_plate ? ` · ${t.vehicle_plate}` : ''}</strong>
                      <small>{STATE_LABEL[t.state]}{t.state === 'moving' && t.last?.speed_kmh != null ? ` · ${fmtSpeed(t.last.speed_kmh)}` : ''} · {t.last ? ago(t.last.observed_at) : 'no signal yet'}</small>
                    </span>
                  </button>
                  {t.vehicle && (
                    <div className="tk-trail" role="group" aria-label={`Route for ${t.vehicle_name}`}>
                      {RANGES.map((r) => <button key={r.id} type="button" onClick={() => showTrail(t, r.id)}>{r.label}</button>)}
                      {trail.vehicle === t.vehicle && <button type="button" className="tk-ghost" onClick={() => { setTrail({ vehicle: null, points: [], hours: 1, insights: null }); setTrailNote(null) }}>Clear</button>}
                    </div>
                  )}
                  {t.vehicle && trail.vehicle === t.vehicle && trail.insights && (
                    <InsightsSummary insights={trail.insights} limit={5} />
                  )}
                  {canManage && (
                    <div className="tk-manage">
                      <select value={t.vehicle ?? ''} disabled={busyId === t.id} onChange={(e) => e.target.value && assign(t, e.target.value)} aria-label={`Vehicle for ${t.name}`}>
                        {!t.vehicle && <option value="" disabled>Choose a vehicle</option>}
                        {vehicles.map((v) => <option key={v.id} value={v.id}>{v.name}{v.license_plate ? ` · ${v.license_plate}` : ''}</option>)}
                      </select>
                      <button type="button" className="tk-ghost tk-danger" disabled={busyId === t.id} onClick={() => revoke(t)}>Remove</button>
                    </div>
                  )}
                </li>
              ))}
            </ul>
          )}
          {trailNote && <p className="tk-muted" role="status">{trailNote}</p>}
        </aside>
      </div>
    </section>
  )
}
