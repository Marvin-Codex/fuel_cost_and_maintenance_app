import { useEffect, useState } from 'react'

import { fetchFuelAnomalies } from '../api/resources'
import './Analytics.css'

const ugx = (value) => `UGX ${Math.round(Number(value ?? 0)).toLocaleString('en-UG')}`

/** Refills that look wrong (leak, theft, missed log). Renders nothing when there are none. */
export default function FuelAlerts({ vehicleId, days = 90, className = '' }) {
  const [items, setItems] = useState([])
  useEffect(() => {
    const controller = new AbortController()
    const params = { days }
    if (vehicleId) params.vehicle = vehicleId
    fetchFuelAnomalies(params, { signal: controller.signal })
      .then((r) => setItems(r.anomalies ?? []))
      .catch(() => setItems([]))
    return () => controller.abort()
  }, [vehicleId, days])

  if (!items.length) return null
  return (
    <section className={`an-alerts ${className}`} aria-label="Fuel alerts">
      <h3>Unusual fuel use <span>{items.length}</span></h3>
      <ul>
        {items.slice(0, 6).map((a) => (
          <li key={`${a.record_id}-${a.code}`} className={a.severity}>
            <strong>{a.vehicle} · {a.date}{a.estimate ? ' · ESTIMATE' : ''}</strong>
            <p>{a.message}</p>
            <small>{Number(a.liters).toLocaleString('en-UG')} L · {ugx(a.total_cost)}</small>
          </li>
        ))}
      </ul>
    </section>
  )
}
