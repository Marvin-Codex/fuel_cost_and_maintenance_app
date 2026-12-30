import { useCallback, useEffect, useState } from 'react'
import { acceptPlaceEdit, approvePlace, hidePlace, listAuditLog, listFlags, listHiddenContent, listHiddenPictures, listPendingPictures, listPendingPlaces, restoreContent, reviewPicture, listPlaceEdits, rejectPlaceEdit, resolveFlag } from '../api/map'
import { decideAppeal, listAppealQueue } from '../api/appeals'
import './CommunityMap.css'

/**
 * Staff-only queue of places waiting for review.
 *
 * Defence in depth: the sidebar hides the link and Dashboard never mounts this page for
 * non-moderators, this component renders nothing without `isModerator`, and the API itself
 * answers 403 to anyone who is not staff. The API is the only check that actually counts.
 */
const FIELD_LABELS = { name: 'Name', description: 'Description', address_text: 'Address', phone: 'Phone', whatsapp: 'WhatsApp', email: 'Email', hours: 'Hours', specializations: 'Specialties', latitude: 'Latitude', longitude: 'Longitude' }
const show = (v) => (Array.isArray(v) ? (v.length ? v.join(', ') : '(none)') : v === '' || v === null || v === undefined ? '(empty)' : typeof v === 'object' ? JSON.stringify(v) : String(v))

