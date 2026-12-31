import { useCallback, useEffect, useState } from 'react'
import { fetchNotifications, markRead, removeNotification, SCREEN_TAB } from '../api/notifications'
import DetailsDialog from '../components/DetailsDialog'
import './Contributions.css'

const TAGS = { billing: 'Billing', plan: 'Plan', reminder: 'Reminder', moderation: 'Community', appeal: 'Appeal', welcome: 'Welcome', system: 'Announcement' }
const LINK_LABEL = { contributions: 'View in My contributions', billing: 'Open billing', maintenance: 'Open services', map: 'Open map', appeals: 'Open appeals' }

/** The full inbox. Items only link to where the work happens (e.g. My contributions); nothing is handled here. */
export default function Inbox() {
  const [items, setItems] = useState([])
  const [filter, setFilter] = useState('all')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(true)
  const [preview, setPreview] = useState(null)

  const load = useCallback(async () => {
    try { setItems((await fetchNotifications({ limit: 200 })).results); setError('') } catch (err) { setError(err.message) } finally { setLoading(false) }
  }, [])
  useEffect(() => { const t = setTimeout(load, 0); return () => clearTimeout(t) }, [load])

  const shown = items.filter((n) => filter === 'all' || (filter === 'unread' ? !n.read : n.kind === filter))

  function view(n) {
    setPreview(n)
    if (!n.read) { setItems((l) => l.map((x) => (x.id === n.id ? { ...x, read: true } : x))); markRead([n.id]).catch(() => {}) }
  }

  function open(n) {
    if (!n.read) { setItems((l) => l.map((x) => (x.id === n.id ? { ...x, read: true } : x))); markRead([n.id]).catch(() => {}) }
    const tab = SCREEN_TAB[n.data?.screen]
    if (tab) window.dispatchEvent(new CustomEvent('fm:goto-tab', { detail: tab }))
  }

  return (
    <section className="cm-view" aria-labelledby="ib-title">
      <header className="cm-head"><div><p className="cm-eyebrow">MESSAGES</p><h2 id="ib-title">Inbox</h2></div>
        <div className="cm-head-actions">
          <button type="button" className="ghost" onClick={() => { setItems((l) => l.map((n) => ({ ...n, read: true }))); markRead('all').catch(() => load()) }}>Mark all read</button>
        </div></header>
      <div className="cm-chips" role="tablist" aria-label="Inbox filter">
        {[['all', 'All'], ['unread', 'Unread'], ['moderation', 'Community'], ['appeal', 'Appeals'], ['billing', 'Billing'], ['reminder', 'Reminders'], ['system', 'Announcements']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={filter === key} className={filter === key ? 'on' : ''} onClick={() => setFilter(key)}>{label}</button>
        ))}
      </div>
      {error ? <p className="cm-error" role="alert">{error}</p> : null}
      {loading ? <p className="cm-muted">Loading…</p> : !shown.length ? <p className="cm-muted">Nothing here.</p> : null}
      <ul className="ib-list">
        {shown.map((n) => {
          const screen = n.data?.screen
          return (
            <li key={n.id} className={`ib-item${n.read ? '' : ' unread'}`}>
              <div><span className="ib-tag">{TAGS[n.kind] ?? n.kind}</span><br /><strong>{n.title}</strong></div>
              <div className="ib-actions">
                <button type="button" onClick={() => view(n)}>Preview</button>
                {SCREEN_TAB[screen] ? <button type="button" onClick={() => open(n)}>{LINK_LABEL[screen] ?? 'Open'}</button> : null}
                {!n.read ? <button type="button" className="ghost" onClick={() => open({ ...n, data: {} })}>Mark read</button> : null}
                <button type="button" className="ghost" aria-label="Delete message" onClick={() => { setItems((l) => l.filter((x) => x.id !== n.id)); removeNotification(n.id).catch(() => load()) }}>×</button>
              </div>
              {n.body ? <p>{n.body}</p> : null}
              <small>{new Date(n.created_at).toLocaleString('en-GB')}</small>
            </li>
          )
        })}
      </ul>
      {preview && (
        <DetailsDialog
          title={preview.title}
          subtitle={`${TAGS[preview.kind] ?? preview.kind} · ${new Date(preview.created_at).toLocaleString('en-GB')}`}
          onClose={() => setPreview(null)}
          rows={[{ label: 'Message', value: preview.body || 'No further details.' }]}
          actions={[
            ...(SCREEN_TAB[preview.data?.screen] ? [{ label: LINK_LABEL[preview.data.screen] ?? 'Open', onClick: () => open(preview) }] : []),
            { label: 'Delete', danger: true, onClick: () => { setItems((l) => l.filter((x) => x.id !== preview.id)); removeNotification(preview.id).catch(() => load()) } },
          ]}
        />
      )}
    </section>
  )
}
