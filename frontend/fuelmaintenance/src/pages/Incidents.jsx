import { useEffect, useMemo, useRef, useState } from 'react'
import { Circle, CircleMarker, MapContainer, Popup, TileLayer, Tooltip, useMap } from 'react-leaflet'
import 'leaflet/dist/leaflet.css'
import { fetchIncidentStats, PERIODS } from '../api/incidents'
import './Billing.css'
import './Incidents.css'

const KIND_COLORS = {
  accident: '#e5484d', police: '#3b82f6', roadblock: '#7c3aed', traffic: '#f59e0b',
  pothole: '#a16207', flood: '#0ea5e9', breakdown: '#64748b', hazard: '#ec4899',
  theft: '#be123c', robbery: '#9f1239', unsafe: '#b91c1c', suspicious: '#c2410c',
}
const STATUS_LABEL = { active: 'Active', resolved: 'Cleared', hidden: 'Hidden' }
const KAMPALA = [0.3476, 32.5825]
const when = (iso) => (iso ? new Date(iso).toLocaleString() : '—')

function Fit({ points, focus }) {
  const map = useMap()
  const fitted = useRef('')
  useEffect(() => {
    const key = points.map((p) => p.id).join(',')
    if (key === fitted.current || points.length === 0) return
    fitted.current = key
    const bounds = points.map((p) => [p.latitude, p.longitude])
    map.fitBounds(bounds, { padding: [30, 30], maxZoom: 15 })
  }, [points, map])
  useEffect(() => {
    if (focus) map.flyTo([focus.latitude, focus.longitude], 15, { duration: 0.6 })
  }, [focus, map])
  return null
}

