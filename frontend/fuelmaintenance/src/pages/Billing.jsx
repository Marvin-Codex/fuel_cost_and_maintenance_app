import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'

import { cancelDowngrade, fetchBilling, fetchProofUrl, scheduleDowngrade, submitPayment } from '../api/billing'
import './Billing.css'

const FEATURE_LABELS = {
  'predictions.use': 'Fuel predictions',
  'analytics.export': 'Report export (PDF/CSV)',
  'costs.view': 'Cost dashboard & vehicle comparison',
  'fuel.alerts': 'Fuel anomaly alerts',
  'trips.share': 'Trip sharing links',
  'reminders.push': 'Push reminders',
  'telemetry.manage': 'OBD / telemetry gateway',
  'members.manage': 'Team members',
}
const LIMIT_LABELS = { vehicles: 'Vehicles', members: 'Members', devices: 'Telemetry devices', share_links: 'Active share links', drivers: 'Assigned drivers' }

const money = (amount, currency) => `${currency} ${Number(amount).toLocaleString()}`
const day = (iso) => (iso ? new Date(iso).toLocaleDateString(undefined, { day: 'numeric', month: 'short', year: 'numeric' }) : '—')
const limitText = (value) => (value === null || value === undefined ? 'Unlimited' : value)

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
        } catch { /* a missing image is not worth an error */ }
      }
    })()
    return () => { alive = false; made.forEach((url) => URL.revokeObjectURL(url)) }
  }, [request.id, request.proofs])
  if (!request.proofs.length) return null
  return (
    <div className="bill-proofs">
      {request.proofs.map((p) => (urls[p] ? <a key={p} href={urls[p]} target="_blank" rel="noreferrer"><img src={urls[p]} alt={`Payment proof ${p + 1}`} /></a> : <span key={p} className="bill-proof-ph" />))}
    </div>
  )
}

