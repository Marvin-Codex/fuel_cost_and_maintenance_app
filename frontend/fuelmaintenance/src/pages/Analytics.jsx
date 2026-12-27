import { useEffect, useMemo, useState } from 'react'

import { downloadAnalyticsPdf, fetchAnalyticsReport } from '../api/resources'
import { distanceUnit, getUnits, distanceValue, fmtConsumption, fmtDistance, fmtSpeed, fmtVolume, useUnits } from '../utils/units'
import CostDashboard from './CostDashboard'
import { UpgradeNotice } from '../components/ui/UpgradePrompt'
import './Analytics.css'

const ugx = (value) => (value === null || value === undefined ? '—' : `UGX ${Math.round(Number(value)).toLocaleString('en-UG')}`)
const count = (value) => Number(value ?? 0).toLocaleString('en-UG')

function duration(seconds) {
  const s = Number(seconds)
  if (!Number.isFinite(s) || s <= 0) return '—'
  const h = Math.floor(s / 3600)
  const m = Math.round((s % 3600) / 60)
  return h > 0 ? `${h}h ${String(m).padStart(2, '0')}m` : `${m}m`
}

const isoDay = (date) => {
  const local = new Date(date.getTime() - date.getTimezoneOffset() * 60000)
  return local.toISOString().slice(0, 10)
}

const PRESETS = [
  { id: '7', label: '7 days', range: () => [new Date(Date.now() - 6 * 86400000), new Date()] },
  { id: '30', label: '30 days', range: () => [new Date(Date.now() - 29 * 86400000), new Date()] },
  { id: '90', label: '90 days', range: () => [new Date(Date.now() - 89 * 86400000), new Date()] },
  { id: 'month', label: 'This month', range: () => { const n = new Date(); return [new Date(n.getFullYear(), n.getMonth(), 1), n] } },
  { id: 'year', label: 'This year', range: () => { const n = new Date(); return [new Date(n.getFullYear(), 0, 1), n] } },
  { id: 'all', label: 'All time', range: () => [null, null] },
]

const GROUPS = [
  ['day', 'Day'], ['week', 'Week'], ['month', 'Month'], ['year', 'Year'],
  ['vehicle', 'Vehicle'], ['fuel_type', 'Fuel type'], ['service_type', 'Service type'],
]

const COLUMNS = [
  { key: 'label', label: 'Group', text: true },
  { key: 'total_expense', label: 'Total spend', fmt: ugx },
  { key: 'fuel_cost', label: 'Fuel', fmt: ugx },
  { key: 'maintenance_cost', label: 'Service', fmt: ugx },
  { key: 'fuel_liters', label: 'Fuel bought', fmt: (v) => fmtVolume(v) },
  { key: 'trip_count', label: 'Trips', fmt: count },
  { key: 'distance_km', label: 'Distance', fmt: (v) => fmtDistance(v, 1) },
  { key: 'duration_seconds', label: 'Travel time', fmt: duration },
  { key: 'avg_speed_kmh', label: 'Avg speed', fmt: (v) => (v == null ? '—' : fmtSpeed(v, 1)) },
  { key: 'cost_per_km', label: 'Cost / distance', fmt: (v) => (v == null ? '—' : `${ugx(v * (distanceValue(1) ? 1 / distanceValue(1) : 1))}`) },
]

function Kpi({ label, value, note }) {
  return (
    <article className="an-kpi">
      <span>{label}</span>
      <strong>{value}</strong>
      {note && <small>{note}</small>}
    </article>
  )
}

function Bars({ title, rows, empty }) {
  const max = Math.max(1, ...rows.map((r) => r.total_expense))
  return (
    <section className="an-panel">
      <h3>{title}</h3>
      {rows.length === 0 ? <p className="an-muted">{empty}</p> : rows.map((r) => (
        <div className="an-bar" key={r.label}>
          <span>{r.label}</span>
          <i><b style={{ width: `${Math.max(3, (r.total_expense / max) * 100)}%` }} /></i>
          <em>{ugx(r.total_expense)}</em>
        </div>
      ))}
    </section>
  )
}

