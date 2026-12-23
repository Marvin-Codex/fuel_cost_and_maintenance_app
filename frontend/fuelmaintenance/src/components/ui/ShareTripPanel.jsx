import { useCallback, useEffect, useState } from 'react'
import { createTripShare, listTripShares, revokeTripShare } from '../../api/trips'
import './ShareTripPanel.css'

const DURATIONS = [{ h: 1, label: '1 hour' }, { h: 24, label: '24 hours' }, { h: 168, label: '7 days' }, { h: 720, label: '30 days' }]
const when = (iso) => new Date(iso).toLocaleString('en-UG', { dateStyle: 'medium', timeStyle: 'short' })

/** Make, copy and withdraw read-only links to a trip's trail. The link is only shown right after creating it. */
export default function ShareTripPanel({ trip, onClose }) {
  const [shares, setShares] = useState([])
  const [hours, setHours] = useState(24)
  const [trim, setTrim] = useState(true)
  const [places, setPlaces] = useState(false)
  const [fresh, setFresh] = useState(null)
  const [note, setNote] = useState(null)
  const [busy, setBusy] = useState(false)

  const load = useCallback(() => listTripShares(trip.id).then(setShares).catch((e) => setNote(e.message)), [trip.id])
  useEffect(() => { load() }, [load])

  async function make() {
    setBusy(true); setNote(null)
    try {
      setFresh(await createTripShare(trip.id, { expires_in_hours: hours, trim_ends: trim, show_places: places }))
      await load()
    } catch (e) { setNote(e.message) } finally { setBusy(false) }
  }
  async function revoke(id) {
    setNote(null)
    try { await revokeTripShare(trip.id, id); if (fresh?.id === id) setFresh(null); await load() } catch (e) { setNote(e.message) }
  }
  async function copy() {
    try { await navigator.clipboard.writeText(fresh.url); setNote('Link copied.') } catch { setNote('Copy failed. Select the link and copy it.') }
  }
  const active = shares.filter((s) => s.active)

  return (
    <div className="sh-panel" role="region" aria-label="Share trip">
      <header><strong>Share this trip</strong><button type="button" onClick={onClose} aria-label="Close sharing">✕</button></header>
      <p className="sh-hint">Anyone with the link can watch the route replay. They cannot sign in, edit, or see the vehicle, fuel or driver details.</p>
      <div className="sh-form">
        <label>Link works for
          <select value={hours} onChange={(e) => setHours(Number(e.target.value))}>{DURATIONS.map((d) => <option key={d.h} value={d.h}>{d.label}</option>)}</select>
        </label>
        <label><input type="checkbox" checked={trim} onChange={(e) => setTrim(e.target.checked)} /> Hide the first and last 250 m (home, office)</label>
        <label><input type="checkbox" checked={places} onChange={(e) => setPlaces(e.target.checked)} /> Show start and destination names</label>
        <button type="button" onClick={make} disabled={busy}>{busy ? 'Creating…' : 'CREATE LINK'}</button>
      </div>
      {fresh && (
        <div className="sh-fresh">
          <input readOnly value={fresh.url} aria-label="Share link" onFocus={(e) => e.target.select()} />
          <button type="button" onClick={copy}>COPY</button>
          <small>Copy it now. For security the link is not shown again.</small>
        </div>
      )}
      {note && <p className="sh-note" role="status">{note}</p>}
      {active.length > 0 && (
        <ul className="sh-list" aria-label="Active links">
          {active.map((s) => (
            <li key={s.id}>
              <span>Expires {when(s.expires_at)} · {s.view_count} view{s.view_count === 1 ? '' : 's'}</span>
              <button type="button" onClick={() => revoke(s.id)}>REVOKE</button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