export default function Incidents({ onBack }) {
  const [period, setPeriod] = useState('month')
  const [kinds, setKinds] = useState([])
  const [statuses, setStatuses] = useState([])
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(true)
  const [focus, setFocus] = useState(null)
  const [showPoints, setShowPoints] = useState(true)

  useEffect(() => {
    let live = true
    setLoading(true)
    setError('')
    fetchIncidentStats({ period, kinds, statuses })
      .then((body) => { if (live) setData(body) })
      .catch((err) => { if (live) setError(err.message) })
      .finally(() => { if (live) setLoading(false) })
    return () => { live = false }
  }, [period, kinds, statuses])

  const toggle = (list, setList, value) =>
    setList(list.includes(value) ? list.filter((v) => v !== value) : [...list, value])

  const kindLabels = useMemo(() => Object.fromEntries((data?.kinds ?? []).map((k) => [k.value, k.label])), [data])
  const maxKind = Math.max(1, ...Object.values(data?.by_kind ?? {}))
  const maxDay = Math.max(1, ...(data?.daily ?? []).map((d) => d.count))
  const points = data?.points ?? []
  const hotspots = data?.hotspots ?? []

  return (
    <div className="billing incidents">
      <div className="bill-head">
        {onBack ? <button type="button" className="denied-button" onClick={onBack}>← Back</button> : null}
        <h2>Incident history</h2>
      </div>
      <p className="bill-muted">Every road report ever submitted is kept, including cleared and hidden ones. Pick a window to see where trouble repeats.</p>

      <div className="inc-controls" role="group" aria-label="Period">
        {PERIODS.map(([value, label]) => (
          <button key={value} type="button" className={`inc-chip${period === value ? ' is-on' : ''}`} onClick={() => setPeriod(value)}>{label}</button>
        ))}
      </div>
      <div className="inc-controls" role="group" aria-label="Kinds">
        {(data?.kinds ?? []).map((k) => (
          <button key={k.value} type="button" className={`inc-chip${kinds.includes(k.value) ? ' is-on' : ''}`} onClick={() => toggle(kinds, setKinds, k.value)}>
            <span className="inc-dot" style={{ background: KIND_COLORS[k.value] }} />{k.label}
          </button>
        ))}
        {Object.entries(STATUS_LABEL).map(([value, label]) => (
          <button key={value} type="button" className={`inc-chip inc-chip--status${statuses.includes(value) ? ' is-on' : ''}`} onClick={() => toggle(statuses, setStatuses, value)}>{label}</button>
        ))}
      </div>

      {error ? <p className="bill-error" role="alert">{error}</p> : null}

      <div className="inc-tiles">
        <div className="bill-card"><div className="bill-kicker">Incidents</div><strong className="inc-big">{loading ? '…' : data?.total ?? 0}</strong></div>
        <div className="bill-card"><div className="bill-kicker">Areas with repeats</div><strong className="inc-big">{loading ? '…' : data?.repeat_areas ?? 0}</strong><small className="bill-muted">2+ reports within ~1 km</small></div>
        <div className="bill-card"><div className="bill-kicker">Live right now</div><strong className="inc-big">{loading ? '…' : points.filter((p) => p.live).length}</strong></div>
      </div>

      <section className="bill-card">
        <div className="bill-current">
          <h3>Map</h3>
          <label className="super-admin-check"><input type="checkbox" checked={showPoints} onChange={(e) => setShowPoints(e.target.checked)} /><span>Show individual reports</span></label>
        </div>
        <div className="inc-map" data-testid="incident-map">
          <MapContainer center={KAMPALA} zoom={11} scrollWheelZoom style={{ height: '100%', width: '100%' }}>
            <TileLayer attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors' url="/osm-tiles/{z}/{x}/{y}.png" />
            <Fit points={points} focus={focus} />
            {hotspots.filter((h) => h.repeat).map((h, i) => (
              <Circle key={`h${i}`} center={[h.latitude, h.longitude]} radius={Math.min(900, 250 + h.count * 60)} pathOptions={{ color: '#e5484d', weight: 1, fillOpacity: 0.12 }} />
            ))}
            {showPoints ? points.map((p) => (
              <CircleMarker key={p.id} center={[p.latitude, p.longitude]} radius={p.live ? 8 : 6}
                pathOptions={{ color: KIND_COLORS[p.kind] ?? '#444', fillColor: KIND_COLORS[p.kind] ?? '#444', fillOpacity: p.live ? 0.9 : 0.45, weight: p.live ? 2 : 1 }}>
                <Tooltip>{kindLabels[p.kind] ?? p.kind} · {STATUS_LABEL[p.status] ?? p.status}</Tooltip>
                <Popup>
                  <strong>{kindLabels[p.kind] ?? p.kind}</strong>{p.live ? ' (live)' : ''}<br />
                  {STATUS_LABEL[p.status] ?? p.status} · {when(p.created_at)}<br />
                  {p.note || <em>No note</em>}<br />
                  👍 {p.confirm_count} · ✔ cleared {p.clear_count}
                </Popup>
              </CircleMarker>
            )) : null}
          </MapContainer>
        </div>
        {data?.truncated ? <p className="bill-muted">Showing the newest 2,000 reports on the map; the totals above count all of them.</p> : null}
      </section>

      <section className="bill-card">
        <h3>Hotspots</h3>
        {hotspots.length === 0 ? <p className="bill-muted">{loading ? 'Loading…' : 'No incidents in this window.'}</p> : (
          <div className="inc-table" role="table">
            {hotspots.map((h, i) => (
              <button type="button" key={i} className="inc-row" onClick={() => setFocus({ ...h, t: Date.now() })}>
                <span className={`inc-count${h.repeat ? ' is-repeat' : ''}`}>{h.count}</span>
                <span className="inc-where">
                  <strong>{h.near ? `Near ${h.near}` : `${h.latitude.toFixed(4)}, ${h.longitude.toFixed(4)}`}</strong>
                  <small className="bill-muted">
                    {Object.entries(h.by_kind).map(([k, n]) => `${n} ${kindLabels[k] ?? k}`).join(' · ')}
                    {' — last '}{when(h.last_at)}{h.live_now ? ` · ${h.live_now} live` : ''}
                  </small>
                </span>
              </button>
            ))}
          </div>
        )}
      </section>

      <section className="bill-card">
        <h3>By type</h3>
        {Object.entries(data?.by_kind ?? {}).sort((a, b) => b[1] - a[1]).map(([k, n]) => (
          <div className="inc-bar" key={k}>
            <span>{kindLabels[k] ?? k}</span>
            <div><i style={{ width: `${(n / maxKind) * 100}%`, background: KIND_COLORS[k] }} /></div>
            <b>{n}</b>
          </div>
        ))}
        <h3 style={{ marginTop: 18 }}>Per day</h3>
        <div className="inc-spark" aria-label="Incidents per day">
          {(data?.daily ?? []).map((d) => <i key={d.day} title={`${d.day}: ${d.count}`} style={{ height: `${(d.count / maxDay) * 100}%` }} />)}
        </div>
      </section>
    </div>
  )
}
