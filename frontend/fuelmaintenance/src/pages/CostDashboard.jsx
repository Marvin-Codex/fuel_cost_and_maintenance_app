import { useEffect, useState } from 'react'

import { fetchVehicleCosts } from '../api/resources'
import { distanceUnit, distanceValue, fmtDistance, useUnits } from '../utils/units'
import FuelAlerts from './FuelAlerts'
import './Analytics.css'

const ugx = (value) => (value === null || value === undefined ? '—' : `UGX ${Math.round(Number(value)).toLocaleString('en-UG')}`)
const perUnit = (kmValue) => (kmValue == null ? '—' : `${ugx(kmValue / distanceValue(1))}/${distanceUnit()}`)

function MonthBars({ months }) {
  const max = Math.max(1, ...months.map((m) => m.total_cost))
  if (!months.length) return <p className="an-muted">No spend recorded.</p>
  return (
    <div className="cd-months" role="img" aria-label="Monthly cost">
      {months.map((m) => (
        <div key={m.month} className="cd-month" title={`${m.month}: ${ugx(m.total_cost)}`}>
          <div className="cd-stack" style={{ height: `${(m.total_cost / max) * 100}%` }}>
            <b className="svc" style={{ flexGrow: m.maintenance_cost }} />
            <b className="fuel" style={{ flexGrow: m.fuel_cost }} />
          </div>
          <span>{m.month.slice(2)}</span>
        </div>
      ))}
    </div>
  )
}

export default function CostDashboard({ from, to, picked }) {
  useUnits()
  const [data, setData] = useState(null)
  const [error, setError] = useState(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const controller = new AbortController()
    const params = {}
    if (from) params.from = from
    if (to) params.to = to
    if (picked.length) params.vehicle = picked.join(',')
    setLoading(true)
    fetchVehicleCosts(params, { signal: controller.signal })
      .then((r) => { setData(r); setError(null) })
      .catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
      .finally(() => setLoading(false))
    return () => controller.abort()
  }, [from, to, picked])

  if (error) return <p className="fuel-form-message error" role="alert">{error}</p>
  if (!data) return <p className="an-muted">{loading ? 'Loading vehicle costs…' : ''}</p>

  const c = data.comparison
  const cheapest = data.vehicles.find((v) => v.rank === 1)
  const widest = Math.max(1, ...data.vehicles.map((v) => v.cost_per_km ?? 0))
  return (
    <div className="cd-view" aria-busy={loading}>
      <FuelAlerts />
      {c ? (
        <section className="an-panel cd-winner">
          <p className="fuel-eyebrow">CHEAPEST TO RUN</p>
          <h3>{c.cheapest_name}</h3>
          <p>{perUnit(c.cheapest_cost_per_km)} all-in{c.dearest_name
            ? <> · {c.dearest_name} costs {perUnit(c.dearest_cost_per_km)}, so {ugx(c.saving_per_100km / distanceValue(1))} more per 100 {distanceUnit()}</>
            : null}</p>
        </section>
      ) : (
        <p className="an-muted">Record at least {fmtDistance(data.min_compare_km, 0)} of trips on a vehicle to rank it.</p>
      )}

      <section className="an-panel">
        <h3>Cost per {distanceUnit()}</h3>
        {data.vehicles.map((v) => (
          <div key={v.id} className="an-bar" title={v.comparable ? '' : 'Not enough distance to compare'}>
            <span>{v.rank ? `#${v.rank} ` : ''}{v.name}</span>
            <i><b style={{ width: `${v.comparable && v.cost_per_km ? (v.cost_per_km / widest) * 100 : 0}%` }} /></i>
            <em>{v.comparable ? perUnit(v.cost_per_km) : 'not enough data'}</em>
          </div>
        ))}
      </section>

      <div className="cd-cards">
        {data.vehicles.map((v) => (
          <article key={v.id} className={`an-panel cd-card${cheapest && cheapest.id === v.id ? ' best' : ''}`}>
            <h3>{v.name}{v.license_plate ? <small> · {v.license_plate}</small> : null}</h3>
            <dl>
              <div><dt>Total cost</dt><dd>{ugx(v.total_cost)}</dd></div>
              <div><dt>Fuel / service</dt><dd>{ugx(v.fuel_cost)} / {ugx(v.maintenance_cost)}</dd></div>
              <div><dt>Distance</dt><dd>{v.distance_km ? fmtDistance(v.distance_km, 1) : '—'}{v.distance_basis === 'odometer' ? ' (odometer)' : ''}</dd></div>
              <div><dt>Per {distanceUnit()}</dt><dd>{perUnit(v.cost_per_km)}</dd></div>
              <div><dt>Per trip</dt><dd>{ugx(v.cost_per_trip)}{v.trip_count ? ` · ${v.trip_count} trips` : ''}</dd></div>
              <div><dt>Per month</dt><dd>{ugx(v.avg_monthly_cost)}</dd></div>
            </dl>
            <MonthBars months={v.monthly} />
          </article>
        ))}
      </div>
      <p className="an-muted">Cost = fuel + service. Cost per trip is the cost per {distanceUnit()} times the vehicle&apos;s average trip length. Bars: fuel (blue) and service (amber) per month.</p>
    </div>
  )
}