function EditQueue() {
  const [items, setItems] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [busyId, setBusyId] = useState(null)

  useEffect(() => {
    const controller = new AbortController()
    listPlaceEdits(controller.signal)
      .then((data) => { setItems(data.results); setLoading(false) })
      .catch((err) => { if (err.name !== 'AbortError') { setError(err.message); setLoading(false) } })
    return () => controller.abort()
  }, [])

  async function decide(edit, accept) {
    setBusyId(edit.id); setError(null)
    try {
      await (accept ? acceptPlaceEdit(edit.id) : rejectPlaceEdit(edit.id))
      setItems((current) => current.filter((e) => e.id !== edit.id))
    } catch (err) {
      setError(err.message)
    } finally {
      setBusyId(null)
    }
  }

  return (
    <>
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading ? <p className="cm-muted">Loading…</p> : items.length === 0 ? <p className="cm-muted">No pending suggestions.</p> : (
        <ul className="cm-queue">
          {items.map((edit) => (
            <li key={edit.id}>
              <div>
                <strong>{edit.place_name}</strong>
                <small>suggested by {edit.proposed_by_name} · {new Date(edit.created_at).toLocaleString('en-GB')}</small>
                {edit.note && <p>“{edit.note}”</p>}
                <table className="cm-diff">
                  <tbody>
                    {Object.keys(edit.changes).map((key) => (
                      <tr key={key}>
                        <th scope="row">{FIELD_LABELS[key] ?? key}</th>
                        <td className="old">{show(edit.current[key])}</td>
                        <td className="new">{show(edit.changes[key])}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              <div className="cm-row">
                <button type="button" disabled={busyId === edit.id} onClick={() => decide(edit, true)}>Accept</button>
                <button type="button" className="ghost danger" disabled={busyId === edit.id} onClick={() => decide(edit, false)}>Reject</button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </>
  )
}

const ACTION_LABELS = {
  'place.edit_accept': 'Accepted place edit',
  'place.edit_reject': 'Rejected place edit',
  'place.approve': 'Approved place',
  'place.hide': 'Hid place',
  'review.hide': 'Hid review',
  'road_report.hide': 'Hid road report',
  'road_report.autohide': 'Road report auto-hidden',
  'flag.actioned': 'Closed flags (content hidden)',
  'flag.dismissed': 'Dismissed flags',
}

function PhotoQueue() {
  const [items, setItems] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [busyId, setBusyId] = useState(null)

  useEffect(() => {
    const controller = new AbortController()
    listPendingPictures(controller.signal)
      .then((rows) => { setItems(rows); setError(null) })
      .catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
      .finally(() => setLoading(false))
    return () => controller.abort()
  }, [])

  async function decide(picture, action) {
    setBusyId(picture.id); setError(null)
    try {
      await reviewPicture(picture.id, action)
      setItems((current) => current.filter((p) => p.id !== picture.id))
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
        <p className="cm-muted">No pictures waiting for review.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((pic) => (
            <li key={pic.id}>
              <a href={pic.url} target="_blank" rel="noreferrer">{pic.kind === 'video' ? '▶ ' : ''}<img src={pic.thumb_url} alt="" width="120" height="90" style={{ objectFit: 'cover', borderRadius: 8 }} /></a>
              <div>
                <strong>{pic.purpose} picture</strong>
                <small>from {pic.owner}{pic.taken_on_site ? ' · taken on site' : ''}</small>
              </div>
              <div className="cm-row">
                <button type="button" className="ghost" disabled={busyId === pic.id} onClick={() => decide(pic, 'approve')}>Approve</button>
                <button type="button" className="ghost danger" disabled={busyId === pic.id} onClick={() => decide(pic, 'hide')}>Reject</button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </>
  )
}

const HIDDEN_LABELS = { place: 'Place', review: 'Review', road_report: 'Road report' }

function HiddenQueue() {
  const [items, setItems] = useState([])
  const [pictures, setPictures] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [busy, setBusy] = useState(null)

  useEffect(() => {
    const controller = new AbortController()
    Promise.all([listHiddenContent(controller.signal), listHiddenPictures(controller.signal)])
      .then(([content, pics]) => { setItems(content.results); setPictures(pics); setError(null) })
      .catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
      .finally(() => setLoading(false))
    return () => controller.abort()
  }, [])

  async function restore(item) {
    setBusy(item.target_id); setError(null)
    try {
      await restoreContent(item.target_type, item.target_id)
      setItems((current) => current.filter((i) => i.target_id !== item.target_id))
    } catch (err) { setError(err.message) } finally { setBusy(null) }
  }

  async function restorePicture(pic) {
    setBusy(pic.id); setError(null)
    try {
      await reviewPicture(pic.id, 'approve')
      setPictures((current) => current.filter((p) => p.id !== pic.id))
    } catch (err) { setError(err.message) } finally { setBusy(null) }
  }

  return (
    <>
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading ? <p className="cm-muted">Loading…</p> : items.length + pictures.length === 0 ? (
        <p className="cm-muted">Nothing is hidden.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((item) => (
            <li key={`${item.target_type}-${item.target_id}`}>
              <div>
                <strong>{item.label}</strong>
                <small>{HIDDEN_LABELS[item.target_type] ?? item.target_type}{item.detail ? ` · ${item.detail}` : ''}{item.expired ? ' · already expired' : ''}</small>
              </div>
              <div className="cm-row">
                <button type="button" className="ghost" disabled={busy === item.target_id} onClick={() => restore(item)}>Unhide</button>
              </div>
            </li>
          ))}
          {pictures.map((pic) => (
            <li key={pic.id}>
              <a href={pic.url} target="_blank" rel="noreferrer">{pic.kind === 'video' ? '▶ ' : ''}<img src={pic.thumb_url} alt="" width="120" height="90" style={{ objectFit: 'cover', borderRadius: 8 }} /></a>
              <div>
                <strong>Hidden {pic.kind === 'video' ? 'video' : 'picture'}</strong>
                <small>{pic.purpose} · from {pic.owner}</small>
              </div>
              <div className="cm-row">
                <button type="button" className="ghost" disabled={busy === pic.id} onClick={() => restorePicture(pic)}>Unhide</button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </>
  )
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

function AppealQueue() {
  const [items, setItems] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [busyId, setBusyId] = useState(null)
  const [replies, setReplies] = useState({})

  useEffect(() => {
    const controller = new AbortController()
    listAppealQueue(controller.signal)
      .then((data) => { setItems(data.results); setLoading(false) })
      .catch((err) => { if (err.name !== 'AbortError') { setError(err.message); setLoading(false) } })
    return () => controller.abort()
  }, [])

  async function decide(appeal, decision) {
    setBusyId(appeal.id); setError(null)
    try {
      await decideAppeal(appeal.id, decision, (replies[appeal.id] ?? '').trim())
      setItems((current) => current.filter((a) => a.id !== appeal.id))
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
        <p className="cm-muted">No open appeals.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((a) => (
            <li key={a.id}>
              <div>
                <strong>{a.label}</strong>
                <small>{a.target_type.replace('_', ' ')} · appeal from {a.user_name ?? a.user ?? 'author'} · {new Date(a.created_at).toLocaleString('en-GB')}</small>
                <p>“{a.message}”</p>
                <textarea rows={2} maxLength={500} placeholder="Reply to the person (required to deny)" value={replies[a.id] ?? ''} onChange={(e) => setReplies((r) => ({ ...r, [a.id]: e.target.value }))} />
              </div>
              <div className="cm-row">
                <button type="button" disabled={busyId === a.id} onClick={() => decide(a, 'restore')}>Restore</button>
                <button type="button" className="ghost danger" disabled={busyId === a.id} onClick={() => decide(a, 'deny')}>Deny</button>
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
          <h2 id="mod-title">{{ places: 'Places to review', edits: 'Suggested edits', flags: 'Flagged content', photos: 'Pictures and videos', hidden: 'Hidden content', appeals: 'Appeals', activity: 'Activity' }[tab]}</h2>
        </div>
        <div className="cm-head-actions">
          <button type="button" className="ghost" onClick={() => load()}>Refresh</button>
        </div>
      </header>

      <div className="cm-chips" role="tablist" aria-label="Moderation sections">
        {[['places', 'New places'], ['edits', 'Edits'], ['flags', 'Flags'], ['photos', 'Photos'], ['hidden', 'Hidden'], ['appeals', 'Appeals'], ['activity', 'Activity']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={tab === key} className={tab === key ? 'on' : ''} onClick={() => setTab(key)}>{label}</button>
        ))}
      </div>

      {tab === 'edits' && <EditQueue />}
      {tab === 'flags' && <FlagQueue />}
      {tab === 'photos' && <PhotoQueue />}
      {tab === 'hidden' && <HiddenQueue />}
      {tab === 'appeals' && <AppealQueue />}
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
