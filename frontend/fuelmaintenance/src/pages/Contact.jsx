import { useEffect, useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { getPublicPlans, getSalesChannels, getStoredUser, sendSalesInquiry } from '../api/auth'
import { APP_NAME } from '../config/brand'
import ThemeToggle from '../components/ui/ThemeToggle'
import './Contact.css'

const CHANNELS = [['email', 'Email'], ['phone', 'Phone call'], ['whatsapp', 'WhatsApp']]

/** Public "talk to sales" page: a form the team answers, plus direct WhatsApp / email / phone links. */
export default function Contact() {
  const [params] = useSearchParams()
  const me = getStoredUser()
  const [channels, setChannels] = useState({ email: '', phone: '', whatsapp: '' })
  const [plans, setPlans] = useState([])
  const [form, setForm] = useState({
    name: me?.username ?? '', email: me?.email ?? '', phone: '', organization: '', plan: params.get('plan') ?? '',
    fleet_size: '', preferred_channel: 'email', message: '', website: '',
  })
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [sent, setSent] = useState(false)

  useEffect(() => {
    getSalesChannels().then(setChannels).catch(() => {})
    getPublicPlans().then((d) => setPlans(Array.isArray(d) ? d : (d.results ?? []))).catch(() => {})
  }, [])

  const set = (key) => (e) => setForm((f) => ({ ...f, [key]: e.target.value }))
  const planName = plans.find((p) => p.key === form.plan)?.name
  const chat = `Hello, I am interested in ${planName ?? 'your packages'} on ${APP_NAME}.`

  async function submit(e) {
    e.preventDefault()
    setBusy(true); setError('')
    try {
      await sendSalesInquiry({ ...form, fleet_size: form.fleet_size ? Number(form.fleet_size) : null, source: 'web' })
      setSent(true)
    } catch (err) { setError(err.message) } finally { setBusy(false) }
  }

  return (
    <main className="ct-page">
      <header className="ct-top">
        <Link to="/" className="ct-brand">{APP_NAME}</Link>
        <ThemeToggle />
      </header>
      <div className="ct-shell">
        <section className="ct-intro">
          <p className="ct-eyebrow">Contact sales</p>
          <h1>Let us set up the right package for you.</h1>
          <p>Tell us about your fleet and how to reach you. We reply by the channel you choose, usually within one working day.</p>
          <div className="ct-direct">
            {channels.whatsapp ? <a className="ct-chip" href={`https://wa.me/${channels.whatsapp}?text=${encodeURIComponent(chat)}`} target="_blank" rel="noreferrer">Chat on WhatsApp</a> : null}
            {channels.email ? <a className="ct-chip" href={`mailto:${channels.email}?subject=${encodeURIComponent(`${APP_NAME} enquiry`)}`}>{channels.email}</a> : null}
            {channels.phone ? <a className="ct-chip" href={`tel:${channels.phone}`}>Call {channels.phone}</a> : null}
          </div>
        </section>

        <section className="ct-card">
          {sent ? (
            <div className="ct-done" role="status">
              <h2>Thank you, we have your message.</h2>
              <p>We will get back to you by {CHANNELS.find(([v]) => v === form.preferred_channel)?.[1].toLowerCase()}.{form.email ? ' A confirmation is on its way to your inbox.' : ''}</p>
              <Link className="ct-btn" to="/">Back to home</Link>
            </div>
          ) : (
            <form onSubmit={submit} noValidate>
              <label>Your name *<input value={form.name} onChange={set('name')} maxLength={120} required autoComplete="name" /></label>
              <div className="ct-two">
                <label>Email<input type="email" value={form.email} onChange={set('email')} maxLength={254} autoComplete="email" /></label>
                <label>Phone / WhatsApp<input type="tel" value={form.phone} onChange={set('phone')} maxLength={32} placeholder="+256 7…" autoComplete="tel" /></label>
              </div>
              <div className="ct-two">
                <label>Company or organization<input value={form.organization} onChange={set('organization')} maxLength={160} autoComplete="organization" /></label>
                <label>Vehicles in your fleet<input type="number" min="1" value={form.fleet_size} onChange={set('fleet_size')} /></label>
              </div>
              <label>Package
                <select value={form.plan} onChange={set('plan')}>
                  <option value="">Not sure yet</option>
                  {plans.map((p) => <option key={p.key} value={p.key}>{p.name}</option>)}
                </select>
              </label>
              <fieldset className="ct-channels">
                <legend>How should we reach you?</legend>
                {CHANNELS.map(([value, label]) => (
                  <label key={value} className={form.preferred_channel === value ? 'on' : ''}>
                    <input type="radio" name="channel" value={value} checked={form.preferred_channel === value} onChange={set('preferred_channel')} /> {label}
                  </label>
                ))}
              </fieldset>
              <label>What do you need? *<textarea value={form.message} onChange={set('message')} maxLength={2000} rows={5} required placeholder="How many vehicles and drivers, what you want to track, anything special." /></label>
              <input className="ct-hp" tabIndex={-1} autoComplete="off" aria-hidden="true" value={form.website} onChange={set('website')} name="website" />
              {error ? <p className="ct-error" role="alert">{error}</p> : null}
              <button className="ct-btn" type="submit" disabled={busy || !form.name.trim() || !form.message.trim()}>{busy ? 'Sending…' : 'Send message'}</button>
              <p className="ct-fine">We use these details only to answer you. See our <Link to="/legal/privacy">Privacy Policy</Link>.</p>
            </form>
          )}
        </section>
      </div>
    </main>
  )
}
