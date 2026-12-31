import { useCallback, useEffect, useState } from 'react'
import { deleteOwn, deleteOwnMedia, editOwn, myContributions, switchOwn } from '../api/contributions'
import { proposeEdit } from '../api/map'
import ItemHistory from '../components/ItemHistory'
import { createAppeal } from '../api/appeals'
import './Contributions.css'


const STATUS_CLASS = { pending: 'wait', approved: 'ok', active: 'ok', resolved: 'ok', hidden: 'bad', rejected: 'bad' }

function Appeal({ item, targetType, targetId, onSent }) {
  const [open, setOpen] = useState(false)
  const [text, setText] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function send() {
    setBusy(true); setError('')
    try {
      await createAppeal(targetType, targetId, text.trim())
      setOpen(false); setText('')
      onSent()
    } catch (err) { setError(err.message) } finally { setBusy(false) }
  }
  const a = item.appeal
  return (
    <>
      {a ? (
        <div className={`ct-appeal ${a.status}`}>
          <strong>Appeal {a.status === 'open' ? 'sent — waiting for a moderator' : a.status === 'restored' ? 'accepted' : 'declined'}</strong>
          <p>“{a.message}”</p>
          {a.response ? <p><em>Moderator:</em> {a.response}</p> : null}
        </div>
      ) : null}
      {item.can_appeal ? (open ? (
        <div className="ct-appeal-form">
          <textarea rows={3} maxLength={1000} value={text} onChange={(e) => setText(e.target.value)} placeholder="Tell the moderators why this should be restored" />
          {error ? <p className="ct-error" role="alert">{error}</p> : null}
          <div><button type="button" disabled={busy || text.trim().length < 10} onClick={send}>Send appeal</button> <button type="button" className="ghost" onClick={() => setOpen(false)}>Cancel</button></div>
        </div>
      ) : <button type="button" className="ghost" onClick={() => setOpen(true)}>{a ? 'Appeal again' : 'Appeal'}</button>) : null}
    </>
  )
}

function MediaTile({ m, onSent }) {
  const [busy, setBusy] = useState(false)
  async function remove() {
    if (!window.confirm('Remove this file? This cannot be undone.')) return
    setBusy(true)
    try { await deleteOwnMedia(m.id); onSent() } catch (err) { window.alert(err.message) } finally { setBusy(false) }
  }
  return (
    <figure className={`ct-media ${m.status}`}>
      <div className="ct-thumb">
        {m.kind === 'video' ? <span className="ct-play" aria-hidden="true">▶</span> : null}
        <img src={m.thumb_url} alt={m.kind === 'video' ? 'Video you added' : 'Picture you added'} loading="lazy" />
        <span className={`ct-chip ${STATUS_CLASS[m.status] ?? ''}`}>{m.status_label}</span>
      </div>
      {m.review_note && m.status !== 'approved' ? <figcaption>Reason: {m.review_note}</figcaption> : null}
      {m.can_delete ? <button type="button" className="ghost" disabled={busy} onClick={remove}>Remove</button> : null}
      <Appeal item={m} targetType="media" targetId={m.id} onSent={onSent} />
    </figure>
  )
}

function EditForm({ item, suggest, onDone, onCancel }) {
  const isPlace = item.target_type === 'place'
  const [form, setForm] = useState(isPlace ? { name: item.label, description: '', address_text: '', phone: '' } : { note: item.detail ?? '' })
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const set = (k) => (e) => setForm((f) => ({ ...f, [k]: e.target.value }))
  const labels = { name: 'Name', description: 'Description', address_text: 'Address', phone: 'Phone', note: 'Note' }

  async function save(e) {
    e.preventDefault()
    setBusy(true); setError('')
    try {
      const body = Object.fromEntries(Object.entries(form).filter(([, v]) => !suggest || String(v).trim() !== ''))
      if (suggest) await proposeEdit(item.target_id, { ...body, note }); else await editOwn(item.target_type, item.target_id, body)
      onDone(suggest ? 'Suggestion sent. A moderator will review it.' : 'Saved.')
    } catch (err) { setError(err.message) } finally { setBusy(false) }
  }
  return (
    <form className="ct-edit" onSubmit={save}>
      {Object.keys(form).map((k) => (
        k === 'description' || k === 'note'
          ? <label key={k}>{labels[k]}<textarea rows={2} value={form[k]} onChange={set(k)} placeholder={suggest ? 'Leave blank to keep as is' : ''} /></label>
          : <label key={k}>{labels[k]}<input value={form[k]} onChange={set(k)} placeholder={suggest ? 'Leave blank to keep as is' : ''} /></label>
      ))}
      {suggest ? <label>Why? (optional)<input value={note} onChange={(e) => setNote(e.target.value)} maxLength={280} /></label> : null}
      {error ? <p className="ct-error" role="alert">{error}</p> : null}
      <div><button type="submit" disabled={busy}>{suggest ? 'Send suggestion' : 'Save changes'}</button> <button type="button" className="ghost" onClick={onCancel}>Cancel</button></div>
    </form>
  )
}

