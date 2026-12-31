import { useEffect, useState } from 'react'
import { announce } from '../api/notifications'
import { authenticatedFetch } from '../api/auth'
import './CommunityMap.css'
import './Announcements.css'

const CATEGORIES = [['info', 'General notice'], ['update', 'New feature / update'], ['maintenance', 'Planned maintenance'], ['urgent', 'Urgent']]
const AUDIENCES = [['all', 'Everyone (all active users)'], ['staff', 'Moderators and admins only']]
const LINKS = [['', 'No link'], ['billing', 'Billing'], ['maintenance', 'Maintenance'], ['map', 'Community map'], ['inbox', 'Inbox']]
const label = (list, key) => list.find(([k]) => k === key)?.[1] ?? key
const EMPTY = { title: '', body: '', category: 'info', audience: 'all', screen: '', push: true }

/** Super-admin only (the API answers 403 to anyone else): broadcast a message to users' inboxes. */
export default function Announcements() {
  const [form, setForm] = useState(EMPTY)
  const [history, setHistory] = useState([])
  const [busy, setBusy] = useState(false)
  const [note, setNote] = useState('')
  const [error, setError] = useState('')
  const set = (k) => (e) => setForm((f) => ({ ...f, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value }))

  async function loadHistory() {
    try {
      const res = await authenticatedFetch('/api/v1/notifications/announcements/')
      if (res.ok) setHistory((await res.json()).results ?? [])
    } catch { /* offline */ }
  }
  useEffect(() => { const t = setTimeout(loadHistory, 0); return () => clearTimeout(t) }, [])

  async function send(event) {
    event.preventDefault()
    if (!window.confirm(`Send this to ${form.audience === 'all' ? 'every active user' : 'moderators and admins'}?`)) return
    setBusy(true); setError(''); setNote('')
    try {
      const sent = await announce({ ...form, title: form.title.trim(), body: form.body.trim() })
      setNote(`Sent to ${sent.recipients ?? 'all'} users.`)
      setForm(EMPTY)
      loadHistory()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="dashboard-content super-admin-content cm-view" aria-labelledby="ann-title">
      <header className="cm-head"><div><p className="cm-eyebrow">PLATFORM</p><h2 id="ann-title">Announcements</h2></div></header>
      <div className="an-grid">
        <form className="an-card an-form" onSubmit={send}>
          <h3>New announcement</h3>
          <label className="an-field">Title
            <input value={form.title} onChange={set('title')} maxLength={140} placeholder="e.g. Scheduled maintenance on Sunday" required />
          </label>
          <label className="an-field">Message
            <textarea value={form.body} onChange={set('body')} maxLength={500} rows={5} placeholder="What should people know?" />
            <span className="an-count">{form.body.length}/500</span>
          </label>
          <div className="an-row">
            <label className="an-field">Type
              <select value={form.category} onChange={set('category')}>{CATEGORIES.map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select>
            </label>
            <label className="an-field">Send to
              <select value={form.audience} onChange={set('audience')}>{AUDIENCES.map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select>
            </label>
          </div>
          <label className="an-field">Tapping it opens
            <select value={form.screen} onChange={set('screen')}>{LINKS.map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select>
          </label>
          <label className="an-check"><input type="checkbox" checked={form.push} onChange={set('push')} /> Also send as a phone notification (people who muted announcements won't get it)</label>
          <div><button className="an-send" type="submit" disabled={busy || form.title.trim().length < 3}>{busy ? 'Sending…' : 'Send announcement'}</button></div>
          {note && <p className="an-ok" role="status">{note}</p>}
          {error && <p className="an-err" role="alert">{error}</p>}
        </form>
        <div className="an-card">
          <h3>Preview</h3>
          <div className={`an-prev is-${form.category}`}>
            <strong>{form.title.trim() || 'Your title appears here'}</strong>
            <p>{form.body.trim() || 'Your message appears here.'}</p>
          </div>
          <p className="an-meta">{label(CATEGORIES, form.category)} · {label(AUDIENCES, form.audience)} · {form.screen ? `opens ${label(LINKS, form.screen)}` : 'no link'} · {form.push ? 'with push' : 'inbox only'}</p>
        </div>
      </div>
      <div className="an-card" style={{ marginTop: 20 }}>
        <h3>Sent</h3>
        {history.length === 0 ? <p className="cm-muted">Nothing sent yet.</p> : (
          <ul className="an-hist">
            {history.map((a) => (
              <li key={a.id}>
                <b>{a.title}</b><span className={`an-tag ${a.category}`}>{label(CATEGORIES, a.category)}</span>
                {a.body && <p style={{ margin: '4px 0' }}>{a.body}</p>}
                <small className="cm-muted">{new Date(a.created_at).toLocaleString('en-GB')} · {a.recipients} recipients · {a.audience === 'staff' ? 'staff only' : 'everyone'}{a.pushed ? '' : ' · inbox only'}</small>
              </li>
            ))}
          </ul>
        )}
      </div>
    </section>
  )
}
