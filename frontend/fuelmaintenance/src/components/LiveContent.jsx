import { useEffect, useState } from 'react'
import { REPORT_KINDS, getPlace, deactivateContent, deleteLiveContent, editLiveContent, listCategories, listLiveContent } from '../api/map'
import ItemHistory from './ItemHistory'
import { Pager, QueueBar, useQueryState, useServerList } from './QueueTools'
import './LiveContent.css'

const fetchLive = (query, signal) => listLiveContent(signal, { q: query.q, sort: query.sort, page: query.page, type: query.type, filter: query.filter })
const fmt = (v) => new Date(v).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })
const PLACE_FIELDS = [['name', 'Name'], ['description', 'Description'], ['address_text', 'Address'], ['phone', 'Phone'], ['whatsapp', 'WhatsApp'], ['email', 'Email']]

function EditDialog({ item, categories, onClose, onSaved }) {
  const isPlace = item.target_type === 'place'
  const [form, setForm] = useState(null)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const set = (k) => (e) => setForm((f) => ({ ...f, [k]: e.target.value }))

  useEffect(() => {
    // The list row is only a summary; start from the full record so nothing is blanked by accident.
    let alive = true
    const load = isPlace ? getPlace(item.target_id).then((d) => ({ name: d.name, description: d.description ?? '', address_text: d.address_text ?? '', phone: d.phone ?? '', whatsapp: d.whatsapp ?? '', email: d.email ?? '', category: d.category ?? '' }))
      : Promise.resolve({ kind: item.kind, note: item.detail ?? '' })
    load.then((f) => { if (alive) setForm(f) }).catch((err) => alive && setError(err.message))
    return () => { alive = false }
  }, [item, isPlace])

  async function save(e) {
    e.preventDefault(); setBusy(true); setError('')
    try {
      const fields = { ...form }
      if (isPlace && !fields.category) delete fields.category
      await editLiveContent(item.target_type, item.target_id, fields)
      onSaved()
    } catch (err) { setError(err.message) } finally { setBusy(false) }
  }

  return (
    <div className="lc-modal" role="dialog" aria-modal="true" aria-label="Edit" onClick={(e) => { if (e.target === e.currentTarget) onClose() }}>
      <form className="lc-card" onSubmit={save}>
        <h3>Edit {isPlace ? 'place' : 'road report'}</h3>
        {!form && !error ? <p>Loading…</p> : null}
        {form && isPlace ? (
          <>
            {PLACE_FIELDS.map(([k, label]) => (
              <label key={k}>{label}
                {k === 'description' ? <textarea rows={3} value={form[k]} onChange={set(k)} maxLength={2000} /> : <input value={form[k]} onChange={set(k)} required={k === 'name'} />}
              </label>
            ))}
            <label>Category
              <select value={form.category} onChange={set('category')}>
                <option value="">(unchanged)</option>
                {categories.map((c) => <option key={c.slug} value={c.slug}>{c.name}</option>)}
              </select>
            </label>
          </>
        ) : null}
        {form && !isPlace ? (
          <>
            <label>Type
              <select value={form.kind} onChange={set('kind')}>{REPORT_KINDS.map((k) => <option key={k.value} value={k.value}>{k.label}</option>)}</select>
            </label>
            <label>Note<textarea rows={3} value={form.note} onChange={set('note')} maxLength={280} /></label>
          </>
        ) : null}
        {error && <p className="cm-error" role="alert">{error}</p>}
        <div className="cm-row">
          <button type="submit" disabled={!form || busy}>{busy ? 'Saving…' : 'Save changes'}</button>
          <button type="button" className="ghost" onClick={onClose}>Cancel</button>
        </div>
      </form>
    </div>
  )
}

