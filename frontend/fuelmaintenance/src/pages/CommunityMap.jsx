import UserAvatar from '../components/UserAvatar'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { MapContainer, Marker, TileLayer, useMap, useMapEvents } from 'react-leaflet'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import {
  MapApiError,
  FLAG_REASONS,
  FUEL_TYPES,
  REPORT_KINDS,
  createFlag,
  createPlace,
  createReport,
  hideReport,
  nearbyReports,
  proposeEdit,
  reportFuelPrice,
  resolveReport,
  voteReport,
  deleteReview,
  listCategories,
  listReviews,
  listSpecializations,
  nearbyPlaces,
  saveReview,
} from '../api/map'
import PhotoStrip from '../components/PhotoStrip'
import './CommunityMap.css'

const DEFAULT_CENTER = [0.3476, 32.5825] // Kampala
const DEFAULT_ZOOM = 13
const MIN_RADIUS_M = 500
const MAX_RADIUS_M = 50000
// Fetch a bit more than what is on screen, so small pans never reveal places that were not loaded.
const FETCH_PADDING = 1.5
const FETCH_LIMIT = 200
const SAFE_COLOR = /^#[0-9a-fA-F]{3,8}$/

/* ── helpers ─────────────────────────────────────────────────── */
function safeColor(color) {
  return SAFE_COLOR.test(color || '') ? color : '#0ea5c4'
}

const iconCache = new Map()
function pinIcon(color, { selected = false, pending = false } = {}) {
  const key = `${color}|${selected}|${pending}`
  if (!iconCache.has(key)) {
    const size = selected ? 38 : 30
    // `color` is validated against SAFE_COLOR above; nothing user-typed reaches this markup.
    const html = `<svg width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 22s7-6.2 7-12a7 7 0 1 0-14 0c0 5.8 7 12 7 12z" fill="${color}" stroke="#fff" stroke-width="1.6"${pending ? ' stroke-dasharray="2.5 2"' : ''}/><circle cx="12" cy="10" r="2.6" fill="#fff"/></svg>`
    iconCache.set(key, L.divIcon({
      className: 'cm-pin',
      html,
      iconSize: [size, size],
      iconAnchor: [size / 2, size],
    }))
  }
  return iconCache.get(key)
}

const reportIconCache = new Map()
function reportIcon(color, selected) {
  const key = `${color}|${selected}`
  if (!reportIconCache.has(key)) {
    const size = selected ? 34 : 26
    const html = `<svg width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2 22 20H2z" fill="${color}" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/><rect x="11" y="8.5" width="2" height="6" rx="1" fill="#fff"/><circle cx="12" cy="17" r="1.2" fill="#fff"/></svg>`
    reportIconCache.set(key, L.divIcon({ className: 'cm-pin', html, iconSize: [size, size], iconAnchor: [size / 2, size / 2] }))
  }
  return reportIconCache.get(key)
}

function kindInfo(kind) {
  return REPORT_KINDS.find((k) => k.value === kind) ?? { value: kind, label: kind, color: '#d97706' }
}

function timeLeft(iso) {
  const mins = Math.max(0, Math.round((new Date(iso).getTime() - Date.now()) / 60000))
  if (mins < 60) return `${mins} min`
  const hours = Math.round(mins / 60)
  return hours < 48 ? `${hours} h` : `${Math.round(hours / 24)} days`
}

const meIcon = L.divIcon({
  className: 'cm-pin',
  html: '<span class="cm-me" aria-hidden="true"></span>',
  iconSize: [22, 22],
  iconAnchor: [11, 11],
})

const draftIcon = L.divIcon({
  className: 'cm-pin',
  html: '<span class="cm-draft-dot"></span>',
  iconSize: [18, 18],
  iconAnchor: [9, 9],
})

function formatDistance(m) {
  if (m === null || m === undefined) return ''
  return m < 1000 ? `${Math.round(m)} m` : `${(m / 1000).toFixed(1)} km`
}

function digits(value) {
  return String(value || '').replace(/[^\d]/g, '')
}

function Stars({ value, size = 14 }) {
  const full = Math.round(value || 0)
  return (
    <span className="cm-stars" aria-label={`${(value || 0).toFixed(1)} out of 5`}>
      {[1, 2, 3, 4, 5].map((n) => (
        <svg key={n} width={size} height={size} viewBox="0 0 24 24" aria-hidden="true" className={n <= full ? 'on' : ''}>
          <path d="m12 2 3.1 6.3 6.9 1-5 4.9 1.2 6.8L12 17.8 5.8 21l1.2-6.8-5-4.9 6.9-1z" />
        </svg>
      ))}
    </span>
  )
}

