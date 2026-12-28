import { useCallback, useEffect, useState } from 'react'

import { fetchPayments, fetchProofUrl, reviewPayment } from '../api/billing'
import './Billing.css'

const money = (amount, currency) => `${currency} ${Number(amount).toLocaleString()}`
const when = (iso) => (iso ? new Date(iso).toLocaleString() : '—')

function Proofs({ request }) {
  const [urls, setUrls] = useState({})
  useEffect(() => {
    let alive = true
    const made = []
    ;(async () => {
      for (const position of request.proofs) {
        try {
          const url = await fetchProofUrl(request.id, position)
          made.push(url)
          if (alive) setUrls((current) => ({ ...current, [position]: url }))
        } catch { /* ignore */ }
      }
    })()
    return () => { alive = false; made.forEach((url) => URL.revokeObjectURL(url)) }
  }, [request.id, request.proofs])
  if (!request.proofs.length) return <p className="bill-muted">No screenshots attached.</p>
  return (
    <div className="bill-proofs">
      {request.proofs.map((p) => (urls[p] ? <a key={p} href={urls[p]} target="_blank" rel="noreferrer"><img src={urls[p]} alt={`Proof ${p + 1}`} /></a> : <span key={p} className="bill-proof-ph" />))}
    </div>
  )
}

function Row({ request, onChanged }) {
  const [message, setMessage] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function decide(decision) {
    if (decision === 'reject' && !message.trim()) { setError('Write the reason first — the customer will read it.'); return }
    if (decision === 'approve' && !window.confirm(`Approve ${money(request.amount, request.currency)} from ${request.user} for ${request.plan_name}?`)) return
    setBusy(true); setError('')
    try { await reviewPayment(request.id, decision, message); onChanged() } catch (err) { setError(err.message) } finally { setBusy(false) }
  }

  return (
    <article className="bill-card">
      <h3>{request.workspace} <span className={`bill-status ${request.status}`}>{request.status}</span></h3>
      <div className="pay-meta">
        <div><span>Package</span>{request.plan_name} · {request.months} mo</div>
        <div><span>Expected amount</span>{money(request.amount, request.currency)}</div>
        <div><span>Customer says they sent</span>{request.amount_paid == null ? '—' : <strong className={Number(request.amount_paid) === Number(request.amount) ? '' : 'bill-error'}>{money(request.amount_paid, request.currency)}{Number(request.amount_paid) === Number(request.amount) ? '' : ' ≠ expected'}</strong>}</div>
        <div><span>Paid from</span>{request.payer_phone}</div>
        <div><span>Reference</span><code>{request.reference}</code></div>
        <div><span>Customer</span>{request.user}{request.user_email ? ` · ${request.user_email}` : ''}</div>
        <div><span>Currently on</span>{request.current_plan}</div>
        <div><span>Sent</span>{when(request.created_at)}</div>
      </div>
      {request.note ? <p className="bill-muted">Note: {request.note}</p> : null}
      <Proofs request={request} />
      {request.status === 'pending' ? (
        <div className="pay-review">
          <textarea value={message} onChange={(e) => setMessage(e.target.value)} maxLength={500} placeholder="Message to the customer (required when rejecting)" />
          {error ? <p className="bill-error" role="alert">{error}</p> : null}
          <div className="bill-actions">
            <button className="pay-reject" disabled={busy} onClick={() => decide('reject')}>Reject</button>
            <button className="upgrade-btn" disabled={busy} onClick={() => decide('approve')}>Approve</button>
          </div>
        </div>
      ) : (
        <p className="bill-muted">{request.status === 'approved' ? 'Approved' : 'Rejected'} by {request.reviewed_by ?? '—'} · {when(request.reviewed_at)}{request.review_message ? ` — ${request.review_message}` : ''}</p>
      )}
    </article>
  )
}

/** Review queue for platform staff and superusers. The API refuses everyone else. */
export default function Payments({ onBack }) {
  const [status, setStatus] = useState('pending')
  const [data, setData] = useState(null)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    try { setData(await fetchPayments(status)); setError('') } catch (err) { setError(err.message) }
  }, [status])
  useEffect(() => { load() }, [load])

  return (
    <section className="billing">
      <header className="bill-head">
        {onBack ? <button type="button" className="upgrade-ghost" onClick={onBack}>← Back</button> : null}
        <h2>Payments</h2>
      </header>
      <div className="pay-filter">
        {['pending', 'approved', 'rejected', 'all'].map((s) => (
          <button key={s} className={status === s ? 'on' : ''} onClick={() => setStatus(s)}>
            {s}{data?.counts && s !== 'all' ? ` (${data.counts[s]})` : ''}
          </button>
        ))}
      </div>
      {error ? <p className="bill-error" role="alert">{error}</p> : null}
      {data && data.results.length === 0 ? <p className="bill-muted">Nothing here.</p> : null}
      {data?.results.map((r) => <Row key={r.id} request={r} onChanged={load} />)}
    </section>
  )
}
