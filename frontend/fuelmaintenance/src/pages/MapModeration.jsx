import './Contributions.css'
import { useCallback, useEffect, useState } from 'react'
import { acceptPlaceEdit, listAuditLog, listFlags, listHiddenContent, listHiddenPictures, restoreContent, reviewPicture, listPlaceEdits, rejectPlaceEdit, resolveFlag } from '../api/map'
import { decideAppeal, listAppealQueue } from '../api/appeals'
import { listSubmissions, reviewSubmission } from '../api/contributions'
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

function ReasonPicker({ templates, value, onChange, placeholder }) {
  return (
    <span className="sub-reason">
      <select value="" onChange={(e) => { if (e.target.value) onChange(e.target.value) }} aria-label="Reason templates">
        <option value="">Pick a template…</option>
        {templates.map((t) => <option key={t} value={t}>{t}</option>)}
      </select>
      <input value={value} maxLength={280} onChange={(e) => onChange(e.target.value)} placeholder={placeholder} />
    </span>
  )
}

function SubmissionCard({ group, templates, onDone }) {
  const pendingMedia = group.media.filter((m) => m.status === 'pending')
  const [decision, setDecision] = useState(group.needs_decision ? 'approve' : null)
  const [reason, setReason] = useState('')
  const [media, setMedia] = useState(() => Object.fromEntries(pendingMedia.map((m) => [m.id, { action: 'approve', reason: '' }])))
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const typeKey = group.target_type === 'place' ? 'place' : 'road_report'

  const setAll = (action, why) => setMedia(Object.fromEntries(pendingMedia.map((m) => [m.id, { action, reason: why ?? media[m.id]?.reason ?? '' }])))

  async function save() {
    setBusy(true); setError(null)
    try {
      await reviewSubmission({
        target_type: group.target_type, target_id: group.target_id, decision, reason,
        media: pendingMedia.map((m) => ({ id: m.id, ...media[m.id] })),
      })
      onDone(group)
    } catch (err) { setError(err.message) } finally { setBusy(false) }
  }

  return (
    <li className="sub-card">
      <div>
        <strong>{group.label}</strong>
        <small>{group.target_type.replace('_', ' ')} · by {group.author} · {new Date(group.created_at).toLocaleString('en-GB')}</small>
        {group.detail && <p>{group.detail}</p>}
        <a href={`https://www.openstreetmap.org/?mlat=${group.latitude}&mlon=${group.longitude}#map=18/${group.latitude}/${group.longitude}`} target="_blank" rel="noopener noreferrer">View location</a>
      </div>

      {group.target_type === 'place' && group.needs_decision && (
        <fieldset className="sub-decision">
          <legend>Place</legend>
          <label><input type="radio" name={`d-${group.target_id}`} checked={decision === 'approve'} onChange={() => setDecision('approve')} /> Approve</label>
          <label><input type="radio" name={`d-${group.target_id}`} checked={decision === 'reject'} onChange={() => setDecision('reject')} /> Reject</label>
          {decision === 'reject' && <ReasonPicker templates={templates[typeKey]} value={reason} onChange={setReason} placeholder="Reason shown to the author" />}
        </fieldset>
      )}
      {group.target_type === 'road_report' && (
        <label className="sub-hide"><input type="checkbox" checked={decision === 'reject'} onChange={(e) => setDecision(e.target.checked ? 'reject' : null)} /> Hide this report as well
          {decision === 'reject' && <ReasonPicker templates={templates.road_report} value={reason} onChange={setReason} placeholder="Reason shown to the author" />}
        </label>
      )}

      {group.media.length > 0 && (
        <>
          <div className="sub-media-head">
            <strong>Pictures and videos ({group.media.length})</strong>
            {pendingMedia.length > 1 && (
              <span>
                <button type="button" className="ghost" onClick={() => setAll('approve')}>Approve all</button>
                <button type="button" className="ghost danger" onClick={() => setAll('reject')}>Reject all</button>
              </span>
            )}
          </div>
          <div className="sub-media">
            {group.media.map((m) => {
              const choice = media[m.id]
              return (
                <div key={m.id} className={`sub-tile ${choice?.action ?? m.status}`}>
                  <a href={m.url} target="_blank" rel="noopener noreferrer"><img src={m.thumb_url} alt={m.kind === 'video' ? 'Video' : 'Picture'} loading="lazy" />{m.kind === 'video' && <span className="sub-play">▶</span>}</a>
                  <small>{m.owner} · {m.status_label}{m.review_note ? ` · ${m.review_note}` : ''}</small>
                  {choice && (
                    <>
                      <div className="sub-toggle">
                        <button type="button" className={choice.action === 'approve' ? 'on' : ''} onClick={() => setMedia((cur) => ({ ...cur, [m.id]: { ...cur[m.id], action: 'approve' } }))}>Approve</button>
                        <button type="button" className={choice.action === 'reject' ? 'on bad' : ''} onClick={() => setMedia((cur) => ({ ...cur, [m.id]: { ...cur[m.id], action: 'reject' } }))}>Reject</button>
                      </div>
                      {choice.action === 'reject' && (
                        <ReasonPicker templates={templates.media} value={choice.reason} placeholder="Reason"
                          onChange={(v) => setMedia((cur) => ({ ...cur, [m.id]: { ...cur[m.id], reason: v } }))} />
                      )}
                    </>
                  )}
                </div>
              )
            })}
          </div>
        </>
      )}
      {error && <p className="cm-error" role="alert">{error}</p>}
      <div className="cm-row"><button type="button" disabled={busy || (!decision && pendingMedia.length === 0)} onClick={save}>Save decision</button></div>
    </li>
  )
}

