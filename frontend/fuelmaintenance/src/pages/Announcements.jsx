import { useEffect, useState } from 'react'
import { announce } from '../api/notifications'
import { authenticatedFetch } from '../api/auth'
import './CommunityMap.css'

/** Super-admin only (the API answers 403 to anyone else): broadcast a message to every user's inbox. */
export default function Announcements() {
  const [title, setTitle] = useState('')
  const [body, setBody] = useState('')
  const [history, setHistory] = useState([])
  const [busy, setBusy] = useState(false)
  const [note, setNote] = useState('')
  const [error, setError] = useState('')

  async function loadHistory() {
    try {
      const res = await authenticatedFetch('/api/v1/notifications/announcements/')
      if (res.ok) setHistory((await res.json()).results ?? [])
    } catch { /* offline */ }
  }
  useEffect(() => { const t = setTimeout(loadHistory, 0); return () => clearTimeout(t) }, [])

  async function send(event) {
    event.preventDefault()
    if (!window.confirm('Send this to every active user?')) return
    setBusy(true); setError(''); setNote('')
    try {
      const sent = await announce(title.trim(), body.trim())
      setNote(`Sent to ${sent.recipients ?? 'all'} users.`)
      setTitle(''); setBody('')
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
      <form className="cm-queue" onSubmit={send} style={{ display: 'grid', gap: 10, maxWidth: 560 }}>
        <input value={title} onChange={(e) => setTitle(e.target.value)} maxLength={140} placeholder="Title" required />
        <textarea value={body} onChange={(e) => setBody(e.target.value)} maxLength={500} rows={4} placeholder="Message" />
        <div><button type="submit" disabled={busy || title.trim().length < 3}>Send to everyone</button></div>
        {note && <p role="status">{note}</p>}
        {error && <p className="cm-error" role="alert">{error}</p>}
      </form>
      <h3>Sent</h3>
      {history.length === 0 ? <p className="cm-muted">Nothing sent yet.</p> : (
        <ul className="cm-queue">
          {history.map((a) => (
            <li key={a.id}><div><strong>{a.title}</strong><small>{new Date(a.created_at).toLocaleString('en-GB')} · {a.recipients} recipients</small>{a.body && <p>{a.body}</p>}</div></li>
          ))}
        </ul>
      )}
    </section>
  )
}
