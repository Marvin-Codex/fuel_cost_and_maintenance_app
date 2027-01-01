import './Contributions.css'
import { useState } from 'react'
import { FLAG_REASONS, acceptPlaceEdit, listAuditLog, listFlags, listHiddenContent, restoreContent, listPlaceEdits, rejectPlaceEdit, resolveFlag } from '../api/map'
import { decideAppeal, listAppealQueue } from '../api/appeals'
import { listSubmissions, reviewSubmission } from '../api/contributions'
import ItemHistory from '../components/ItemHistory'
import LiveContent from '../components/LiveContent'
import { Pager, QueueBar, useQueryState, useServerList } from '../components/QueueTools'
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
  const [query, patch, goto] = useQueryState({ sort: 'oldest' })
  const { data, items, loading, error: loadError, setItems, reload } = useServerList(fetchEdits, query)
  const [actionError, setError] = useState(null)
  const error = actionError ?? loadError
  const [busyId, setBusyId] = useState(null)

  async function decide(edit, accept) {
    setBusyId(edit.id); setError(null)
    try {
      await (accept ? acceptPlaceEdit(edit.id) : rejectPlaceEdit(edit.id))
      setItems((current) => current.filter((e) => e.id !== edit.id)); reload()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusyId(null)
    }
  }

  return (
    <>
      <QueueBar query={query} onChange={patch} placeholder="Search place or suggester…" sorts={[['oldest', 'Oldest first'], ['newest', 'Newest first']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? <p className="cm-muted">No pending suggestions.</p> : (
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
      <Pager data={data} onPage={goto} />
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
  'user.suspend': 'Suspended account',
  'user.password_reset': 'Reset password',
  'user.unsuspend': 'Lifted account suspension',
  'place.edit': 'Edited place',
  'place.delete': 'Deleted place',
  'road_report.edit': 'Edited road report',
  'road_report.delete': 'Deleted road report',
  'road_report.autohide': 'Road report auto-hidden',
  'flag.actioned': 'Closed flags (content hidden)',
  'flag.dismissed': 'Dismissed flags',
}

const toParams = (query, extra = {}) => ({ q: query.q, sort: query.sort, page: query.page, ...extra })
const fetchEdits = (query, signal) => listPlaceEdits(signal, toParams(query))
const fetchFlags = (query, signal) => listFlags(signal, toParams(query, { target_type: query.filter, reason: query.reason }))
const fetchAppeals = (query, signal) => listAppealQueue(signal, toParams(query, { status: query.filter || 'open', type: query.type }))
const fetchAudit = (query, signal) => listAuditLog(signal, toParams(query, { action: query.filter }))
const fetchHidden = (query, signal) => listHiddenContent(signal, toParams(query, { type: query.filter }))
const fetchSubmissions = (query, signal) => listSubmissions(signal, toParams(query, { type: query.filter, kind: query.kind }))
const TARGET_TYPES = [['', 'All types'], ['place', 'Places'], ['review', 'Reviews'], ['road_report', 'Road reports']]
const HIDDEN_TYPES = [...TARGET_TYPES, ['media', 'Pictures and videos']]

const fmtDate = (v) => new Date(v).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })

const HIDDEN_LABELS = { place: 'Place', review: 'Review', road_report: 'Road report', media: 'Media' }

function HiddenQueue() {
  const [query, patch, goto] = useQueryState({ sort: 'newest' })
  const { data, items, loading, error: loadError, setItems, reload } = useServerList(fetchHidden, query)
  const [actionError, setError] = useState(null)
  const error = actionError ?? loadError
  const [busy, setBusy] = useState(null)
  const [historyFor, setHistoryFor] = useState(null)

  async function restore(item) {
    setBusy(item.target_id); setError(null)
    try {
      await restoreContent(item.target_type, item.target_id)
      setItems((current) => current.filter((i) => i.target_id !== item.target_id)); reload()
    } catch (err) { setError(err.message) } finally { setBusy(null) }
  }

  return (
    <>
      <QueueBar query={query} onChange={patch} placeholder="Search hidden content…" filters={[{ key: 'filter', label: 'Type', options: HIDDEN_TYPES }]} sorts={[['newest', 'Newest first'], ['oldest', 'Oldest first'], ['label', 'Name A–Z']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
        <p className="cm-muted">Nothing is hidden.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((item) => (
            <li key={`${item.target_type}-${item.target_id}`}>
              {item.thumb_url ? <a href={item.url} target="_blank" rel="noreferrer">{item.kind === 'video' ? '▶ ' : ''}<img src={item.thumb_url} alt="" width="120" height="90" style={{ objectFit: 'cover', borderRadius: 8 }} /></a> : null}
              <div>
                <strong>{item.label}</strong>
                <small>{HIDDEN_LABELS[item.target_type] ?? item.target_type}{item.detail ? ` · ${item.detail}` : ''}{item.expired ? ' · already expired' : ''}</small>
                {item.parent ? <small>On: <strong>{item.parent}</strong> ({item.parent_type === 'place' ? 'place' : 'road report'})</small> : null}
                {item.uploaded_at ? <small>Uploaded {fmtDate(item.uploaded_at)} · {item.label.split(' ')[0]} {item.decided_at ? fmtDate(item.decided_at) : '(date not recorded)'}</small> : null}
                {item.note ? <small>Reason: {item.note}</small> : null}
              </div>
              <div className="cm-row">
                {(item.target_type === 'media' ? item.parent_id : item.target_type !== 'review') ? (
                  <button type="button" className="ghost" onClick={() => setHistoryFor(item.target_type === 'media' ? { type: item.parent_type, id: item.parent_id } : { type: item.target_type, id: item.target_id })}>History</button>
                ) : null}
                <button type="button" className="ghost" disabled={busy === item.target_id} onClick={() => restore(item)}>Unhide</button>
              </div>
            </li>
          ))}
        </ul>
      )}
      {historyFor ? <ItemHistory type={historyFor.type} id={historyFor.id} onClose={() => setHistoryFor(null)} /> : null}
      <Pager data={data} onPage={goto} />
    </>
  )
}

