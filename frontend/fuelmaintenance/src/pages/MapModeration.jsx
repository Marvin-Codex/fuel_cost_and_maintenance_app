import { useCallback, useEffect, useState } from 'react'
import { approvePlace, hidePlace, listPendingPlaces } from '../api/map'
import './CommunityMap.css'

/**
 * Staff-only queue of places waiting for review.
 *
 * Defence in depth: the sidebar hides the link and Dashboard never mounts this page for
 * non-moderators, this component renders nothing without `isModerator`, and the API itself
 * answers 403 to anyone who is not staff. The API is the only check that actually counts.
 */
export default function MapModeration({ isModerator, onBack }) {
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
          <h2 id="mod-title">Places to review</h2>
        </div>
        <div className="cm-head-actions">
          <button type="button" className="ghost" onClick={() => load()}>Refresh</button>
        </div>
      </header>

      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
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