function StarPicker({ value, onChange }) {
  return (
    <div className="cm-star-picker" role="radiogroup" aria-label="Your rating">
      {[1, 2, 3, 4, 5].map((n) => (
        <button
          key={n}
          type="button"
          role="radio"
          aria-checked={value === n}
          aria-label={`${n} star${n > 1 ? 's' : ''}`}
          className={n <= value ? 'on' : ''}
          onClick={() => onChange(n)}
        >
          <svg width="26" height="26" viewBox="0 0 24 24" aria-hidden="true">
            <path d="m12 2 3.1 6.3 6.9 1-5 4.9 1.2 6.8L12 17.8 5.8 21l1.2-6.8-5-4.9 6.9-1z" />
          </svg>
        </button>
      ))}
    </div>
  )
}

/* ── map plumbing ────────────────────────────────────────────── */
function ViewportWatcher({ onViewport, onPick, picking }) {
  const map = useMapEvents({
    moveend: () => report(),
    click: (e) => { if (picking) onPick(e.latlng.lat, e.latlng.lng) },
  })
  function report() {
    const c = map.getCenter()
    const b = map.getBounds()
    const radius = c.distanceTo(b.getNorthEast())
    onViewport({
      lat: c.lat, lng: c.lng,
      radius: Math.min(MAX_RADIUS_M, Math.max(MIN_RADIUS_M, radius)),
      bounds: { south: b.getSouth(), west: b.getWest(), north: b.getNorth(), east: b.getEast() },
    })
  }
  useEffect(() => { report() }, []) // eslint-disable-line react-hooks/exhaustive-deps
  return null
}

function FlyTo({ target }) {
  const map = useMap()
  useEffect(() => {
    if (!target) return
    if (target.instant) map.setView([target.lat, target.lng], target.zoom ?? 15, { animate: false })
    else map.flyTo([target.lat, target.lng], Math.max(map.getZoom(), 15), { duration: 0.6 })
  }, [target, map])
  return null
}

/* ── place details ───────────────────────────────────────────── */
function PlaceDetails({ place, signedIn, specializations, onClose, onChanged }) {
  const [reviews, setReviews] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [rating, setRating] = useState(place.my_review?.rating ?? 0)
  const [text, setText] = useState(place.my_review?.text ?? '')
  const [saving, setSaving] = useState(false)
  const [notice, setNotice] = useState(null)
  const approved = place.status === 'approved'

  const loadReviews = useCallback(async (signal) => {
    try {
      const data = await listReviews(place.id, signal)
      setReviews(data.results)
      setError(null)
    } catch (err) {
      if (err.name !== 'AbortError') setError(err.message)
    } finally {
      setLoading(false)
    }
  }, [place.id])

  useEffect(() => {
    const controller = new AbortController()
    loadReviews(controller.signal)
    return () => controller.abort()
  }, [loadReviews])

  async function submit(event) {
    event.preventDefault()
    if (!rating) { setError('Pick a star rating first.'); return }
    setSaving(true); setError(null); setNotice(null)
    try {
      await saveReview(place.id, { rating, text: text.trim() })
      setNotice('Thanks, your review is saved.')
      await loadReviews()
      onChanged()
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  async function remove() {
    setSaving(true); setError(null); setNotice(null)
    try {
      await deleteReview(place.id)
      setRating(0); setText('')
      setNotice('Your review was removed.')
      await loadReviews()
      onChanged()
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  return (
    <aside className="cm-details" aria-label={`Details for ${place.name}`}>
      <header>
        <div>
          <span className="cm-chip" style={{ '--chip': safeColor(place.category_color) }}>{place.category_name}</span>
          {place.verified && <span className="cm-badge ok">Verified</span>}
          {!approved && <span className="cm-badge warn">Awaiting review</span>}
          <h3>{place.name}</h3>
          <p className="cm-rating">
            <Stars value={place.rating_avg} />
            <span>{place.rating_count ? `${place.rating_avg.toFixed(1)} (${place.rating_count})` : 'No reviews yet'}</span>
            {place.distance_m !== null && <span className="cm-dist">{formatDistance(place.distance_m)}</span>}
          </p>
        </div>
        <button type="button" className="cm-close" onClick={onClose} aria-label="Close details">×</button>
      </header>
      <PhotoStrip purpose="place" targetId={place.id} signedIn={signedIn} />

      {place.address_text && <p className="cm-line">{place.address_text}</p>}
      {place.description && <p className="cm-line">{place.description}</p>}
      {place.specializations.length > 0 && (
        <p className="cm-specs-line">{place.specializations.map((slug) => specializations.find((x) => x.slug === slug)?.name ?? slug).join(' · ')}</p>
      )}
      <div className="cm-actions">
        {digits(place.phone) && <a href={`tel:+${digits(place.phone)}`}>Call</a>}
        {digits(place.whatsapp) && <a href={`https://wa.me/${digits(place.whatsapp)}`} target="_blank" rel="noopener noreferrer">WhatsApp</a>}
        <a href={`https://www.openstreetmap.org/directions?to=${place.latitude}%2C${place.longitude}`} target="_blank" rel="noopener noreferrer">Directions</a>
      </div>

      {place.category === 'fuel_station' && approved && <FuelPrices place={place} signedIn={signedIn} onChanged={onChanged} />}
      {approved && signedIn && <SuggestEdit place={place} specializations={specializations} />}
      {approved && signedIn && <FlagButton targetType="place" targetId={place.id} />}

      <h4>Reviews</h4>
      {loading ? <p className="cm-muted">Loading…</p> : reviews.length === 0 ? (
        <p className="cm-muted">Be the first to review this place.</p>
      ) : (
        <ul className="cm-reviews">
          {reviews.map((review) => (
            <li key={review.id}>
              <div className="cm-review-head"><UserAvatar name={review.author} src={review.author_avatar} /><strong>{review.is_mine ? 'You' : review.author}</strong> <Stars value={review.rating} size={12} /></div>
              {review.text && <p>{review.text}</p>}
              {signedIn && !review.is_mine && <FlagButton targetType="review" targetId={review.id} label="Report review" />}
              <time dateTime={review.created_at}>{new Date(review.created_at).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })}</time>
            </li>
          ))}
        </ul>
      )}

      {approved ? (
        <form className="cm-review-form" onSubmit={submit}>
          <h4>{place.my_review ? 'Update your review' : 'Write a review'}</h4>
          <StarPicker value={rating} onChange={setRating} />
          <textarea value={text} onChange={(e) => setText(e.target.value)} maxLength={2000} rows={3} placeholder="What was it like? (optional)" />
          <div className="cm-row">
            <button type="submit" disabled={saving}>{saving ? 'Saving…' : 'Save review'}</button>
            {place.my_review && <button type="button" className="ghost" disabled={saving} onClick={remove}>Delete</button>}
          </div>
        </form>
      ) : (
        <p className="cm-muted">Reviews open once a moderator approves this place.</p>
      )}
      {error && <p className="cm-error" role="alert">{error}</p>}
      {notice && <p className="cm-notice" role="status">{notice}</p>}
    </aside>
  )
}

/* ── fuel prices ─────────────────────────────────────────────── */
function ageLabel(iso) {
  const hours = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 3600000))
  if (hours < 1) return 'just now'
  return hours < 24 ? `${hours} h ago` : `${Math.round(hours / 24)} d ago`
}