function FlagQueue() {
  const [query, patch, goto] = useQueryState({ sort: 'newest' })
  const { data, items, loading, error: loadError, setItems, reload } = useServerList(fetchFlags, query)
  const [actionError, setError] = useState(null)
  const error = actionError ?? loadError
  const [busyId, setBusyId] = useState(null)
  const [historyFor, setHistoryFor] = useState(null)

  async function decide(flag, action) {
    setBusyId(flag.id); setError(null)
    try {
      await resolveFlag(flag.id, action)
      // One decision closes every open flag on the same item.
      setItems((current) => current.filter((f) => !(f.target_type === flag.target_type && f.target_id === flag.target_id))); reload()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusyId(null)
    }
  }

  return (
    <>
      <QueueBar query={query} onChange={patch} placeholder="Search notes, reporter or id…" filters={[{ key: 'filter', label: 'Type', options: TARGET_TYPES }, { key: 'reason', label: 'Reason', options: [['', 'Any reason'], ...FLAG_REASONS.map((r) => [r.value, r.label])] }]} sorts={[['newest', 'Newest first'], ['oldest', 'Oldest first']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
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
                {flag.target.exists && ['place', 'road_report'].includes(flag.target_type) ? <button type="button" className="ghost" onClick={() => setHistoryFor({ type: flag.target_type, id: flag.target_id })}>History</button> : null}
                <button type="button" className="ghost danger" disabled={busyId === flag.id} onClick={() => decide(flag, 'hide')}>Hide content</button>
                <button type="button" className="ghost" disabled={busyId === flag.id} onClick={() => decide(flag, 'dismiss')}>Dismiss</button>
              </div>
            </li>
          ))}
        </ul>
      )}
      {historyFor ? <ItemHistory type={historyFor.type} id={historyFor.id} onClose={() => setHistoryFor(null)} /> : null}
      <Pager data={data} onPage={goto} />
    </>
  )
}