export default function Analytics({ onBack, vehicles = [], access }) {
  useUnits()
  const canExport = Boolean(access?.can('analytics.export'))
  const [preset, setPreset] = useState('30')
  const [from, setFrom] = useState(() => isoDay(new Date(Date.now() - 29 * 86400000)))
  const [to, setTo] = useState(() => isoDay(new Date()))
  const [picked, setPicked] = useState([]) // vehicle ids; empty = all
  const [fuelType, setFuelType] = useState('')
  const [groupBy, setGroupBy] = useState('month')
  const [sort, setSort] = useState('label')
  const [order, setOrder] = useState('asc')
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [exporting, setExporting] = useState(false)
  const [view, setView] = useState('summary') // summary | costs

  const params = useMemo(() => {
    const p = { group_by: groupBy, sort, order }
    if (from) p.from = from
    if (to) p.to = to
    if (picked.length) p.vehicle = picked.join(',')
    if (fuelType) p.fuel_type = fuelType
    return p
  }, [from, to, picked, fuelType, groupBy, sort, order])

  useEffect(() => {
    const controller = new AbortController()
    setLoading(true)
    fetchAnalyticsReport(params, { signal: controller.signal })
      .then((report) => { setData(report); setError(null) })
      .catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
      .finally(() => setLoading(false))
    return () => controller.abort()
  }, [params])

  function applyPreset(id) {
    const [a, b] = PRESETS.find((p) => p.id === id).range()
    setPreset(id)
    setFrom(a ? isoDay(a) : '')
    setTo(b ? isoDay(b) : '')
  }

  function sortBy(key) {
    if (sort === key) setOrder((o) => (o === 'asc' ? 'desc' : 'asc'))
    else { setSort(key); setOrder(key === 'label' ? 'asc' : 'desc') }
  }

  async function exportPdf() {
    setError(null)
    setExporting(true)
    try {
      await downloadAnalyticsPdf({ ...params, units: getUnits() })
    } catch (err) {
      setError(err.message)
    } finally {
      setExporting(false)
    }
  }

  function exportCsv() {
    const rows = [COLUMNS.map((c) => c.label)]
    for (const g of data?.groups ?? []) rows.push(COLUMNS.map((c) => g[c.key] ?? ''))
    const t = data?.totals
    if (t) rows.push(COLUMNS.map((c) => (c.key === 'label' ? 'Total' : t[c.key] ?? '')))
    const csv = rows.map((r) => r.map((v) => `"${String(v).replaceAll('"', '""')}"`).join(',')).join('\n')
    const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv' }))
    const a = document.createElement('a')
    a.href = url; a.download = `analytics-${from || 'all'}-${to || 'all'}.csv`; a.click()
    URL.revokeObjectURL(url)
  }

  const t = data?.totals
  const fuelTypes = [...new Set(vehicles.map((v) => String(v.fuel_type || '').toLowerCase()).filter(Boolean))]
  const togglePicked = (id) => setPicked((cur) => (cur.includes(id) ? cur.filter((x) => x !== id) : [...cur, id]))

  return (
    <section className="an-view" aria-labelledby="an-title">
      <div className="an-heading">
        <button className="fuel-back" type="button" onClick={onBack} aria-label="Back to dashboard" title="Back to dashboard">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path d="m15 18-6-6 6-6" /></svg>
        </button>
        <div>
          <p className="fuel-eyebrow">ANALYTICS</p>
          <h2 id="an-title">Expense &amp; usage summary</h2>
        </div>
        {!canExport && data && view === 'summary' && <UpgradeNotice compact title="Report export is part of a paid package" />}
        {canExport && data && view === 'summary' && (
          <span className="an-exports">
            <button type="button" className="an-export" onClick={exportCsv}>EXPORT CSV</button>
            <button type="button" className="an-export" onClick={exportPdf} disabled={exporting}>{exporting ? 'PREPARING…' : 'EXPORT PDF'}</button>
          </span>
        )}
      </div>

      <div className="an-tabs" role="tablist" aria-label="Analytics views">
        <button type="button" role="tab" aria-selected={view === 'summary'} className={view === 'summary' ? 'on' : ''} onClick={() => setView('summary')}>SUMMARY</button>
        <button type="button" role="tab" aria-selected={view === 'costs'} className={view === 'costs' ? 'on' : ''} onClick={() => setView('costs')}>VEHICLE COSTS</button>
      </div>

      <div className="an-filters" role="group" aria-label="Filters">
        <div className="an-chips">
          {PRESETS.map((p) => (
            <button key={p.id} type="button" className={preset === p.id ? 'on' : ''} onClick={() => applyPreset(p.id)}>{p.label}</button>
          ))}
        </div>
        <label>From<input type="date" value={from} max={to || undefined} onChange={(e) => { setFrom(e.target.value); setPreset('') }} /></label>
        <label>To<input type="date" value={to} min={from || undefined} onChange={(e) => { setTo(e.target.value); setPreset('') }} /></label>
        {view === 'summary' && <><label>Fuel type
          <select value={fuelType} onChange={(e) => setFuelType(e.target.value)}>
            <option value="">All</option>
            {fuelTypes.map((f) => <option key={f} value={f}>{f}</option>)}
          </select>
        </label>
        <label>Group by
          <select value={groupBy} onChange={(e) => { setGroupBy(e.target.value); setSort('label'); setOrder('asc') }}>
            {GROUPS.map(([id, label]) => <option key={id} value={id}>{label}</option>)}
          </select>
        </label>
        <label>Sort by
          <select value={sort} onChange={(e) => sortBy(e.target.value)}>
            {COLUMNS.map((c) => <option key={c.key} value={c.key}>{c.label}</option>)}
          </select>
        </label>
        <button type="button" className="an-order" onClick={() => setOrder((o) => (o === 'asc' ? 'desc' : 'asc'))} aria-label="Toggle sort order">{order === 'asc' ? '↑ ASC' : '↓ DESC'}</button></>}
      </div>

      {vehicles.length > 1 && (
        <div className="an-vehicles" role="group" aria-label="Vehicles">
          <span>Vehicles</span>
          <button type="button" className={picked.length === 0 ? 'on' : ''} onClick={() => setPicked([])}>All</button>
          {vehicles.map((v) => (
            <button key={v.id} type="button" className={picked.includes(v.id) ? 'on' : ''} onClick={() => togglePicked(v.id)}>
              {v.name || v.registration}{v.license_plate || v.registration ? ` · ${v.license_plate || v.registration}` : ''}
            </button>
          ))}
        </div>
      )}

      {view === 'costs' && (access?.can('costs.view')
        ? <CostDashboard from={from} to={to} picked={picked} />
        : <UpgradeNotice title="Vehicle cost dashboard">See what each vehicle really costs per km and which one is cheapest to run.</UpgradeNotice>)}
      {view === 'summary' && error && <p className="fuel-form-message error" role="alert">{error}</p>}
      {view === 'summary' && loading && !data && <p className="an-muted">Loading analytics…</p>}

      {view === 'summary' && t && (
        <>
          <div className="an-kpis" aria-busy={loading}>
            <Kpi label="TOTAL EXPENSE" value={ugx(t.total_expense)} note={t.cost_per_km != null ? `${ugx(t.cost_per_km / distanceValue(1))} per ${distanceUnit()}` : null} />
            <Kpi label="FUEL SPEND" value={ugx(t.fuel_cost)} note={`${count(t.fuel_fill_ups)} fill-ups · ${fmtVolume(t.fuel_liters)}`} />
            <Kpi label="SERVICE SPEND" value={ugx(t.maintenance_cost)} note={`${count(t.maintenance_count)} services${t.avg_service_cost ? ` · avg ${ugx(t.avg_service_cost)}` : ''}`} />
            <Kpi label="TRIPS" value={count(t.trip_count)} note={t.avg_trip_km != null ? `avg ${fmtDistance(t.avg_trip_km, 1)} each` : null} />
            <Kpi label="DISTANCE" value={fmtDistance(t.distance_km, 1)} note={t.longest_trip_km ? `longest ${fmtDistance(t.longest_trip_km, 1)}` : null} />
            <Kpi label="TRAVEL TIME" value={duration(t.duration_seconds)} note={t.avg_trip_seconds ? `avg ${duration(t.avg_trip_seconds)} per trip` : null} />
            <Kpi label="AVG SPEED" value={t.avg_speed_kmh != null ? fmtSpeed(t.avg_speed_kmh, 1) : '—'} note={t.max_speed_kmh ? `top ${fmtSpeed(t.max_speed_kmh, 0)}` : null} />
            <Kpi label="AVG PRICE / L" value={t.avg_fuel_price != null ? ugx(t.avg_fuel_price) : '—'} note="weighted by litres" />
            <Kpi label="CONSUMPTION" value={t.avg_consumption_l100 != null ? fmtConsumption(t.avg_consumption_l100) : '—'} note="from trips with fuel" />
            <Kpi label="FUEL COST / DIST." value={t.fuel_cost_per_km != null ? `${ugx(t.fuel_cost_per_km / distanceValue(1))}/${distanceUnit()}` : '—'} />
            <Kpi label="OVERSPEEDING" value={count(t.overspeed_events)} note={`${count(t.hard_braking_events)} hard brakes`} />
            <Kpi label="EXCESS IDLING" value={duration(t.idling_seconds)} />
          </div>

          <section className="an-panel">
            <h3>Breakdown by {GROUPS.find(([id]) => id === groupBy)?.[1].toLowerCase()}</h3>
            {data.groups.length === 0 ? <p className="an-muted">Nothing recorded for these filters.</p> : (
              <div className="an-table-wrap">
                <table className="an-table">
                  <thead>
                    <tr>
                      {COLUMNS.map((c) => (
                        <th key={c.key} className={c.text ? 'text' : ''}>
                          <button type="button" onClick={() => sortBy(c.key)}>
                            {c.label}{sort === c.key ? (order === 'asc' ? ' ▲' : ' ▼') : ''}
                          </button>
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {data.groups.map((g) => (
                      <tr key={g.label}>
                        {COLUMNS.map((c) => <td key={c.key} className={c.text ? 'text' : ''}>{c.text ? g[c.key] : c.fmt(g[c.key])}</td>)}
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr>
                      {COLUMNS.map((c) => <td key={c.key} className={c.text ? 'text' : ''}>{c.text ? 'Total' : c.fmt(t[c.key])}</td>)}
                    </tr>
                  </tfoot>
                </table>
              </div>
            )}
          </section>

          <div className="an-split">
            <Bars title="Fuel spend by fuel type" rows={data.fuel_by_type.map((r) => ({ ...r, total_expense: r.fuel_cost }))} empty="No fuel logged in this period." />
            <Bars title="Service spend by service" rows={data.service_by_type.map((r) => ({ ...r, total_expense: r.maintenance_cost }))} empty="No services logged in this period." />
          </div>
        </>
      )}
    </section>
  )
}