function FuelPrices({ place, signedIn, onChanged }) {
  const [open, setOpen] = useState(false)
  const [fuelType, setFuelType] = useState('petrol')
  const [price, setPrice] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const [notice, setNotice] = useState(null)

  async function submit(event) {
    event.preventDefault()
    setBusy(true); setError(null)
    try {
      await reportFuelPrice(place.id, { fuelType, priceUgx: Number(price) })
      setNotice('Thanks for the update!'); setOpen(false); setPrice('')
      onChanged()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="cm-prices" aria-label="Fuel prices">
      <h4>Fuel prices</h4>
      {place.fuel_prices.length === 0 ? <p className="cm-muted">No recent prices. Be the first to report one.</p> : (
        <ul>
          {place.fuel_prices.map((p) => (
            <li key={p.fuel_type}>
              <strong>{FUEL_TYPES.find((f) => f.value === p.fuel_type)?.label ?? p.fuel_type}</strong>
              <span>UGX {p.price_ugx.toLocaleString('en-UG')} / L</span>
              <small>{p.reports} report{p.reports > 1 ? 's' : ''} · {ageLabel(p.updated_at)}</small>
            </li>
          ))}
        </ul>
      )}
      {signedIn && !open && <button type="button" className="ghost" onClick={() => { setOpen(true); setNotice(null) }}>Report today&apos;s price</button>}
      {open && (
        <form className="cm-row" onSubmit={submit}>
          <select value={fuelType} onChange={(e) => setFuelType(e.target.value)} aria-label="Fuel type">
            {FUEL_TYPES.map((f) => <option key={f.value} value={f.value}>{f.label}</option>)}
          </select>
          <input type="number" inputMode="numeric" min="500" max="20000" step="10" required value={price} onChange={(e) => setPrice(e.target.value)} placeholder="UGX per litre" aria-label="Price in UGX per litre" />
          <button type="submit" disabled={busy || !price}>{busy ? 'Sending…' : 'Send'}</button>
          <button type="button" className="ghost" onClick={() => setOpen(false)}>Cancel</button>
        </form>
      )}
      {notice && <p className="cm-notice" role="status">{notice}</p>}
      {error && <p className="cm-error" role="alert">{error}</p>}
    </section>
  )
}

/* ── suggest an edit ─────────────────────────────────────────── */
function SuggestEdit({ place, specializations }) {
  const [open, setOpen] = useState(false)
  const [form, setForm] = useState(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const [done, setDone] = useState(false)

  function start() {
    setForm({
      name: place.name, description: place.description, address_text: place.address_text,
      phone: place.phone, whatsapp: place.whatsapp, specializations: place.specializations, note: '',
    })
    setOpen(true)
  }
  const set = (key) => (e) => setForm((f) => ({ ...f, [key]: e.target.value }))
  const toggleSpec = (slug) => setForm((f) => ({
    ...f, specializations: f.specializations.includes(slug) ? f.specializations.filter((x) => x !== slug) : [...f.specializations, slug],
  }))

  async function submit(event) {
    event.preventDefault()
    // Send only what changed so moderators see a clean diff.
    const payload = {}
    for (const key of ['name', 'description', 'address_text', 'phone', 'whatsapp']) {
      if ((form[key] ?? '').trim() !== (place[key] ?? '')) payload[key] = form[key].trim()
    }
    if ([...form.specializations].sort().join() !== [...place.specializations].sort().join()) payload.specializations = form.specializations
    if (Object.keys(payload).length === 0) { setError('Change something first.'); return }
    if (form.note.trim()) payload.note = form.note.trim()
    setBusy(true); setError(null)
    try {
      await proposeEdit(place.id, payload)
      setDone(true); setOpen(false)
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  if (done) return <p className="cm-notice" role="status">Thanks! A moderator will review your suggestion.</p>
  if (!open) return <div className="cm-flag"><button type="button" className="ghost" onClick={start}>Suggest an edit</button></div>
  return (
    <form className="cm-form" onSubmit={submit} aria-label="Suggest an edit">
      <h4>Suggest an edit</h4>
      <label>Name<input value={form.name} onChange={set('name')} maxLength={150} required /></label>
      <label>Phone<input value={form.phone} onChange={set('phone')} maxLength={30} /></label>
      <label>WhatsApp<input value={form.whatsapp} onChange={set('whatsapp')} maxLength={30} /></label>
      <label>Address / landmark<input value={form.address_text} onChange={set('address_text')} maxLength={255} /></label>
      <label>Description<textarea value={form.description} onChange={set('description')} maxLength={2000} rows={2} /></label>
      {place.category === 'mechanic' && (
        <fieldset className="cm-specs"><legend>Specialties</legend>
          {specializations.map((sp) => (
            <label key={sp.slug}><input type="checkbox" checked={form.specializations.includes(sp.slug)} onChange={() => toggleSpec(sp.slug)} /> {sp.name}</label>
          ))}
        </fieldset>
      )}
      <label>Why? (optional)<input value={form.note} onChange={set('note')} maxLength={280} /></label>
      <div className="cm-row">
        <button type="submit" disabled={busy}>{busy ? 'Sending…' : 'Send suggestion'}</button>
        <button type="button" className="ghost" onClick={() => setOpen(false)}>Cancel</button>
      </div>
      {error && <p className="cm-error" role="alert">{error}</p>}
    </form>
  )
}

/* ── flagging ────────────────────────────────────────────────── */
function FlagButton({ targetType, targetId, label = 'Report a problem' }) {
  const [open, setOpen] = useState(false)
  const [reason, setReason] = useState('wrong_info')
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState(null)
  const [error, setError] = useState(null)

  async function send(event) {
    event.preventDefault()
    setBusy(true); setError(null)
    try {
      await createFlag({ targetType, targetId, reason })
      setMessage('Thanks, a moderator will take a look.')
      setOpen(false)
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  if (message) return <p className="cm-notice" role="status">{message}</p>
  return (
    <div className="cm-flag">
      {!open ? (
        <button type="button" className="ghost" onClick={() => setOpen(true)}>{label}</button>
      ) : (
        <form className="cm-row" onSubmit={send}>
          <select value={reason} onChange={(e) => setReason(e.target.value)} aria-label="What is wrong?">
            {FLAG_REASONS.map((r) => <option key={r.value} value={r.value}>{r.label}</option>)}
          </select>
          <button type="submit" disabled={busy}>{busy ? 'Sending…' : 'Send'}</button>
          <button type="button" className="ghost" onClick={() => setOpen(false)}>Cancel</button>
        </form>
      )}
      {error && <p className="cm-error" role="alert">{error}</p>}
    </div>
  )
}

/* ── road reports ────────────────────────────────────────────── */
function ReportDetails({ report, isModerator, signedIn, onClose, onChanged }) {
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const info = kindInfo(report.kind)

  async function run(action) {
    setBusy(true); setError(null)
    try {
      await action()
      onChanged()
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <aside className="cm-details" aria-label={`Details for ${info.label} report`}>
      <header>
        <div>
          <span className="cm-chip" style={{ '--chip': info.color }}>{info.label}</span>
          <h3>{info.label}</h3>
          <p className="cm-muted">
            {report.distance_m !== null && `${formatDistance(report.distance_m)} away · `}
            expires in about {timeLeft(report.expires_at)}
          </p>
        </div>
        <button type="button" className="cm-close" onClick={onClose} aria-label="Close details">×</button>
      </header>
      {report.note && <p className="cm-line">{report.note}</p>}
      <PhotoStrip purpose="report" targetId={report.id} signedIn={signedIn} />
      <p className="cm-muted">{report.confirm_count} confirmed · {report.clear_count} say it is cleared</p>
      {signedIn && !report.is_mine && <FlagButton targetType="road_report" targetId={report.id} />}
      {isModerator && report.submitted_by && <p className="cm-muted">Reported by {report.submitted_by}</p>}
      {signedIn && !report.is_mine && (
        <div className="cm-row">
          <button type="button" disabled={busy || report.my_vote === 'confirm'} onClick={() => run(() => voteReport(report.id, 'confirm'))}>Still there</button>
          <button type="button" className="ghost" disabled={busy || report.my_vote === 'clear'} onClick={() => run(() => voteReport(report.id, 'clear'))}>It is cleared</button>
        </div>
      )}
      {signedIn && report.is_mine && (
        <div className="cm-row">
          <button type="button" className="ghost" disabled={busy} onClick={() => run(() => resolveReport(report.id))}>Mark as cleared</button>
        </div>
      )}
      {!signedIn && <p className="cm-muted">Sign in to confirm or clear reports.</p>}
      {isModerator && (
        <div className="cm-row">
          <button type="button" className="ghost" disabled={busy} onClick={() => run(() => hideReport(report.id))}>Hide report</button>
        </div>
      )}
      {error && <p className="cm-error" role="alert">{error}</p>}
    </aside>
  )
}

function AddReportForm({ point, onCancel, onCreated }) {
  const [kind, setKind] = useState('accident')
  const [note, setNote] = useState('')
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState(null)

  async function submit(event) {
    event.preventDefault()
    setSaving(true); setError(null)
    try {
      onCreated(await createReport({ kind, note: note.trim(), latitude: point.lat, longitude: point.lng }))
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  return (
    <aside className="cm-details" aria-label="Report a road condition">
      <header>
        <div><h3>Report a road condition</h3><p className="cm-muted">{point.lat.toFixed(5)}, {point.lng.toFixed(5)}</p></div>
        <button type="button" className="cm-close" onClick={onCancel} aria-label="Cancel">×</button>
      </header>
      <form className="cm-form" onSubmit={submit}>
        <label>What is it?
          <select value={kind} onChange={(e) => setKind(e.target.value)}>
            {REPORT_KINDS.map((k) => <option key={k.value} value={k.value}>{k.label}</option>)}
          </select>
        </label>
        <label>Note (optional)<textarea value={note} onChange={(e) => setNote(e.target.value)} maxLength={280} rows={2} /></label>
        <p className="cm-muted">Reports disappear on their own after a while unless others confirm them.</p>
        <div className="cm-row">
          <button type="submit" disabled={saving}>{saving ? 'Posting…' : 'Post report'}</button>
          <button type="button" className="ghost" onClick={onCancel}>Cancel</button>
        </div>
        {error && <p className="cm-error" role="alert">{error}</p>}
      </form>
    </aside>
  )
}

/* ── add place ───────────────────────────────────────────────── */
function AddPlaceForm({ categories, point, onCancel, onCreated }) {
  const [form, setForm] = useState({ category: categories[0]?.slug ?? '', name: '', description: '', phone: '', address_text: '' })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState(null)
  const set = (key) => (e) => setForm((f) => ({ ...f, [key]: e.target.value }))

  async function submit(event) {
    event.preventDefault()
    setSaving(true); setError(null)
    try {
      const created = await createPlace({ ...form, name: form.name.trim(), latitude: point.lat, longitude: point.lng })
      onCreated(created)
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  return (
    <aside className="cm-details" aria-label="Add a place">
      <header>
        <div><h3>Add a place</h3><p className="cm-muted">{point.lat.toFixed(5)}, {point.lng.toFixed(5)}</p></div>
        <button type="button" className="cm-close" onClick={onCancel} aria-label="Cancel">×</button>
      </header>
      <form className="cm-form" onSubmit={submit}>
        <label>Type
          <select value={form.category} onChange={set('category')} required>
            {categories.map((c) => <option key={c.slug} value={c.slug}>{c.name}</option>)}
          </select>
        </label>
        <label>Name<input value={form.name} onChange={set('name')} maxLength={150} required /></label>
        <label>Phone<input value={form.phone} onChange={set('phone')} maxLength={30} inputMode="tel" placeholder="+256…" /></label>
        <label>Address / landmark<input value={form.address_text} onChange={set('address_text')} maxLength={255} /></label>
        <label>Description<textarea value={form.description} onChange={set('description')} maxLength={2000} rows={3} /></label>
        <p className="cm-muted">New places are checked by a moderator before everyone can see them.</p>
        <div className="cm-row">
          <button type="submit" disabled={saving || !form.name.trim()}>{saving ? 'Submitting…' : 'Submit place'}</button>
          <button type="button" className="ghost" onClick={onCancel}>Cancel</button>
        </div>
        {error && <p className="cm-error" role="alert">{error}</p>}
      </form>
    </aside>
  )
}

/* ── page ────────────────────────────────────────────────────── */
export default function CommunityMap({ onBack, isModerator = false, signedIn = true }) {
  const [reports, setReports] = useState([])
  const [reporting, setReporting] = useState(false)
  const [reportDraft, setReportDraft] = useState(null)
  const [selectedReportId, setSelectedReportId] = useState(null)
  const [categories, setCategories] = useState([])
  const [specializations, setSpecializations] = useState([])
  const [selectedSpecs, setSelectedSpecs] = useState([])
  const [selectedSlugs, setSelectedSlugs] = useState([])
  const [query, setQuery] = useState('')
  const [debouncedQuery, setDebouncedQuery] = useState('')
  const [viewport, setViewport] = useState(null)
  const [places, setPlaces] = useState([])
  const [truncated, setTruncated] = useState(false)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const [pausedUntil, setPausedUntil] = useState(0)
  const [selectedId, setSelectedId] = useState(null)
  const [adding, setAdding] = useState(false)
  const [draft, setDraft] = useState(null)
  const [flash, setFlash] = useState(null)
  const [flyTarget, setFlyTarget] = useState(null)
  const [userPos, setUserPos] = useState(null)
  // Hold the first fetch until we know where the user is (or that we cannot find out), so the
  // map does not load Kampala first and then jump.
  const [locating, setLocating] = useState(true)
  const lastFetch = useRef(null)
  const [reloadKey, setReloadKey] = useState(0)

  useEffect(() => {
    const controller = new AbortController()
    listCategories(controller.signal)
      .then(setCategories)
      .catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
    return () => controller.abort()
  }, [])

  useEffect(() => {
    const controller = new AbortController()
    listSpecializations(controller.signal).then(setSpecializations).catch(() => {})
    return () => controller.abort()
  }, [])

  useEffect(() => {
    const t = setTimeout(() => setDebouncedQuery(query.trim()), 400)
    return () => clearTimeout(t)
  }, [query])

  const categoryKey = selectedSlugs.join(',')
  const specKey = selectedSpecs.join(',')

  useEffect(() => {
    if (!navigator.geolocation) { setLocating(false); return undefined }
    let cancelled = false
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        if (cancelled) return
        const here = { lat: pos.coords.latitude, lng: pos.coords.longitude }
        setUserPos(here)
        setFlyTarget({ ...here, zoom: 15, instant: true, at: Date.now() })
        setLocating(false)
      },
      () => {
        if (cancelled) return
        setFlash('Showing Kampala. Allow location access to open the map on where you are.')
        setLocating(false)
      },
      { enableHighAccuracy: true, timeout: 8000, maximumAge: 60000 },
    )
    return () => { cancelled = true }
  }, [])

  // Fetch what is in view. Debounced, cancellable, skipped when the view barely moved, and
  // paused after a 429 so a busy map can never hammer the API.
  useEffect(() => {
    if (!viewport || locating) return undefined
    const key = `${categoryKey}|${specKey}|${debouncedQuery}|${reloadKey}`
    const last = lastFetch.current
    if (last && last.key === key) {
      // Skip only when the new view is still entirely inside what was already fetched.
      const moved = L.latLng(last.lat, last.lng).distanceTo([viewport.lat, viewport.lng])
      if (moved + viewport.radius <= last.fetchRadius) return undefined
    }
    const wait = Math.max(0, pausedUntil - Date.now())
    const controller = new AbortController()
    const fetchRadius = Math.min(MAX_RADIUS_M, viewport.radius * FETCH_PADDING)
    const area = { lat: viewport.lat, lng: viewport.lng, radius: fetchRadius }
    const timer = setTimeout(async () => {
      setLoading(true)
      try {
        const [data, reportData] = await Promise.all([
          nearbyPlaces(
            { ...area, limit: FETCH_LIMIT, category: categoryKey || undefined, specialization: specKey || undefined, q: debouncedQuery || undefined },
            controller.signal,
          ),
          // Road reports are secondary: if they fail the places must still load. Aborts and
          // rate limits still propagate so the normal cancel / back-off handling applies.
          nearbyReports(area, controller.signal).catch((err) => {
            if (err.name === 'AbortError' || err.status === 429) throw err
            return { results: [] }
          }),
        ])
        lastFetch.current = { lat: viewport.lat, lng: viewport.lng, radius: viewport.radius, fetchRadius, key }
        setTruncated(data.results.length >= FETCH_LIMIT)
        setPlaces(data.results)
        setReports(reportData?.results ?? [])
        setError(null)
      } catch (err) {
        if (err.name === 'AbortError') return
        if (err instanceof MapApiError && err.status === 429) {
          setPausedUntil(Date.now() + err.retryAfter * 1000)
          setError(`Too many requests. Map updates resume in ${Math.ceil(err.retryAfter)} s.`)
        } else {
          setError(err.message)
        }
      } finally {
        setLoading(false)
      }
    }, Math.max(500, wait))
    return () => { clearTimeout(timer); controller.abort() }
  }, [viewport, locating, categoryKey, specKey, debouncedQuery, reloadKey, pausedUntil])

  const selectedReport = useMemo(() => reports.find((r) => r.id === selectedReportId) ?? null, [reports, selectedReportId])
  // "In view" is exactly what is inside the map frame right now, nearest first (to the user when
  // their position is known, otherwise to the middle of the map).
  const inView = useMemo(() => {
    if (!viewport?.bounds) return places
    const { south, west, north, east } = viewport.bounds
    const from = userPos ?? viewport
    const origin = L.latLng(from.lat, from.lng)
    return places
      .filter((p) => p.latitude >= south && p.latitude <= north && p.longitude >= west && p.longitude <= east)
      .map((p) => ({ place: p, meters: origin.distanceTo([p.latitude, p.longitude]) }))
      .sort((a, b) => a.meters - b.meters)
  }, [places, viewport, userPos])
  // Road reports in the frame, same ordering rule as places.
  const reportsInView = useMemo(() => {
    const from = userPos ?? viewport
    const origin = from ? L.latLng(from.lat, from.lng) : null
    const b = viewport?.bounds
    return reports
      .filter((r) => !b || (r.latitude >= b.south && r.latitude <= b.north && r.longitude >= b.west && r.longitude <= b.east))
      .map((r) => ({ report: r, meters: origin ? origin.distanceTo([r.latitude, r.longitude]) : (r.distance_m ?? 0) }))
      .sort((x, y) => x.meters - y.meters)
  }, [reports, viewport, userPos])
  const selected = useMemo(() => places.find((p) => p.id === selectedId) ?? null, [places, selectedId])

  function toggleCategory(slug) {
    setSelectedSlugs((current) => (current.includes(slug) ? current.filter((s) => s !== slug) : [...current, slug]))
  }

  function locateMe() {
    if (!navigator.geolocation) { setError('Location is not available on this device.'); return }
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const here = { lat: pos.coords.latitude, lng: pos.coords.longitude }
        setUserPos(here)
        setFlyTarget({ ...here, at: Date.now() })
      },
      () => setError('Could not get your location. Check the browser permission.'),
      { enableHighAccuracy: true, timeout: 10000 },
    )
  }

  function startAdding() { setReporting(false); setReportDraft(null); setAdding(true); setDraft(null); setSelectedId(null); setSelectedReportId(null) }
  function stopAdding() { setAdding(false); setDraft(null) }
  function startReporting() { stopAdding(); setReporting(true); setReportDraft(null); setSelectedId(null); setSelectedReportId(null) }
  function stopReporting() { setReporting(false); setReportDraft(null) }
  function reloadNow() { lastFetch.current = null; setReloadKey((k) => k + 1) }
  function handleReported() {
    stopReporting()
    setFlash('Report posted. Thank you!')
    reloadNow()
  }

  function handleCreated(created) {
    stopAdding()
    setFlash(created.status === 'approved' ? 'Place added.' : 'Thanks! A moderator will review your place before it goes public.')
    lastFetch.current = null
    setReloadKey((k) => k + 1)
    setSelectedId(created.id)
  }

  return (
    <section className="cm-view" aria-labelledby="cm-title">
      <header className="cm-head">
        {onBack && <button type="button" className="cm-back" onClick={onBack} aria-label="Back to dashboard">←</button>}
        <div>
          <p className="cm-eyebrow">COMMUNITY</p>
          <h2 id="cm-title">Map</h2>
        </div>
        <div className="cm-head-actions">
          <button type="button" className="ghost" onClick={locateMe}>My location</button>
          <button type="button" className="ghost" onClick={reporting ? stopReporting : startReporting}>{reporting ? 'Cancel' : 'Report road issue'}</button>
          <button type="button" onClick={adding ? stopAdding : startAdding}>{adding ? 'Cancel' : 'Add a place'}</button>
        </div>
      </header>

      <div className="cm-filters">
        <input type="search" value={query} onChange={(e) => setQuery(e.target.value)} placeholder="Search by name or address" aria-label="Search places" />
        <div className="cm-chips" role="group" aria-label="Filter by type">
          {categories.map((c) => (
            <button
              key={c.slug}
              type="button"
              aria-pressed={selectedSlugs.includes(c.slug)}
              className={selectedSlugs.includes(c.slug) ? 'on' : ''}
              style={{ '--chip': safeColor(c.color) }}
              onClick={() => toggleCategory(c.slug)}
            >{c.name}</button>
          ))}
        </div>
      </div>

      {selectedSlugs.includes('mechanic') && specializations.length > 0 && (
        <div className="cm-chips cm-spec-filter" role="group" aria-label="Filter by specialty">
          {specializations.map((sp) => (
            <button key={sp.slug} type="button" aria-pressed={selectedSpecs.includes(sp.slug)} className={selectedSpecs.includes(sp.slug) ? 'on' : ''}
              onClick={() => setSelectedSpecs((cur) => (cur.includes(sp.slug) ? cur.filter((x) => x !== sp.slug) : [...cur, sp.slug]))}>{sp.name}</button>
          ))}
        </div>
      )}

      {error && <p className="cm-error" role="alert">{error}</p>}
      {flash && <p className="cm-notice" role="status" onAnimationEnd={() => setFlash(null)}>{flash}</p>}
      {reporting && !reportDraft && <p className="cm-notice" role="status">Tap the map where the problem is.</p>}
      {adding && !draft && <p className="cm-notice" role="status">Tap the map where the place is.</p>}

      <div className="cm-layout">
        <div className={`cm-map${adding || reporting ? ' picking' : ''}`}>
          <MapContainer center={DEFAULT_CENTER} zoom={DEFAULT_ZOOM} minZoom={3} maxZoom={19} style={{ height: '100%', width: '100%' }}>
            <TileLayer attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors' url="/osm-tiles/{z}/{x}/{y}.png" />
            <ViewportWatcher onViewport={setViewport} picking={adding || reporting} onPick={(lat, lng) => (reporting ? setReportDraft({ lat, lng }) : setDraft({ lat, lng }))} />
            <FlyTo target={flyTarget} />
            {userPos && <Marker position={[userPos.lat, userPos.lng]} icon={meIcon} zIndexOffset={1000} interactive={false} title="You are here" />}
            {places.map((place) => (
              <Marker
                key={place.id}
                position={[place.latitude, place.longitude]}
                icon={pinIcon(safeColor(place.category_color), { selected: place.id === selectedId, pending: place.status !== 'approved' })}
                eventHandlers={{ click: () => { if (!adding && !reporting) { setSelectedId(place.id); setSelectedReportId(null) } } }}
                title={place.name}
              />
            ))}
            {reports.map((report) => (
              <Marker
                key={report.id}
                position={[report.latitude, report.longitude]}
                icon={reportIcon(kindInfo(report.kind).color, report.id === selectedReportId)}
                eventHandlers={{ click: () => { if (!adding && !reporting) { setSelectedReportId(report.id); setSelectedId(null) } } }}
                title={kindInfo(report.kind).label}
              />
            ))}
            {reportDraft && <Marker position={[reportDraft.lat, reportDraft.lng]} icon={draftIcon} />}
            {draft && <Marker position={[draft.lat, draft.lng]} icon={draftIcon} />}
          </MapContainer>
          {loading && <span className="cm-loading" role="status">Updating…</span>}
        </div>

        {reporting && reportDraft ? (
          <AddReportForm point={reportDraft} onCancel={stopReporting} onCreated={handleReported} />
        ) : selectedReport && !adding && !reporting ? (
          <ReportDetails key={selectedReport.id} report={selectedReport} isModerator={isModerator} signedIn={signedIn} onClose={() => setSelectedReportId(null)} onChanged={() => { setSelectedReportId(null); reloadNow() }} />
        ) : adding && draft ? (
          <AddPlaceForm categories={categories} point={draft} onCancel={stopAdding} onCreated={handleCreated} />
        ) : selected && !adding ? (
          <PlaceDetails key={selected.id} place={selected} signedIn={signedIn} specializations={specializations} onClose={() => setSelectedId(null)} onChanged={() => { lastFetch.current = null; setReloadKey((k) => k + 1) }} />
        ) : (
          <aside className="cm-list" aria-label="Places in view">
            <h3>In view <span>{inView.length}</span></h3>
            {truncated && <p className="cm-muted">Showing the nearest {FETCH_LIMIT}. Zoom in to see the rest.</p>}
            {inView.length === 0 ? (
              <p className="cm-muted">{loading ? 'Loading…' : 'No places here yet. Zoom out, change the filters, or add one.'}</p>
            ) : (
              <ul>
                {inView.map(({ place, meters }) => (
                  <li key={place.id}>
                    <button type="button" onClick={() => { setSelectedId(place.id); setFlyTarget({ lat: place.latitude, lng: place.longitude, at: Date.now() }) }}>
                      <span className="cm-dot" style={{ background: safeColor(place.category_color) }} aria-hidden="true" />
                      <span className="cm-li-main">
                        <strong>{place.name}</strong>
                        <small>{place.category_name}{place.status !== 'approved' ? ' · awaiting review' : ''}</small>
                      </span>
                      <span className="cm-li-side">
                        <Stars value={place.rating_avg} size={11} />
                        <small>{formatDistance(meters)}</small>
                      </span>
                    </button>
                  </li>
                ))}
              </ul>
            )}
            {reportsInView.length > 0 && (
              <>
                <h3 className="cm-sub">Road reports <span>{reportsInView.length}</span></h3>
                <ul aria-label="Road reports in view">
                  {reportsInView.map(({ report, meters }) => {
                    const info = kindInfo(report.kind)
                    return (
                      <li key={report.id}>
                        <button type="button" onClick={() => { setSelectedReportId(report.id); setSelectedId(null); setFlyTarget({ lat: report.latitude, lng: report.longitude, at: Date.now() }) }}>
                          <span className="cm-dot" style={{ background: safeColor(info.color) }} aria-hidden="true" />
                          <span className="cm-li-main">
                            <strong>{info.label}</strong>
                            {report.note && <small>{report.note}</small>}
                          </span>
                          <span className="cm-li-side"><small>{formatDistance(meters)}</small></span>
                        </button>
                      </li>
                    )
                  })}
                </ul>
              </>
            )}
          </aside>
        )}
      </div>
    </section>
  )
}
