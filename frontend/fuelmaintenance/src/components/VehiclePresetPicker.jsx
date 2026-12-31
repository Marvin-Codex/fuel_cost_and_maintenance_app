import { useEffect, useState } from 'react'
import { listVehiclePresets, vehiclePresetFacets } from '../api/access'
import './VehiclePresetPicker.css'

const PAGE_SIZE = 8
const BIKE_LIKE = ['bike', 'scooter', 'atv', 'tricycle']

/** The app-wide vehicle type for a preset (same rules as the phone app). */
export function presetVehicleType(p) {
  const body = String(p.body_type || '').toLowerCase()
  switch (String(p.category || '').toLowerCase()) {
    case 'bus': return 'bus'
    case 'truck': return body.includes('pickup') ? 'pickup' : 'truck'
    case 'bike': case 'scooter': case 'atv': case 'tricycle': return 'motorcycle'
    case 'car':
      if (body.includes('suv') || body.includes('crossover')) return 'suv'
      if (body.includes('van')) return 'van'
      if (body.includes('pickup')) return 'pickup'
      return 'car'
    default: return 'utility'
  }
}

/** Turns a platform preset into the add-vehicle form's values. */
export function presetToForm(p) {
  const isBike = BIKE_LIKE.includes(p.category)
  return {
    name: p.name || `${p.make} ${p.model}`.trim(),
    make: p.make || '', model: p.model || '', year: p.year || '', license_plate: '',
    fuel_type: p.fuel_type || 'petrol', transmission: p.transmission || (isBike ? 'manual' : 'automatic'),
    vehicle_type: presetVehicleType(p),
    drive_type: p.drive_type || '', body_type: p.body_type || '', color: p.color || '', doors: p.doors || '', seats: p.seats || '',
    engine: p.engine || p.engine_type || '', engine_capacity_cc: p.engine_capacity_cc || p.displacement_cc || '', cylinders: p.cylinders || '',
    power_hp: p.power_hp || '', power_kw: p.power_kw || '', torque_nm: p.torque_nm || '', top_speed_kmh: p.top_speed_kmh || '',
    curb_weight_kg: p.curb_weight_kg || p.dry_weight_kg || '',
    tank_capacity_liters: p.tank_capacity_liters || p.tank_capacity_l || p.fuel_capacity_liters || '',
    combined_fuel_consumption_l_100km: p.combined_fuel_consumption_l_100km || '',
    city_fuel_consumption_l_100km: p.city_fuel_consumption_l_100km || '',
    highway_fuel_consumption_l_100km: p.highway_fuel_consumption_l_100km || '',
    battery_capacity_kwh: p.battery_capacity_kwh || '', electric_range_km: p.electric_range_km || '', odometer_km: '',
  }
}

/** Search, filter and page through the platform's vehicle presets; picking one fills the form. */
export default function VehiclePresetPicker({ onPick }) {
  const [open, setOpen] = useState(false)
  const [text, setText] = useState('')
  const [search, setSearch] = useState('')
  const [category, setCategory] = useState('')
  const [make, setMake] = useState('')
  const [page, setPage] = useState(1)
  const [facets, setFacets] = useState({ categories: [], makes: [], fuel_types: [] })
  const [data, setData] = useState(null)
  const [picked, setPicked] = useState(null)
  const [error, setError] = useState('')

  useEffect(() => {
    const t = setTimeout(() => { setSearch(text.trim()); setPage(1) }, 350)
    return () => clearTimeout(t)
  }, [text])

  useEffect(() => {
    if (!open) return undefined
    const c = new AbortController()
    vehiclePresetFacets({ category }, c.signal).then(setFacets).catch(() => {})
    return () => c.abort()
  }, [open, category])

  useEffect(() => {
    if (!open) return undefined
    const c = new AbortController()
    listVehiclePresets({ search, category, make, page, page_size: PAGE_SIZE }, c.signal)
      .then((d) => { setData(d); setError('') })
      .catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
    return () => c.abort()
  }, [open, search, category, make, page])

  const pages = data ? Math.max(1, Math.ceil(data.count / PAGE_SIZE)) : 1
  const rows = data?.results ?? []

  if (!open) {
    return <button type="button" className="vp-open" onClick={() => setOpen(true)}>Start from a preset (search the vehicle list)</button>
  }
  return (
    <div className="vp">
      <div className="vp-head"><strong>Pick a preset</strong><button type="button" className="ghost" onClick={() => setOpen(false)}>Close</button></div>
      <div className="vp-bar">
        <input type="search" value={text} onChange={(e) => setText(e.target.value)} placeholder="Search make, model, year or engine…" aria-label="Search presets" />
        <select aria-label="Vehicle type" value={category} onChange={(e) => { setCategory(e.target.value); setMake(''); setPage(1) }}>
          <option value="">All types</option>
          {facets.categories.map((c) => <option key={c.value} value={c.value}>{c.label} ({c.count})</option>)}
        </select>
        <select aria-label="Make" value={make} onChange={(e) => { setMake(e.target.value); setPage(1) }}>
          <option value="">All makes</option>
          {facets.makes.map((m) => <option key={m} value={m}>{m}</option>)}
        </select>
      </div>
      {error ? <p className="vp-error" role="alert">{error}</p> : null}
      {!data && !error ? <p className="vp-muted">Loading…</p> : null}
      {data && !rows.length ? <p className="vp-muted">No presets match. Try another type or search, or fill in the form yourself.</p> : null}
      <ul className="vp-list" role="listbox" aria-label="Presets">
        {rows.map((p) => (
          <li key={p.id}>
            <button type="button" role="option" aria-selected={picked === p.id} className={picked === p.id ? 'on' : ''}
              onClick={() => { setPicked(p.id); onPick(presetToForm(p)) }}>
              <strong>{p.make} {p.model}</strong>
              <span>{[p.category, p.year, p.engine_capacity_cc ? `${p.engine_capacity_cc}cc` : p.engine, p.fuel_type].filter(Boolean).join(' · ')}</span>
            </button>
          </li>
        ))}
      </ul>
      {data && pages > 1 ? (
        <nav className="vp-pager" aria-label="Preset pages">
          <button type="button" className="ghost" disabled={page <= 1} onClick={() => setPage(page - 1)}>‹ Prev</button>
          <span>Page {page} of {pages} · {data.count} presets</span>
          <button type="button" className="ghost" disabled={page >= pages} onClick={() => setPage(page + 1)}>Next ›</button>
        </nav>
      ) : data ? <p className="vp-muted">{data.count} {data.count === 1 ? 'preset' : 'presets'}</p> : null}
      {picked ? <p className="vp-muted">Preset applied. Review the details below, add your plate number and save.</p> : null}
    </div>
  )
}
