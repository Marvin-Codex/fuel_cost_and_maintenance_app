import { useEffect, useState } from 'react'
import { createFuelRecord, fetchCurrentFuelPrices, listFuelRecords, updateFuelRecord } from '../../api/resources'
import { distanceUnit, fmtVolume, inputNumber, priceUnit, toKm, toLitres, toPricePerLitre, priceValue, volumeUnit } from '../../utils/units'
import './OdometerPrompt.css'

/**
 * Refill prompt for a trip. mode "before": log a refill or attach an existing one; mode "during": log more fuel.
 * Resolves through onDone(record | null) or onSkip({ dontAsk }). tripId is optional (GPS trips only get an id at the end).
 */
export default function TripRefillDialog({ mode, vehicle, tripId, knownOdometer = null, onDone, onSkip }) {
  const [tab, setTab] = useState('log')
  const [litres, setLitres] = useState('')
  const [price, setPrice] = useState('')
  const [odo, setOdo] = useState('')
  const [full, setFull] = useState(mode === 'before')
  const [dontAsk, setDontAsk] = useState(false)
  const [existing, setExisting] = useState([])
  const [error, setError] = useState(null)
  const [busy, setBusy] = useState(false)
  const fuelType = vehicle?.fuel_type || 'petrol'

  useEffect(() => {
    let cancelled = false
    fetchCurrentFuelPrices().then((p) => {
      const row = p?.[fuelType] ?? p?.prices?.[fuelType]
      const v = Number(row?.price_per_litre ?? row)
      if (!cancelled && Number.isFinite(v) && v > 0) setPrice(inputNumber(priceValue(v), 0))
    }).catch(() => {})
    if (mode === 'before') {
      listFuelRecords({ vehicle: vehicle.id, unattached: 1 }).then((rows) => { if (!cancelled) setExisting(rows.slice(0, 8)) }).catch(() => {})
    }
    return () => { cancelled = true }
  }, [vehicle.id, fuelType, mode])

  const total = Number(litres) > 0 && Number(price) > 0 ? Math.round(Number(litres) * Number(price)) : null

  async function submit(event) {
    event.preventDefault()
    if (!(Number(litres) > 0)) { setError('Enter how much fuel you added.'); return }
    if (!(Number(price) > 0)) { setError('Enter the price you paid.'); return }
    setBusy(true)
    setError(null)
    try {
      const payload = {
        vehicle: vehicle.id,
        purchased_at: new Date().toISOString(),
        quantity_liters: Math.round(toLitres(Number(litres)) * 1000) / 1000,
        unit_price: Math.round(toPricePerLitre(Number(price)) * 100) / 100,
        fuel_type: fuelType,
        is_full_tank: full,
        ...(knownOdometer != null ? { odometer_km: knownOdometer } : odo !== '' ? { odometer_km: Math.round(toKm(Number(odo))) } : {}),
        ...(tripId ? { trip: tripId } : {}),
      }
      onDone(await createFuelRecord(payload))
    } catch (err) {
      setError(err.message)
      setBusy(false)
    }
  }

  async function attach(record) {
    setBusy(true)
    try {
      onDone(tripId ? await updateFuelRecord(record.id, { trip: tripId }) : record)
    } catch (err) {
      setError(err.message)
      setBusy(false)
    }
  }

  return (
    <div className="odo-backdrop" role="presentation">
      <div className="odo-dialog" role="dialog" aria-modal="true" aria-labelledby="refill-title">
        <h3 id="refill-title">{mode === 'before' ? 'Before you set off' : 'Log fuel for this trip'}</h3>
        {mode === 'before' && (
          <>
            <p>Did you refuel? Telling us helps us work out the fuel this trip uses, your tank level and the trip cost.</p>
            <div className="odo-actions" style={{ justifyContent: 'flex-start' }} role="tablist">
              <button type="button" role="tab" aria-selected={tab === 'log'} onClick={() => setTab('log')}>LOG A REFILL</button>
              <button type="button" role="tab" aria-selected={tab === 'attach'} onClick={() => setTab('attach')}>ATTACH EXISTING</button>
            </div>
          </>
        )}
        {tab === 'log' ? (
          <form onSubmit={submit} style={{ display: 'grid', gap: 10 }}>
            <label>Fuel added ({volumeUnit()})
              <input type="number" min="0" step="any" inputMode="decimal" value={litres} autoFocus aria-label="Fuel added" onChange={(e) => { setLitres(e.target.value); setError(null) }} />
            </label>
            <label>Price paid ({priceUnit()})
              <input type="number" min="0" step="any" inputMode="decimal" value={price} aria-label="Price per unit" onChange={(e) => { setPrice(e.target.value); setError(null) }} />
            </label>
            {total !== null && <small>Total: {total.toLocaleString('en-UG')}</small>}
            {knownOdometer != null ? (
              <small>Odometer {knownOdometer.toLocaleString('en-UG')} km, from your trip start.</small>
            ) : (
              <label>Odometer (optional, {distanceUnit()})
                <input type="number" min="0" step="1" value={odo} aria-label="Odometer" onChange={(e) => setOdo(e.target.value)} />
              </label>
            )}
            <label className="odo-check"><input type="checkbox" checked={full} onChange={(e) => setFull(e.target.checked)} /> Filled the tank to full</label>
            {error && <p className="odo-error" role="alert">{error}</p>}
            <div className="odo-actions">
              <button type="button" onClick={() => onSkip({ dontAsk })}>{mode === 'before' ? 'SKIP' : 'CANCEL'}</button>
              <button type="submit" disabled={busy}>{busy ? 'SAVING…' : 'SAVE REFILL'}</button>
            </div>
          </form>
        ) : (
          <div style={{ display: 'grid', gap: 8 }}>
            {existing.length === 0 && <p>No unattached refills in the last few days.</p>}
            {existing.map((r) => (
              <button key={r.id} type="button" disabled={busy} onClick={() => attach(r)}>
                {new Date(r.purchased_at || r.date).toLocaleString()} · {fmtVolume(Number(r.quantity_liters))} · {Number(r.total_cost).toLocaleString('en-UG')}
              </button>
            ))}
            {error && <p className="odo-error" role="alert">{error}</p>}
            <div className="odo-actions"><button type="button" onClick={() => onSkip({ dontAsk })}>SKIP</button></div>
          </div>
        )}
        {mode === 'before' && (
          <label className="odo-check"><input type="checkbox" checked={dontAsk} onChange={(e) => setDontAsk(e.target.checked)} /> Don&apos;t ask me again on this device</label>
        )}
      </div>
    </div>
  )
}
