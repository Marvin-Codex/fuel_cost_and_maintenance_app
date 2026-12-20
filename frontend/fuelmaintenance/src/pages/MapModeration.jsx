import { useCallback, useEffect, useState } from 'react'
import { approvePlace, hidePlace, listAuditLog, listFlags, listPendingPlaces, resolveFlag } from '../api/map'
import './CommunityMap.css'

/**
 * Staff-only queue of places waiting for review.
 *
 * Defence in depth: the sidebar hides the link and Dashboard never mounts this page for
 * non-moderators, this component renders nothing without `isModerator`, and the API itself
 * answers 403 to anyone who is not staff. The API is the only check that actually counts.
 */
const ACTION_LABELS = {
  'place.approve': 'Approved place',
  'place.hide': 'Hid place',
  'review.hide': 'Hid review',
  'road_report.hide': 'Hid road report',
  'road_report.autohide': 'Road report auto-hidden',
  'flag.actioned': 'Closed flags (content hidden)',
  'flag.dismissed': 'Dismissed flags',
}

function FlagQueue() {
  const [items, setItems] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [busyId, setBusyId] = useState(null)

  const load = useCallback(async (signal) => {
    setLoading(true)
    try {
      setItems((await listFlags(signal)).results)
      setError(null)
    } catch (err) {
      if (err.name !== 'AbortError') setError(err.message)
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    const controller = new AbortController()
    load(controller.signal)
    return () => controller.abort()
  }, [load])

  async function decide(flag, action) {
    setBusyId(flag.id); setError(null)
    try {
      await resolveFlag(flag.id, action)
      // One decision closes every open flag on the same item.
      setItems((current) => current.filter((f) => !(f.target_type === flag.target_type && f.target_id === flag.target_id)))
    } catch (err) {
      setError(err.message)
    } finally {
      setBusyId(null)
    }
  }

  return (
    <>
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
        <p className="cm-muted">No open flags.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((flag) => (
            <li key={flag.id}>
              <div>
                <strong>{flag.target.exists ? flag.target.label : 'Content no longer exists'}</strong>
                <small>{flag.target_type.replace('_', ' ')} · {flag.reason_label} · reported by {flag.reported_by}{flag.flag_count > 1 ? ` · ${flag.flag_count} flags` : ''}</small>
                {flag.note && <p>“{flag.note}”</p>}
                {flag.target.text && <p>{flag.target.text}</p>}
                {flag.target.description && <p>{flag.target.description}</p>}
                {flag.target.note && <p>{flag.target.note}</p>}
              </div>
              <div className="cm-row">
                <button type="button" className="ghost danger" disabled={busyId === flag.id} onClick={() => decide(flag, 'hide')}>Hide content</button>
                <button type="button" className="ghost" disabled={busyId === flag.id} onClick={() => decide(flag, 'dismiss')}>Dismiss</button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </>
  )
}

function ActivityLog() {
  const [items, setItems] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  useEffect(() => {
    const controller = new AbortController()
    listAuditLog(controller.signal)
      .then((data) => { setItems(data.results); setLoading(false) })
      .catch((err) => { if (err.name !== 'AbortError') { setError(err.message); setLoading(false) } })
    return () => controller.abort()
  }, [])

  return (
    <>
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
        <p className="cm-muted">No moderator activity yet.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((row) => (
            <li key={row.id}>
              <div>
                <strong>{ACTION_LABELS[row.action] ?? row.action}</strong>
                <small>{row.target_label} · by {row.actor_name} · {new Date(row.created_at).toLocaleString('en-GB')}</small>
              </div>
            </li>
          ))}
        </ul>
      )}
    </>
  )
}

export default function MapModeration({ isModerator, onBack }) {
  const [tab, setTab] = useState('places')
  const [items, setItems] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [busyId, setBusyId] = useState(null)

  const load = useCallback(async (signal) => {
    setLoading(true)
    try {
      const data = await listPendingPlaces(signal)
      setItems(data.results)
      setError(null)
    } catch (err) {
      if (err.name !== 'AbortError') setError(err.message)
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    if (!isModerator) return undefined
    const controller = new AbortController()
    load(controller.signal)
    return () => controller.abort()
  }, [isModerator, load])

  if (!isModerator) return null

  async function decide(place, action) {
    setBusyId(place.id); setError(null)
    try {
      await (action === 'approve' ? approvePlace(place.id) : hidePlace(place.id))
      setItems((current) => current.filter((p) => p.id !== place.id))
    } catch (err) {
      setError(err.message)
    } finally {
      setBusyId(null)
    }
  }

  return (
    <section className="cm-view" aria-labelledby="mod-title">
      <header className="cm-head">
        {onBack && <button type="button" className="cm-back" onClick={onBack} aria-label="Back to dashboard">←</button>}
        <div>
          <p className="cm-eyebrow">MODERATION</p>
          <h2 id="mod-title">{tab === 'places' ? 'Places to review' : tab === 'flags' ? 'Flagged content' : 'Activity'}</h2>
        </div>
        <div className="cm-head-actions">
          <button type="button" className="ghost" onClick={() => load()}>Refresh</button>
        </div>
      </header>

      <div className="cm-chips" role="tablist" aria-label="Moderation sections">
        {[['places', 'New places'], ['flags', 'Flags'], ['activity', 'Activity']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={tab === key} className={tab === key ? 'on' : ''} onClick={() => setTab(key)}>{label}</button>
        ))}
      </div>

      {tab === 'flags' && <FlagQueue />}
      {tab === 'activity' && <ActivityLog />}
      {tab === 'places' && error && <p className="cm-error" role="alert">{error}</p>}
      {tab !== 'places' ? null : loading ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
        <p className="cm-muted">Nothing is waiting. 🎉</p>
      ) : (
        <ul className="cm-queue">
          {items.map((place) => (
            <li key={place.id}>
              <div>
                <strong>{place.name}</strong>
                <small>{place.category_name} · submitted by {place.submitted_by ?? 'unknown'} · {new Date(place.created_at).toLocaleString('en-GB')}</small>
                {place.address_text && <p>{place.address_text}</p>}
                {place.description && <p>{place.description}</p>}
                {place.phone && <p>{place.phone}</p>}
                <a href={`https://www.openstreetmap.org/?mlat=${place.latitude}&mlon=${place.longitude}#map=18/${place.latitude}/${place.longitude}`} target="_blank" rel="noopener noreferrer">
                  View location ({place.latitude.toFixed(5)}, {place.longitude.toFixed(5)})
                </a>
              </div>
              <div className="cm-row">
                <button type="button" disabled={busyId === place.id} onClick={() => decide(place, 'approve')}>Approve</button>
                <button type="button" className="ghost danger" disabled={busyId === place.id} onClick={() => decide(place, 'hide')}>Reject</button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}