function SubmissionQueue() {
  const [groups, setGroups] = useState([])
  const [templates, setTemplates] = useState({ place: [], road_report: [], media: [] })
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  const load = useCallback(async (signal) => {
    try {
      const data = await listSubmissions(signal)
      setGroups(data.results); setTemplates(data.templates); setError(null)
    } catch (err) { if (err.name !== 'AbortError') setError(err.message) } finally { setLoading(false) }
  }, [])
  useEffect(() => { const c = new AbortController(); load(c.signal); return () => c.abort() }, [load])

  return (
    <>
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading ? <p className="cm-muted">Loading…</p> : groups.length === 0 ? <p className="cm-muted">Nothing is waiting.</p> : (
        <ul className="cm-queue sub-list">
          {groups.map((g) => <SubmissionCard key={`${g.target_type}-${g.target_id}`} group={g} templates={templates} onDone={() => load()} />)}
        </ul>
      )}
    </>
  )
}

export default function MapModeration({ isModerator, onBack }) {
  const [tab, setTab] = useState('submissions')
  if (!isModerator) return null
  return (
    <section className="cm-view" aria-labelledby="mod-title">
      <header className="cm-head">
        {onBack && <button type="button" className="cm-back" onClick={onBack} aria-label="Back to dashboard">←</button>}
        <div>
          <p className="cm-eyebrow">MODERATION</p>
          <h2 id="mod-title">{{ submissions: 'Submissions', edits: 'Suggested edits', flags: 'Flagged content', hidden: 'Hidden content', appeals: 'Appeals', activity: 'Activity' }[tab]}</h2>
        </div>
      </header>

      <div className="cm-chips" role="tablist" aria-label="Moderation sections">
        {[['submissions', 'Submissions'], ['edits', 'Edits'], ['flags', 'Flags'], ['hidden', 'Hidden'], ['appeals', 'Appeals'], ['activity', 'Activity']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={tab === key} className={tab === key ? 'on' : ''} onClick={() => setTab(key)}>{label}</button>
        ))}
      </div>

      {tab === 'submissions' && <SubmissionQueue />}
      {tab === 'edits' && <EditQueue />}
      {tab === 'flags' && <FlagQueue />}
      {tab === 'hidden' && <HiddenQueue />}
      {tab === 'appeals' && <AppealQueue />}
      {tab === 'activity' && <ActivityLog />}
    </section>
  )
}
