import { useEffect, useState } from 'react'
import { getOdometer } from '../../api/trips'
import './OdometerPrompt.css'

const COPY = {
  start: { title: 'Before you set off', ask: 'What does your odometer show right now?' },
  end: { title: 'You have arrived', ask: 'What does your odometer show now?' },
}

/** Friendly, optional prompt for a dashboard reading. Resolves through onSubmit(reading) or onSkip({ dontAsk }). */
export default function OdometerPrompt({ kind, vehicleId, onSubmit, onSkip }) {
  const [current, setCurrent] = useState(null)
  const [value, setValue] = useState('')
  const [dontAsk, setDontAsk] = useState(false)
  const [error, setError] = useState(null)

  useEffect(() => {
    let cancelled = false
    getOdometer(vehicleId).then((o) => { if (!cancelled) { setCurrent(o); setValue((v) => (v === '' && o?.odometer_km != null ? String(Math.round(o.odometer_km)) : v)) } }).catch(() => {})
    return () => { cancelled = true }
  }, [vehicleId])

  function submit(event) {
    event.preventDefault()
    const reading = Number(value)
    if (!Number.isInteger(reading) || reading < 0 || reading > 9999999) {
      setError('Enter the number as a whole number of kilometres.')
      return
    }
    if (current && reading < current.confirmed_km) {
      setError(`That is lower than the last reading you confirmed (${current.confirmed_km} km).`)
      return
    }
    onSubmit(reading)
  }

  const copy = COPY[kind] || COPY.start
  return (
    <div className="odo-backdrop" role="presentation">
      <form className="odo-dialog" role="dialog" aria-modal="true" aria-labelledby="odo-title" onSubmit={submit}>
        <h3 id="odo-title">{copy.title}</h3>
        <p>
          Your dashboard reading helps us <b>recalibrate the distance we track</b>, so service reminders such as
          oil changes arrive at the right time. It takes a few seconds, and it is completely optional.
        </p>
        <label>
          {copy.ask}
          <input type="number" inputMode="numeric" min="0" value={value} autoFocus
            onChange={(e) => { setValue(e.target.value); setError(null) }}
            placeholder={current ? String(current.odometer_km) : 'km'} aria-label="Odometer reading in kilometres" />
        </label>
        {current && (
          <small>We currently have {current.odometer_km.toLocaleString('en-UG')} km{current.is_estimated ? ' (estimated from your trips)' : ''}.</small>
        )}
        {error && <p className="odo-error" role="alert">{error}</p>}
        <label className="odo-check"><input type="checkbox" checked={dontAsk} onChange={(e) => setDontAsk(e.target.checked)} /> Don&apos;t ask me again on this device</label>
        <div className="odo-actions">
          <button type="button" onClick={() => onSkip({ dontAsk })}>SKIP</button>
          <button type="submit" disabled={value === ''}>SAVE READING</button>
        </div>
      </form>
    </div>
  )
}