function Card({ item, onSent }) {
  const [mode, setMode] = useState(null) // 'edit' | 'suggest'
  const [history, setHistory] = useState(false)
  const [msg, setMsg] = useState('')
  async function remove() {
    if (!window.confirm(`Permanently delete "${item.label}" and all its pictures and videos? Its history is removed too and this cannot be undone.`)) return
    try { await deleteOwn(item.target_type, item.target_id); onSent() } catch (err) { setMsg(err.message) }
  }
  async function toggle(action) {
    const text = action === 'deactivate'
      ? `Deactivate "${item.label}"? It disappears from the map but stays in your contributions, and you can reactivate it later.`
      : `Reactivate "${item.label}" and put it back on the map?`
    if (!window.confirm(text)) return
    try { await switchOwn(item.target_type, item.target_id, action); setMsg(action === 'deactivate' ? 'Deactivated.' : 'Reactivated.'); onSent() } catch (err) { setMsg(err.message) }
  }
  const declinedMedia = item.media.filter((m) => m.status === 'rejected' || m.status === 'hidden').length
  return (
    <li className="ct-card">
      <header>
        <div>
          <strong>{item.label}</strong>
          <small>{item.detail}{item.detail ? ' · ' : ''}{new Date(item.created_at).toLocaleDateString('en-GB')}{item.mine ? '' : ' · pictures you added'}</small>
        </div>
        {item.mine ? <span className={`ct-chip ${STATUS_CLASS[item.status] ?? ''}`}>{item.status_label}</span> : null}
      </header>
      {item.review_note ? <p className="ct-reason">Reason: {item.review_note}</p> : null}
      <div className="ct-actions">
        <button type="button" className="ghost" onClick={() => setHistory(true)}>Details and history</button>
        {item.can_edit ? <button type="button" className="ghost" onClick={() => setMode('edit')}>Edit</button> : null}
        {item.can_deactivate ? <button type="button" className="ghost" onClick={() => toggle('deactivate')}>Deactivate</button> : null}
        {item.can_reactivate ? <button type="button" className="ghost" onClick={() => toggle('reactivate')}>Reactivate</button> : null}
        {item.can_delete ? <button type="button" className="ghost danger" onClick={remove}>Delete</button> : null}
        {item.mine && item.locked && item.can_suggest ? <button type="button" className="ghost" onClick={() => setMode('suggest')}>Suggest an edit</button> : null}
        {item.mine && item.locked && !item.can_suggest && item.status !== 'hidden' ? <small>Editing is locked: a moderator has reviewed this.</small> : null}
      </div>
      {msg ? <p role="status">{msg}</p> : null}
      {mode ? <EditForm item={item} suggest={mode === 'suggest'} onCancel={() => setMode(null)} onDone={(m) => { setMode(null); setMsg(m); onSent() }} /> : null}
      {history ? <ItemHistory type={item.target_type} id={item.target_id} onClose={() => setHistory(false)} /> : null}
      {item.mine ? <Appeal item={item} targetType={item.target_type} targetId={item.target_id} onSent={onSent} /> : null}
      {item.media.length ? (
        <>
          <h4>Pictures and videos{declinedMedia ? ` · ${declinedMedia} not accepted` : ''}</h4>
          <div className="ct-media-grid">{item.media.map((m) => <MediaTile key={m.id} m={m} onSent={onSent} />)}</div>
        </>
      ) : null}
    </li>
  )
}

/** Everything the person has added to the community map, with its media, decisions and appeals. */
export default function Contributions() {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [tab, setTab] = useState('places')

  const load = useCallback(async (signal) => {
    try { setData(await myContributions(signal)); setError('') } catch (err) { if (err.name !== 'AbortError') setError(err.message) }
  }, [])
  useEffect(() => { const c = new AbortController(); const t = setTimeout(() => load(c.signal), 0); return () => { clearTimeout(t); c.abort() } }, [load])

  const list = data ? (tab === 'places' ? data.places : data.reports) : []
  const needsAttention = (rows) => rows.filter((i) => i.status === 'hidden' || i.media.some((m) => m.status === 'rejected' || m.status === 'hidden')).length

  return (
    <section className="cm-view ct-view" aria-labelledby="ct-title">
      <header className="cm-head"><div><p className="cm-eyebrow">COMMUNITY</p><h2 id="ct-title">My contributions</h2></div>
        <div className="cm-head-actions"><button type="button" className="ghost" onClick={() => load()}>Refresh</button></div></header>
      <div className="cm-chips" role="tablist">
        {[['places', 'Places'], ['reports', 'Road reports']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={tab === key} className={tab === key ? 'on' : ''} onClick={() => setTab(key)}>
            {label}{data && needsAttention(data[key]) ? ` · ${needsAttention(data[key])} need attention` : ''}
          </button>
        ))}
      </div>
      {error ? <p className="cm-error" role="alert">{error}</p> : null}
      {!data && !error ? <p className="cm-muted">Loading…</p> : null}
      {data && !list.length ? <p className="cm-muted">{tab === 'places' ? 'You have not added any places yet.' : 'You have not made any road reports yet.'}</p> : null}
      <ul className="ct-list">{list.map((item) => <Card key={`${item.target_type}-${item.target_id}`} item={item} onSent={() => load()} />)}</ul>
    </section>
  )
}