function PayForm({ plan, pay, onDone, onCancel }) {
  const [months, setMonths] = useState(1)
  const [phone, setPhone] = useState('')
  const [reference, setReference] = useState('')
  const [amountPaid, setAmountPaid] = useState('')
  const [note, setNote] = useState('')
  const [files, setFiles] = useState([])
  const [busy, setBusy] = useState(false)
  // Set by the sign-up page: shown once on the first visit after registering.
  const [welcome] = useState(() => {
    try {
      const raw = sessionStorage.getItem('fuelmaintenance.welcome')
      if (!raw) return null
      sessionStorage.removeItem('fuelmaintenance.welcome')
      return JSON.parse(raw)
    } catch { return null }
  })
  const [error, setError] = useState('')
  const previews = useMemo(() => files.map((f) => URL.createObjectURL(f)), [files])
  useEffect(() => () => previews.forEach((u) => URL.revokeObjectURL(u)), [previews])

  function addFiles(list) {
    const next = [...files, ...Array.from(list)].slice(0, 5)
    setFiles(next)
  }

  async function submit(event) {
    event.preventDefault()
    setBusy(true)
    setError('')
    try {
      await submitPayment({ plan: plan.key, months, payerPhone: phone, amountPaid, reference, note, images: files })
      onDone()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="bill-form" onSubmit={submit}>
      <h3>Pay for {plan.name}</h3>
      <ol className="bill-steps">
        <li>Send <strong>{money(plan.monthly * months, plan.currency)}</strong> by mobile money to <strong className="bill-number">{pay.number || 'the number the administrator will provide'}</strong>{pay.name ? <> ({pay.name})</> : null}.</li>
        <li>Fill in the details below and attach up to 5 screenshots of the payment message.</li>
        <li>We check it and activate your package. You will see the result here and get a notification.</li>
      </ol>
      <label>Months
        <select value={months} onChange={(e) => setMonths(Number(e.target.value))}>
          {[1, 2, 3, 6, 12].map((m) => <option key={m} value={m}>{m} {m === 1 ? 'month' : 'months'} — {money(plan.monthly * m, plan.currency)}</option>)}
        </select>
      </label>
      <label>Phone number you paid from
        <input value={phone} onChange={(e) => setPhone(e.target.value)} inputMode="tel" required minLength={7} maxLength={32} placeholder="07…" />
      </label>
      <label>Amount you sent ({plan.currency})
        <input value={amountPaid} onChange={(e) => setAmountPaid(e.target.value)} inputMode="decimal" required placeholder={String(plan.monthly * months)} />
      </label>
      <label>Transaction reference / ID
        <input value={reference} onChange={(e) => setReference(e.target.value)} required minLength={4} maxLength={64} />
      </label>
      <label>Note (optional)
        <input value={note} onChange={(e) => setNote(e.target.value)} maxLength={300} />
      </label>
      <div>
        <label className="bill-file">Payment screenshots ({files.length}/5)
          <input type="file" accept="image/*" multiple disabled={files.length >= 5} onChange={(e) => { addFiles(e.target.files); e.target.value = '' }} />
        </label>
        <div className="bill-proofs">
          {previews.map((url, i) => (
            <span key={url} className="bill-thumb"><img src={url} alt={`Selected ${i + 1}`} /><button type="button" aria-label="Remove image" onClick={() => setFiles(files.filter((_, n) => n !== i))}>×</button></span>
          ))}
        </div>
      </div>
      {welcome ? (
        <div className="bill-welcome" role="status">
          <strong>Account created. You are signed in.</strong>
          <p>
            You are on the <strong>Free</strong> package for now.
            {welcome.plan
              ? <> <strong>{welcome.plan}</strong> starts once you have paid below and the payment has been confirmed.</>
              : <> You can upgrade any time below; a paid package starts once the payment is confirmed.</>}
          </p>
        </div>
      ) : null}
      {error ? <p className="bill-error" role="alert">{error}</p> : null}
      <div className="bill-actions">
        <button type="button" className="upgrade-ghost" onClick={onCancel}>Cancel</button>
        <button className="upgrade-btn" disabled={busy}>{busy ? 'Sending…' : 'Submit payment'}</button>
      </div>
    </form>
  )
}

export default function Billing({ onBack }) {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [choice, setChoice] = useState(null)
  const [busy, setBusy] = useState(false)

  const load = useCallback(async () => {
    try {
      setData(await fetchBilling())
      setError('')
    } catch (err) {
      setError(err.message)
    }
  }, [])
  useEffect(() => { load() }, [load])

  useEffect(() => {
    // A plan picked at sign-up is only a hint: open its payment form once.
    if (!data) return
    try {
      const wanted = localStorage.getItem('fuelmaintenance.wantedPlan')
      if (wanted) {
        localStorage.removeItem('fuelmaintenance.wantedPlan')
        const plan = data.plans.find((p) => p.key === wanted && p.purchasable && !p.is_current)
        if (plan && !data.pending) setChoice(plan)
      }
    } catch { /* storage may be unavailable */ }
  }, [data])

  async function act(fn) {
    setBusy(true)
    try { await fn(); await load() } catch (err) { setError(err.message) } finally { setBusy(false) }
  }

  if (!data) return <section className="billing"><p>{error || 'Loading…'}</p></section>
  const { plan, pending } = data
  const paid = plan.monthly > 0 || data.expires_at

  return (
    <section className="billing">
      <header className="bill-head">
        {onBack ? <button type="button" className="upgrade-ghost" onClick={onBack}>← Back</button> : null}
        <h2>Billing</h2>
      </header>
      {error ? <p className="bill-error" role="alert">{error}</p> : null}

      <div className="bill-card bill-current">
        <div>
          <span className="bill-kicker">Current package</span>
          <h3>{plan.name}</h3>
          {data.expires_at
            ? <p>Active until <strong>{day(data.expires_at)}</strong>{data.days_left !== null ? ` · ${data.days_left} day${data.days_left === 1 ? '' : 's'} left` : ''}</p>
            : <p>{paid ? 'No expiry date.' : 'Free package.'}</p>}
          {data.scheduled_plan ? <p className="bill-warn">Will move to <strong>{data.scheduled_plan}</strong> when this period ends. Your data stays; vehicles beyond the new limit become read-only.</p> : null}
        </div>
        <div className="bill-actions">
          {data.scheduled_plan
            ? <button className="upgrade-ghost" disabled={busy} onClick={() => act(cancelDowngrade)}>Keep my package</button>
            : data.expires_at ? <button className="upgrade-ghost" disabled={busy} onClick={() => { if (window.confirm('Do not renew, and move to the free package when this period ends?')) act(scheduleDowngrade) }}>Downgrade to Free</button> : null}
        </div>
      </div>

      <div className="bill-card">
        <h3>Usage</h3>
        <ul className="bill-limits">
          {Object.entries(data.limits).map(([key, v]) => (
            <li key={key}><span>{LIMIT_LABELS[key] ?? key}</span><strong>{v.used} / {limitText(v.limit)}</strong></li>
          ))}
        </ul>
      </div>

      {pending ? (
        <div className="bill-card bill-pending">
          <h3>Payment waiting for review</h3>
          <p>{pending.plan_name} · {pending.months} month(s) · {money(pending.amount, pending.currency)} · ref <code>{pending.reference}</code></p>
          <p>Sent {day(pending.created_at)}. You will be notified when it is reviewed.</p>
        </div>
      ) : null}

      {choice ? <div className="bill-card"><PayForm plan={choice} pay={data.pay} onCancel={() => setChoice(null)} onDone={() => { setChoice(null); load() }} /></div> : (
        <div className="bill-plans">
          {data.plans.map((p) => (
            <article key={p.key} className={`bill-card bill-plan${p.is_current ? ' current' : ''}`}>
              <h3>{p.name}</h3>
              <p className="bill-price">{p.contact_sales ? 'Contact us' : p.monthly > 0 ? `${money(p.monthly, p.currency)} / month` : 'Free'}</p>
              <p className="bill-desc">{p.description}</p>
              <ul>
                {Object.entries(p.limits).map(([k, v]) => <li key={k}>{limitText(v)} {String(LIMIT_LABELS[k] ?? k).toLowerCase()}</li>)}
                {p.features.filter((f) => FEATURE_LABELS[f]).map((f) => <li key={f}>{FEATURE_LABELS[f]}</li>)}
              </ul>
              {p.purchasable
                ? <button className="upgrade-btn" disabled={Boolean(pending)} onClick={() => setChoice(p)}>{p.is_current ? 'Renew' : 'Choose'}</button>
                : p.contact_sales ? <Link className="upgrade-btn" to={`/contact?plan=${encodeURIComponent(p.key)}`}>Contact sales</Link>
                : p.is_current ? <span className="bill-tag">Current</span> : null}
            </article>
          ))}
        </div>
      )}

      <div className="bill-card">
        <h3>Payments</h3>
        {data.requests.length === 0 ? <p className="bill-muted">No payments yet.</p> : data.requests.map((r) => (
          <div key={r.id} className="bill-row">
            <div><strong>{r.plan_name}</strong> · {r.months} mo · {money(r.amount, r.currency)} <span className={`bill-status ${r.status}`}>{r.status}</span></div>
            <small>{day(r.created_at)} · ref {r.reference}</small>
            {r.review_message ? <p className={r.status === 'rejected' ? 'bill-error' : 'bill-muted'}>{r.review_message}</p> : null}
            <Proofs request={r} />
          </div>
        ))}
      </div>

      <div className="bill-card">
        <h3>Package history</h3>
        {data.history.length === 0 ? <p className="bill-muted">No changes yet.</p> : data.history.map((c) => (
          <div key={c.id} className="bill-row">
            <div><strong>{c.kind_label}</strong>{c.from_plan || c.to_plan ? <> · {c.from_plan ?? '—'} → {c.to_plan ?? '—'}</> : null}</div>
            <small>{day(c.created_at)}{c.expires_at ? ` · until ${day(c.expires_at)}` : ''}</small>
            {c.note ? <p className="bill-muted">{c.note}</p> : null}
          </div>
        ))}
      </div>
    </section>
  )
}