/** Staff: everything live on the community map (approved places, active road reports). */
export default function LiveContent() {
  const [query, patch, goto] = useQueryState({ sort: 'newest', type: '' })
  const { data, items, loading, error: loadError, reload } = useServerList(fetchLive, query)
  const [categories, setCategories] = useState([])
  const [historyFor, setHistoryFor] = useState(null)
  const [editing, setEditing] = useState(null)
  const [actionError, setError] = useState(null)
  const [busy, setBusy] = useState(null)
  const error = actionError ?? loadError

  useEffect(() => { listCategories().then((r) => setCategories(r.results ?? r)).catch(() => {}) }, [])

  const subOptions = query.type === 'place'
    ? [['', 'All categories'], ...categories.map((c) => [c.slug, c.name])]
    : query.type === 'road_report' ? [['', 'All report types'], ...REPORT_KINDS.map((k) => [k.value, k.label])] : null

  async function deactivate(item) {
    const reason = window.prompt(`Deactivate "${item.label}"? It is hidden from the map and its author is told. Reason (optional):`, '')
    if (reason === null) return
    setBusy(item.target_id); setError(null)
    try { await deactivateContent(item.target_type, item.target_id, reason); reload() } catch (err) { setError(err.message) } finally { setBusy(null) }
  }
  async function remove(item) {
    if (!window.confirm(`Delete "${item.label}" permanently? This also removes its reviews, votes and pictures and cannot be undone.`)) return
    setBusy(item.target_id); setError(null)
    try { await deleteLiveContent(item.target_type, item.target_id); reload() } catch (err) { setError(err.message) } finally { setBusy(null) }
  }

  const filters = [{ key: 'type', label: 'Type', options: [['', 'Places and reports'], ['place', 'Places'], ['road_report', 'Road reports']] }]
  if (subOptions) filters.push({ key: 'filter', label: 'Category', options: subOptions })

  return (
    <>
      <QueueBar query={query} onChange={(c) => patch('type' in c ? { ...c, filter: '' } : c)} placeholder="Search by name, note, type or author…"
        filters={filters} sorts={[['newest', 'Newest first'], ['oldest', 'Oldest first'], ['label', 'Name A–Z'], ['popular', 'Most reviewed / confirmed']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? (
        <p className="cm-muted">Nothing live matches.</p>
      ) : (
        <ul className="cm-queue">
          {items.map((item) => (
            <li key={`${item.target_type}-${item.target_id}`}>
              <div className="lc-main" role="button" tabIndex={0} onClick={() => setHistoryFor(item)} onKeyDown={(e) => { if (e.key === 'Enter') setHistoryFor(item) }}>
                <strong>{item.label}</strong>
                <small>
                  {item.target_type === 'place' ? `Place · ${item.kind}${item.verified ? ' · verified' : ''}` : 'Road report'}
                  {' · by '}{item.author} · {fmt(item.at)}
                </small>
                {item.detail ? <small>{item.detail}</small> : null}
                <small>
                  {item.target_type === 'place'
                    ? `${item.rating_count} review${item.rating_count === 1 ? '' : 's'}${item.rating_count ? ` · ${item.rating_avg}★` : ''}`
                    : `${item.confirm_count} confirmed · ${item.clear_count} say cleared · expires ${fmt(item.expires_at)}`}
                </small>
              </div>
              <div className="cm-row">
                <button type="button" className="ghost" onClick={() => setHistoryFor(item)}>Details</button>
                <button type="button" className="ghost" onClick={() => setEditing(item)}>Edit</button>
                <button type="button" className="ghost" disabled={busy === item.target_id} onClick={() => deactivate(item)}>Deactivate</button>
                <button type="button" className="ghost lc-danger" disabled={busy === item.target_id} onClick={() => remove(item)}>Delete</button>
              </div>
            </li>
          ))}
        </ul>
      )}
      <Pager data={data} onPage={goto} />
      {historyFor ? <ItemHistory type={historyFor.target_type} id={historyFor.target_id} onClose={() => setHistoryFor(null)} /> : null}
      {editing ? <EditDialog item={editing} categories={categories} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); reload() }} /> : null}
    </>
  )
}