function AppealQueue() {
  const [query, patch, goto] = useQueryState({ sort: 'oldest', filter: 'open' })
  const { data, items, loading, error: loadError, setItems, reload } = useServerList(fetchAppeals, query)
  const [actionError, setError] = useState(null)
  const error = actionError ?? loadError
  const [busyId, setBusyId] = useState(null)
  const [replies, setReplies] = useState({})

  async function decide(appeal, decision) {
    setBusyId(appeal.id); setError(null)
    try {
      await decideAppeal(appeal.id, decision, (replies[appeal.id] ?? '').trim())
      setItems((current) => current.filter((a) => a.id !== appeal.id)); reload()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusyId(null)
    }
  }

  return (
    <>
      <QueueBar query={query} onChange={patch} placeholder="Search label, message or person…" filters={[{ key: 'filter', label: 'Status', options: [['open', 'Open'], ['restored', 'Accepted'], ['denied', 'Declined'], ['all', 'All']] }, { key: 'type', label: 'Type', options: [['', 'All types'], ['place', 'Places'], ['road_report', 'Road reports'], ['review', 'Reviews'], ['media', 'Pictures and videos']] }]} sorts={[['oldest', 'Oldest first'], ['newest', 'Newest first']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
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
      <Pager data={data} onPage={goto} />
    </>
  )
}

function ActivityLog() {
  const [query, patch, goto] = useQueryState({ sort: 'newest' })
  const { data, items, loading, error } = useServerList(fetchAudit, query)

  return (
    <>
      <QueueBar query={query} onChange={patch} placeholder="Search action, item or moderator…" filters={[{ key: 'filter', label: 'Action', options: [['', 'All actions'], ['place', 'Places'], ['media', 'Pictures and videos'], ['road_report', 'Road reports'], ['review', 'Reviews'], ['flag', 'Flags'], ['appeal', 'Appeals']] }]} sorts={[['newest', 'Newest first'], ['oldest', 'Oldest first']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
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
      <Pager data={data} onPage={goto} />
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
  const [showHistory, setShowHistory] = useState(false)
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
        <button type="button" className="ghost" onClick={() => setShowHistory(true)}>History</button>
        {showHistory ? <ItemHistory type={group.target_type} id={group.target_id} onClose={() => setShowHistory(false)} /> : null}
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
  const [query, patch, goto] = useQueryState({ sort: 'oldest' })
  const { data, items: groups, loading, error, reload } = useServerList(fetchSubmissions, query)
  const templates = data?.templates ?? { place: [], road_report: [], media: [] }

  return (
    <>
      <QueueBar query={query} onChange={patch} placeholder="Search name, author or details…"
        filters={[
          { key: 'filter', label: 'Type', options: [['', 'Places and reports'], ['place', 'Places'], ['road_report', 'Road reports']] },
          { key: 'kind', label: 'Needs', options: [['', 'Everything'], ['with_media', 'Has new media'], ['decision', 'Place awaiting decision']] },
        ]}
        sorts={[['oldest', 'Oldest first'], ['newest', 'Newest first'], ['most_media', 'Most new media'], ['author', 'Author A–Z']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : groups.length === 0 ? <p className="cm-muted">Nothing is waiting.</p> : (
        <ul className="cm-queue sub-list">
          {groups.map((g) => <SubmissionCard key={`${g.target_type}-${g.target_id}`} group={g} templates={templates} onDone={reload} />)}
        </ul>
      )}
      <Pager data={data} onPage={goto} />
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
          <h2 id="mod-title">{{ submissions: 'Submissions', edits: 'Suggested edits', flags: 'Flagged content', hidden: 'Hidden content', live: 'Live places and reports', appeals: 'Appeals', activity: 'Activity' }[tab]}</h2>
        </div>
      </header>

      <div className="cm-chips" role="tablist" aria-label="Moderation sections">
        {[['submissions', 'Submissions'], ['edits', 'Edits'], ['flags', 'Flags'], ['hidden', 'Hidden'], ['live', 'Live'], ['appeals', 'Appeals'], ['activity', 'Activity']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={tab === key} className={tab === key ? 'on' : ''} onClick={() => setTab(key)}>{label}</button>
        ))}
      </div>

      {tab === 'submissions' && <SubmissionQueue />}
      {tab === 'edits' && <EditQueue />}
      {tab === 'flags' && <FlagQueue />}
      {tab === 'hidden' && <HiddenQueue />}
      {tab === 'live' && <LiveContent />}
      {tab === 'appeals' && <AppealQueue />}
      {tab === 'activity' && <ActivityLog />}
    </section>
  )
}
