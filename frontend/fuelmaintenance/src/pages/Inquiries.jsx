import { useCallback, useEffect, useState } from 'react'

import { fetchInquiries, replyInquiry, updateInquiry } from '../api/billing'
import './Billing.css'
import './Inquiries.css'

const when = (iso) => (iso ? new Date(iso).toLocaleString() : '—')
const CHANNEL = { email: 'Email', phone: 'Phone call', whatsapp: 'WhatsApp' }
const digits = (v) => (v || '').replace(/\D/g, '')

function Row({ item, onChanged }) {
  const [open, setOpen] = useState(item.status === 'new')
  const [note, setNote] = useState(item.note)
  const [subject, setSubject] = useState(`Re: your ${item.plan ?? 'sales'} enquiry`)
  const [reply, setReply] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function run(action) {
    setBusy(true); setError('')
    try { await action(); await onChanged() } catch (err) { setError(err.message) } finally { setBusy(false) }
  }
  const wa = digits(item.phone)

  return (
    <article className={`bill-card inq inq-${item.status}`}>
      <button type="button" className="inq-head" onClick={() => setOpen((o) => !o)} aria-expanded={open}>
        <strong>{item.name}{item.organization ? ` · ${item.organization}` : ''}</strong>
        <span className={`bill-status ${item.status === 'new' ? 'pending' : item.status === 'contacted' ? 'approved' : ''}`}>{item.status}</span>
        <span className="bill-muted">{item.plan ?? 'No package'} · {when(item.created_at)}</span>
      </button>
      {open ? (
        <div className="inq-body">
          <div className="pay-meta">
            <div><span>Email</span>{item.email ? <a href={`mailto:${item.email}`}>{item.email}</a> : '—'}</div>
            <div><span>Phone</span>{item.phone ? <a href={`tel:${item.phone}`}>{item.phone}</a> : '—'}</div>
            <div><span>Prefers</span>{CHANNEL[item.preferred_channel]}</div>
            <div><span>Fleet size</span>{item.fleet_size ?? '—'}</div>
          </div>
          <p className="inq-msg">{item.message}</p>
          <div className="bill-actions">
            {item.phone ? <a className="upgrade-ghost inq-link" href={`tel:${item.phone}`}>Call</a> : null}
            {wa ? <a className="upgrade-ghost inq-link" href={`https://wa.me/${wa}`} target="_blank" rel="noreferrer">WhatsApp</a> : null}
          </div>
          {item.last_reply ? <p className="bill-muted">Replied by {item.replied_by ?? '—'} · {when(item.replied_at)}: {item.last_reply}</p> : null}
          {item.email ? (
            <div className="pay-review">
              <input className="inq-subject" value={subject} onChange={(e) => setSubject(e.target.value)} maxLength={150} aria-label="Subject" />
              <textarea value={reply} onChange={(e) => setReply(e.target.value)} maxLength={4000} placeholder="Reply by email" />
              <div className="bill-actions">
                <button className="upgrade-btn" disabled={busy || !reply.trim()} onClick={() => run(async () => { await replyInquiry(item.id, subject, reply); setReply('') })}>Send reply</button>
              </div>
            </div>
          ) : null}
          <textarea className="inq-note" value={note} onChange={(e) => setNote(e.target.value)} maxLength={2000} placeholder="Internal note (customers never see this)" />
          {error ? <p className="bill-error" role="alert">{error}</p> : null}
          <div className="bill-actions">
            <button className="upgrade-ghost" disabled={busy || note === item.note} onClick={() => run(() => updateInquiry(item.id, { note }))}>Save note</button>
            {item.status !== 'contacted' ? <button className="upgrade-ghost" disabled={busy} onClick={() => run(() => updateInquiry(item.id, { status: 'contacted' }))}>Mark contacted</button> : null}
            {item.status !== 'closed' ? <button className="upgrade-ghost" disabled={busy} onClick={() => run(() => updateInquiry(item.id, { status: 'closed' }))}>Close</button> : <button className="upgrade-ghost" disabled={busy} onClick={() => run(() => updateInquiry(item.id, { status: 'new' }))}>Reopen</button>}
          </div>
        </div>
      ) : null}
    </article>
  )
}

/** Sales enquiries from the public contact form and the apps. The API refuses everyone but platform staff. */
export default function Inquiries({ onBack }) {
  const [status, setStatus] = useState('new')
  const [q, setQ] = useState('')
  const [data, setData] = useState(null)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    try { setData(await fetchInquiries(status, q)); setError('') } catch (err) { setError(err.message) }
  }, [status, q])
  useEffect(() => { const t = setTimeout(load, q ? 250 : 0); return () => clearTimeout(t) }, [load, q])

  return (
    <section className="billing">
      <header className="bill-head">
        {onBack ? <button type="button" className="upgrade-ghost" onClick={onBack}>← Back</button> : null}
        <h2>Sales enquiries</h2>
      </header>
      <div className="pay-filter">
        {['new', 'contacted', 'closed', 'all'].map((s) => (
          <button key={s} className={status === s ? 'on' : ''} onClick={() => setStatus(s)}>
            {s}{data?.counts && s !== 'all' ? ` (${data.counts[s]})` : ''}
          </button>
        ))}
      </div>
      <input className="inq-search" type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, email, phone, company or message" aria-label="Search enquiries" />
      {error ? <p className="bill-error" role="alert">{error}</p> : null}
      {data && data.results.length === 0 ? <p className="bill-muted">Nothing here.</p> : null}
      {data?.results.map((r) => <Row key={r.id} item={r} onChanged={load} />)}
    </section>
  )
}
