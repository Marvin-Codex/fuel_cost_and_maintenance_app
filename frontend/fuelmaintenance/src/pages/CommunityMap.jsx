import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { MapContainer, TileLayer, Marker, Popup, CircleMarker, useMapEvents } from 'react-leaflet'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import { useNavigate } from 'react-router-dom'
import { TAB_PERMISSIONS, ACTION_PERMISSIONS } from '../utils/permissions'
import { useAccess } from '../hooks/useAccess'
import * as mapApi from '../api/map'
import * as auth from '../api/auth'
import './CommunityMap.css'

/* ───────────────────────── Tile provider (configurable, NOT tile.openstreetmap.org) ───────────────────────── */

const TILE_TEMPLATE = import.meta.env.VITE_MAP_TILE_TEMPLATE ?? 'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key={apiKey}'
const TILE_API_KEY = import.meta.env.VITE_MAP_TILER_KEY ?? ''

function buildTileUrl() {
  if (!TILE_TEMPLATE) return '/osm-tiles/{z}/{x}/{y}.png'
  return TILE_TEMPLATE.replace('{apiKey}', TILE_API_KEY)
}

const TILE_ATTRIBUTION = import.meta.env.VITE_MAP_TILE_ATTRIBUTION ?? '&copy; <a href="https://www.maptiler.com/copyright/">MapTiler</a> &copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'

/* ───────────────────────── Category colors ───────────────────────── */

const CATEGORY_COLORS = {
  fuel: '#f59e0b',        // amber
  charging: '#22c55e',    // green
  restaurant: '#ef4444',  // red
  lodging: '#8b5cf6',     // violet
  parking: '#3b82f6',     // blue
  service: '#6b7280',     // gray
  attraction: '#ec4899',  // pink
  hazard: '#dc2626',      // red-600
  default: '#6366f1',     // indigo
}

function colorForCategory(categoryId, categoryName) {
  if (!categoryId) return CATEGORY_COLORS.default
  const id = String(categoryId).toLowerCase()
  if (id in CATEGORY_COLORS) return CATEGORY_COLORS[id]
  const name = String(categoryName ?? '').toLowerCase()
  for (const [key, color] of Object.entries(CATEGORY_COLORS)) {
    if (name.includes(key)) return color
  }
  return CATEGORY_COLORS.default
}

/* ───────────────────────── Custom DivIcon markers ───────────────────────── */

const iconMe = L.divIcon({
  className: 'fm-map-me',
  html: '<span class="fm-map-me-dot"></span>',
  iconSize: [20, 20],
  iconAnchor: [10, 10],
})

function makeCategoryPin(categoryId, categoryName) {
  const color = colorForCategory(categoryId, categoryName)
  return L.divIcon({
    className: 'fm-map-category-pin',
    html: `<span class="fm-map-category-dot" style="background:${color}"></span>`,
    iconSize: [16, 16],
    iconAnchor: [8, 8],
  })
}

function makeHazardPin(severity) {
  const colors = { low: '#f59e0b', medium: '#ef4444', high: '#991b1b', critical: '#7f1d1d' }
  const color = colors[severity] ?? colors.medium
  return L.divIcon({
    className: 'fm-map-hazard-pin',
    html: `<span class="fm-map-hazard-dot" style="background:${color}"></span>`,
    iconSize: [14, 14],
    iconAnchor: [7, 7],
  })
}

/* ───────────────────────── Map event handlers ───────────────────────── */

function MapClickHandler({ onMapClick }) {
  useMapEvents({
    click: (e) => {
      if (onMapClick) onMapClick(e.latlng.lat, e.latlng.lng)
    },
  })
  return null
}

function FitBoundsHandler({ points }) {
  const map = useMapEvents({})
  useEffect(() => {
    if (!map || !points?.length) return
    if (points.length === 1) {
      map.setView([points[0].lat, points[0].lng], 16)
      return
    }
    const bounds = points.map((p) => [p.lat, p.lng])
    map.fitBounds(bounds, { padding: [40, 40], maxZoom: 16 })
  }, [map, points])
  return null
}

/* ───────────────────────── Place Detail Panel ───────────────────────── */

function PlaceDetailPanel({
  place,
  onClose,
  access,
  onReviewSubmit,
  onPriceSubmit,
  onProposalSubmit,
  onFlagSubmit,
  onReviewVote,
  onFlagVote,
}) {
  if (!place) return null

  const [activeTab, setActiveTab] = useState('details')
  const [reviews, setReviews] = useState([])
  const [loadingReviews, setLoadingReviews] = useState(false)
  const [priceReports, setPriceReports] = useState([])
  const [loadingPrices, setLoadingPrices] = useState(false)
  const [proposals, setProposals] = useState([])
  const [loadingProposals, setLoadingProposals] = useState(false)
  const [flags, setFlags] = useState([])
  const [loadingFlags, setLoadingFlags] = useState(false)

  // Review form state
  const [reviewForm, setReviewForm] = useState({ rating: 5, title: '', body: '' })
  const [submittingReview, setSubmittingReview] = useState(false)
  const [reviewError, setReviewError] = useState(null)

  // Price form state
  const [priceForm, setPriceForm] = useState({ fuel_type: 'petrol', price_per_liter: '', source: 'user' })
  const [submittingPrice, setSubmittingPrice] = useState(false)
  const [priceError, setPriceError] = useState(null)

  // Proposal form state
  const [proposalForm, setProposalForm] = useState({ field: '', proposed_value: '', reason: '' })
  const [submittingProposal, setSubmittingProposal] = useState(false)
  const [proposalError, setProposalError] = useState(null)

  // Flag form state
  const [flagForm, setFlagForm] = useState({ reason: 'other', detail: '' })
  const [submittingFlag, setSubmittingFlag] = useState(false)
  const [flagError, setFlagError] = useState(null)

  // Load reviews
  useEffect(() => {
    if (!place) return
    let cancelled = false
    async function load() {
      setLoadingReviews(true)
      try {
        const data = await mapApi.listReviews(place.id)
        if (!cancelled) setReviews(data)
      } catch (e) {
        if (!cancelled) console.error('Failed to load reviews', e)
      } finally {
        if (!cancelled) setLoadingReviews(false)
      }
    }
    load()
    return () => { cancelled = true }
  }, [place.id])

  // Load price reports
  useEffect(() => {
    if (!place) return
    let cancelled = false
    async function load() {
      setLoadingPrices(true)
      try {
        const data = await mapApi.listPriceReports(place.id)
        if (!cancelled) setPriceReports(data)
      } catch (e) {
        if (!cancelled) console.error('Failed to load price reports', e)
      } finally {
        if (!cancelled) setLoadingPrices(false)
      }
    }
    load()
    return () => { cancelled = true }
  }, [place.id])

  // Load proposals
  useEffect(() => {
    if (!place) return
    let cancelled = false
    async function load() {
      setLoadingProposals(true)
      try {
        const data = await mapApi.listProposalsForPlace(place.id)
        if (!cancelled) setProposals(data)
      } catch (e) {
        if (!cancelled) console.error('Failed to load proposals', e)
      } finally {
        if (!cancelled) setLoadingProposals(false)
      }
    }
    load()
    return () => { cancelled = true }
  }, [place.id])

  // Load flags
  useEffect(() => {
    if (!place) return
    let cancelled = false
    async function load() {
      setLoadingFlags(true)
      try {
        const data = await mapApi.listFlags({ target_type: 'place', target_id: place.id })
        if (!cancelled) setFlags(data)
      } catch (e) {
        if (!cancelled) console.error('Failed to load flags', e)
      } finally {
        if (!cancelled) setLoadingFlags(false)
      }
    }
    load()
    return () => { cancelled = true }
  }, [place.id])

  // Median price calculation
  const medianPrice = useMemo(() => {
    if (!priceReports.length) return null
    const byType = {}
    for (const r of priceReports) {
      const key = r.fuel_type
      if (!byType[key]) byType[key] = []
      byType[key].push(Number(r.price))
    }
    const out = {}
    for (const [type, prices] of Object.entries(byType)) {
      if (!prices.length) continue
      const sorted = [...prices].sort((a, b) => a - b)
      const mid = Math.floor(sorted.length / 2)
      out[type] = sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
    return Object.keys(out).length ? out : null
  }, [priceReports])

  const handleReviewSubmit = async (e) => {
    e.preventDefault()
    if (!access?.can(ACTION_PERMISSIONS.addReview)) return
    setSubmittingReview(true)
    setReviewError(null)
    try {
      await mapApi.createReview(place.id, { rating: reviewForm.rating, text: reviewForm.body })
      setReviewForm({ rating: 5, title: '', body: '' })
      onReviewSubmit?.()
    } catch (e) {
      setReviewError(e.message)
    } finally {
      setSubmittingReview(false)
    }
  }

  const handlePriceSubmit = async (e) => {
    e.preventDefault()
    if (!access?.can(ACTION_PERMISSIONS.addPriceReport)) return
    setSubmittingPrice(true)
    setPriceError(null)
    try {
      await mapApi.createPriceReport(place.id, { fuel_type: priceForm.fuel_type, price: priceForm.price_per_liter })
      setPriceForm({ fuel_type: 'petrol', price_per_liter: '', source: 'user' })
      onPriceSubmit?.()
    } catch (e) {
      setPriceError(e.message)
    } finally {
      setSubmittingPrice(false)
    }
  }

  const handleProposalSubmit = async (e) => {
    e.preventDefault()
    if (!access?.can(ACTION_PERMISSIONS.addProposal)) return
    setSubmittingProposal(true)
    setProposalError(null)
    try {
      await mapApi.createProposal(place.id, { changes: { [proposalForm.field]: proposalForm.proposed_value }, reason: proposalForm.reason })
      setProposalForm({ field: '', proposed_value: '', reason: '' })
      onProposalSubmit?.()
    } catch (e) {
      setProposalError(e.message)
    } finally {
      setSubmittingProposal(false)
    }
  }

  const handleFlagSubmit = async (e) => {
    e.preventDefault()
    if (!access?.can(ACTION_PERMISSIONS.addFlag)) return
    setSubmittingFlag(true)
    setFlagError(null)
    try {
      await mapApi.createFlag({ target_type: 'place', target_id: place.id, reason: flagForm.reason, note: flagForm.detail })
      setFlagForm({ reason: 'other', detail: '' })
      onFlagSubmit?.()
    } catch (e) {
      setFlagError(e.message)
    } finally {
      setSubmittingFlag(false)
    }
  }

  const handleReviewVote = async (reviewId) => {
    if (!access?.can(ACTION_PERMISSIONS.voteReview)) return
    try {
      await mapApi.voteReviewHelpful(reviewId)
      onReviewVote?.()
    } catch (e) {
      console.error('Failed to vote on review', e)
    }
  }

  const handleFlagVote = async (flagId, action) => {
    if (!access?.can(ACTION_PERMISSIONS.voteFlag)) return
    try {
      await mapApi.voteFlag(flagId, action)
      onFlagVote?.()
    } catch (e) {
      console.error('Failed to vote on flag', e)
    }
  }

  const canAddReview = access?.can(ACTION_PERMISSIONS.addReview)
  const canAddPrice = access?.can(ACTION_PERMISSIONS.addPriceReport)
  const canAddProposal = access?.can(ACTION_PERMISSIONS.addProposal)
  const canAddFlag = access?.can(ACTION_PERMISSIONS.addFlag)
  const canModerateProposal = access?.can(ACTION_PERMISSIONS.moderateProposal)
  const canModerateFlag = access?.can(ACTION_PERMISSIONS.moderateFlag)

  return (
    <div className="fm-map-detail-panel">
      <div className="fm-map-detail-header">
        <h3>{place.name}</h3>
        <button className="fm-map-close-btn" onClick={onClose} aria-label="Close details">×</button>
      </div>

      <div className="fm-map-detail-tabs">
        <button className={activeTab === 'details' ? 'active' : ''} onClick={() => setActiveTab('details')}>
          Details
        </button>
        {place.category_id === 'fuel' && (
          <button className={activeTab === 'prices' ? 'active' : ''} onClick={() => setActiveTab('prices')}>
            Prices
          </button>
        )}
        <button className={activeTab === 'reviews' ? 'active' : ''} onClick={() => setActiveTab('reviews')}>
          Reviews ({reviews.length})
        </button>
        <button className={activeTab === 'proposals' ? 'active' : ''} onClick={() => setActiveTab('proposals')}>
          Proposals ({proposals.length})
        </button>
        <button className={activeTab === 'flags' ? 'active' : ''} onClick={() => setActiveTab('flags')}>
          Reports ({flags.length})
        </button>
      </div>

      <div className="fm-map-detail-content">
        {activeTab === 'details' && (
          <div className="fm-map-detail-section">
            <p><strong>Category:</strong> {place.category?.name ?? place.category_id}</p>
            {place.specializations?.length && (
              <p><strong>Specializations:</strong> {place.specializations.map(s => s.name).join(', ')}</p>
            )}
            {place.address_text && <p><strong>Address:</strong> {place.address_text}</p>}
            {place.phone && <p><strong>Phone:</strong> {place.phone}</p>}
            {place.email && <p><strong>Email:</strong> {place.email}</p>}
            {place.hours && <p><strong>Hours:</strong> {JSON.stringify(place.hours)}</p>}
            <p className="fm-map-coords">Lat: {place.lat.toFixed(6)}, Lng: {place.lng.toFixed(6)}</p>
            <p className="fm-map-status">Status: <span className={`status-${place.status}`}>{place.status}</span></p>
            {place.rating_avg > 0 && <p><strong>Rating:</strong> {place.rating_avg.toFixed(1)} / 5 ({place.rating_count ?? 0} reviews)</p>}
          </div>
        )}

        {activeTab === 'prices' && (
          <div className="fm-map-detail-section">
            {medianPrice && (
              <div className="fm-map-median-prices">
                <h4>Median Prices</h4>
                <ul>
                  {Object.entries(medianPrice).map(([type, price]) => (
                    <li key={type}><strong>{type.toUpperCase()}:</strong> {price.toFixed(2)}</li>
                  ))}
                </ul>
              </div>
            )}
            {canAddPrice && (
              <form onSubmit={handlePriceSubmit} className="fm-map-form">
                <h4>Report a Price</h4>
                <div className="fm-map-form-row">
                  <label>
                    Fuel Type
                    <select value={priceForm.fuel_type} onChange={(e) => setPriceForm({ ...priceForm, fuel_type: e.target.value })}>
                      <option value="petrol">Petrol</option>
                      <option value="diesel">Diesel</option>
                      <option value="lpg">LPG</option>
                      <option value="cng">CNG</option>
                      <option value="electric">Electric (per kWh)</option>
                    </select>
                  </label>
                  <label>
                    Price per Unit
                    <input type="number" step="0.01" min="0" value={priceForm.price_per_liter} onChange={(e) => setPriceForm({ ...priceForm, price_per_liter: e.target.value })} placeholder="e.g., 3.85" required />
                  </label>
                </div>
                {priceError && <p className="fm-map-error">{priceError}</p>}
                <button type="submit" disabled={submittingPrice || !priceForm.price_per_liter}>
                  {submittingPrice ? 'Submitting...' : 'Submit Price Report'}
                </button>
              </form>
            )}
            {priceReports.length > 0 && (
              <div className="fm-map-reports-list">
                <h4>Recent Reports</h4>
                {priceReports.slice(0, 10).map((report, idx) => (
                  <div key={idx} className="fm-map-report-item">
                    <span>{report.fuel_type.toUpperCase()}: {Number(report.price).toFixed(2)}</span>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {activeTab === 'reviews' && (
          <div className="fm-map-detail-section">
            {canAddReview && (
              <form onSubmit={handleReviewSubmit} className="fm-map-form">
                <h4>Write a Review</h4>
                <div className="fm-map-form-row">
                  <label>
                    Rating
                    <select value={reviewForm.rating} onChange={(e) => setReviewForm({ ...reviewForm, rating: Number(e.target.value) })}>
                      {[5, 4, 3, 2, 1].map(r => <option key={r} value={r}>{r} stars</option>)}
                    </select>
                  </label>
                </div>
                <label>
                  Review
                  <textarea value={reviewForm.body} onChange={(e) => setReviewForm({ ...reviewForm, body: e.target.value })} placeholder="Share your experience..." required maxLength={2000} rows={4} />
                </label>
                {reviewError && <p className="fm-map-error">{reviewError}</p>}
                <button type="submit" disabled={submittingReview || !reviewForm.body.trim()}>
                  {submittingReview ? 'Posting...' : 'Post Review'}
                </button>
              </form>
            )}
            {loadingReviews ? (
              <p>Loading reviews...</p>
            ) : reviews.length ? (
              <div className="fm-map-reviews-list">
                {reviews.map((review) => (
                  <div key={review.id} className="fm-map-review-item">
                    <div className="fm-map-review-header">
                      <span className="fm-map-rating">★ {review.rating}</span>
                    </div>
                    <p>{review.text}</p>
                    <div className="fm-map-review-meta">
                      <small>By {review.user?.username || 'Anonymous'} · {new Date(review.server_updated_at).toLocaleDateString()}</small>
                      <button
                        className="fm-map-helpful-btn"
                        onClick={() => handleReviewVote(review.id)}
                      >
                        👍 Helpful
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            ) : (
              <p className="fm-map-empty">No reviews yet. Be the first to review!</p>
            )}
          </div>
        )}

        {activeTab === 'proposals' && (
          <div className="fm-map-detail-section">
            {canAddProposal && (
              <form onSubmit={handleProposalSubmit} className="fm-map-form">
                <h4>Suggest an Edit</h4>
                <label>
                  Field to Change
                  <select value={proposalForm.field} onChange={(e) => setProposalForm({ ...proposalForm, field: e.target.value })} required>
                    <option value="">Select field...</option>
                    <option value="name">Name</option>
                    <option value="address_text">Address</option>
                    <option value="phone">Phone</option>
                    <option value="email">Email</option>
                    <option value="hours">Opening Hours</option>
                  </select>
                </label>
                <label>
                  Proposed Value
                  <input type="text" value={proposalForm.proposed_value} onChange={(e) => setProposalForm({ ...proposalForm, proposed_value: e.target.value })} placeholder="New value" required />
                </label>
                <label>
                  Reason for Change
                  <textarea value={proposalForm.reason} onChange={(e) => setProposalForm({ ...proposalForm, reason: e.target.value })} placeholder="Why should this be changed?" required rows={3} />
                </label>
                {proposalError && <p className="fm-map-error">{proposalError}</p>}
                <button type="submit" disabled={submittingProposal || !proposalForm.field || !proposalForm.proposed_value || !proposalForm.reason}>
                  {submittingProposal ? 'Submitting...' : 'Submit Proposal'}
                </button>
              </form>
            )}
            {loadingProposals ? (
              <p>Loading proposals...</p>
            ) : proposals.length ? (
              <div className="fm-map-proposals-list">
                {proposals.map((proposal) => (
                  <div key={proposal.id} className="fm-map-proposal-item">
                    <div className="fm-map-proposal-header">
                      <strong>Proposal</strong>
                      <span className={`status-${proposal.status}`}>{proposal.status}</span>
                    </div>
                    <p>Changes: {JSON.stringify(proposal.changes)}</p>
                    <p className="fm-map-proposal-reason">{proposal.reason}</p>
                    <small>By {proposal.proposed_by?.username || 'Unknown'} · {new Date(proposal.server_updated_at).toLocaleDateString()}</small>
                  </div>
                ))}
              </div>
            ) : (
              <p className="fm-map-empty">No edit proposals yet.</p>
            )}
          </div>
        )}

        {activeTab === 'flags' && (
          <div className="fm-map-detail-section">
            {canAddFlag && (
              <form onSubmit={handleFlagSubmit} className="fm-map-form">
                <h4>Report an Issue</h4>
                <label>
                  Reason
                  <select value={flagForm.reason} onChange={(e) => setFlagForm({ ...flagForm, reason: e.target.value })} required>
                    <option value="inaccurate">Inaccurate Information</option>
                    <option value="closed">Permanently Closed</option>
                    <option value="duplicate">Duplicate Place</option>
                    <option value="inappropriate">Inappropriate Content</option>
                    <option value="spam">Spam / Fake</option>
                    <option value="other">Other</option>
                  </select>
                </label>
                <label>
                  Note
                  <textarea value={flagForm.detail} onChange={(e) => setFlagForm({ ...flagForm, detail: e.target.value })} placeholder="Additional details..." rows={3} />
                </label>
                {flagError && <p className="fm-map-error">{flagError}</p>}
                <button type="submit" disabled={submittingFlag || !flagForm.reason}>
                  {submittingFlag ? 'Submitting...' : 'Submit Report'}
                </button>
              </form>
            )}
            {loadingFlags ? (
              <p>Loading reports...</p>
            ) : flags.length ? (
              <div className="fm-map-flags-list">
                {flags.map((flag) => (
                  <div key={flag.id} className="fm-map-flag-item">
                    <div className="fm-map-flag-header">
                      <span className={`status-${flag.status}`}>{flag.status}</span>
                    </div>
                    <p><strong>Reason:</strong> {flag.reason}</p>
                    {flag.note && <p>{flag.note}</p>}
                    <small>By {flag.flagged_by?.username || 'Anonymous'} · {new Date(flag.server_updated_at).toLocaleDateString()}</small>
                    {flag.status !== 'open' && (
                      <p className="fm-map-flag-resolution">Resolution: {flag.resolution_note || 'No resolution recorded'}</p>
                    )}
                  </div>
                ))}
              </div>
            ) : (
              <p className="fm-map-empty">No reports for this place.</p>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

/* ───────────────────────── Community Map Main Component ───────────────────────── */

export default function CommunityMap() {
  const navigate = useNavigate()
  const hasSession = auth.hasSession()
  const { access } = useAccess()

  useEffect(() => {
    if (!hasSession) navigate('/login', { replace: true })
  }, [hasSession, navigate])

  if (!hasSession) return null

  // Permissions
  const canViewPlaces = access?.can('places.view')
  const canAddPlace = access?.can(ACTION_PERMISSIONS.addPlace)
  const canEditPlace = access?.can(ACTION_PERMISSIONS.editPlace)
  const canDeletePlace = access?.can(ACTION_PERMISSIONS.deletePlace)

  // State
  const [places, setPlaces] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [selectedPlace, setSelectedPlace] = useState(null)
  const [mapCenter, setMapCenter] = useState([0, 0])
  const [mapZoom, setMapZoom] = useState(13)
  const [userLocation, setUserLocation] = useState(null)
  const [showUserLocation, setShowUserLocation] = useState(false)
  const [filters, setFilters] = useState({ category: '', radius: 5000, bounds: null })
  const [showFilters, setShowFilters] = useState(false)

  // Load places
  const loadPlaces = useCallback(async () => {
    if (!canViewPlaces) return
    setLoading(true)
    setError(null)
    try {
      const params = { ...filters }
      if (userLocation) {
        params.lat = userLocation.lat
        params.lng = userLocation.lng
        params.radius = filters.radius
      } else if (filters.bounds) {
        params.bounds = filters.bounds.join(',')
      }
      const data = await mapApi.listPlaces(params)
      setPlaces(data)
    } catch (e) {
      setError(e.message)
    } finally {
      setLoading(false)
    }
  }, [canViewPlaces, filters, userLocation])

  useEffect(() => {
    loadPlaces()
  }, [loadPlaces])

  // Geolocation
  const requestLocation = useCallback(() => {
    if (!navigator.geolocation) return
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const loc = { lat: pos.coords.latitude, lng: pos.coords.longitude }
        setUserLocation(loc)
        setMapCenter([loc.lat, loc.lng])
        setShowUserLocation(true)
      },
      (err) => console.warn('Geolocation denied', err),
      { enableHighAccuracy: true, timeout: 10000 }
    )
  }, [])

  // Map click to add place
  const handleMapClick = useCallback((lat, lng) => {
    if (!canAddPlace) return
    // Could open a "add place" modal here with pre-filled coords
    console.log('Map clicked at', lat, lng)
  }, [canAddPlace])

  // Category filter options
  const [categories, setCategories] = useState([])
  useEffect(() => {
    let cancelled = false
    mapApi.listCategories().then(data => {
      if (!cancelled) setCategories(data)
    }).catch(console.error)
    return () => { cancelled = true }
  }, [])

  const filteredPlaces = useMemo(() => {
    if (!filters.category) return places
    return places.filter(p => p.category_id === filters.category)
  }, [places, filters.category])

  if (!canViewPlaces) {
    return (
      <div className="fm-map-container">
        <div className="fm-map-permission-denied">
          <h2>Community Map</h2>
          <p>You don't have permission to view the community map.</p>
          <p>Required permission: <code>places.view</code></p>
        </div>
      </div>
    )
  }

  return (
    <div className="fm-map-container">
      <div className="fm-map-toolbar">
        <h2>Community Map</h2>
        <div className="fm-map-toolbar-actions">
          {showFilters && (
            <div className="fm-map-filters">
              <select
                value={filters.category}
                onChange={(e) => setFilters({ ...filters, category: e.target.value })}
                aria-label="Filter by category"
              >
                <option value="">All Categories</option>
                {categories.map((cat) => (
                  <option key={cat.id} value={cat.id}>{cat.name}</option>
                ))}
              </select>
              <label>
                Radius (m)
                <input
                  type="number"
                  min="100"
                  max="50000"
                  step="100"
                  value={filters.radius}
                  onChange={(e) => setFilters({ ...filters, radius: Number(e.target.value) })}
                />
              </label>
              <button onClick={requestLocation} disabled={showUserLocation}>
                {showUserLocation ? 'Located' : 'Use My Location'}
              </button>
              <button onClick={() => setShowFilters(false)}>Hide Filters</button>
            </div>
          )}
          {!showFilters && (
            <button onClick={() => setShowFilters(true)}>Filters</button>
          )}
          {canAddPlace && (
            <button className="fm-map-add-place-btn" onClick={() => navigate('/map/add-place')}>
              + Add Place
            </button>
          )}
        </div>
      </div>

      <div className="fm-map-main">
        <div className="fm-map-map-wrapper" style={{ height: 'calc(100vh - 140px)' }}>
          <MapContainer
            center={mapCenter}
            zoom={mapZoom}
            minZoom={2}
            maxZoom={19}
            style={{ height: '100%', width: '100%' }}
            onMoveEnd={(e) => {
              const center = e.target.getCenter()
              const zoom = e.target.getZoom()
              setMapCenter([center.lat, center.lng])
              setMapZoom(zoom)
              if (!userLocation) {
                const bounds = e.target.getBounds()
                setFilters({ ...filters, bounds: [bounds.getWest(), bounds.getSouth(), bounds.getEast(), bounds.getNorth()] })
              }
            }}
          >
            <TileLayer
              attribution={TILE_ATTRIBUTION}
              url={buildTileUrl()}
            />
            <MapClickHandler onMapClick={handleMapClick} />
            <FitBoundsHandler points={filteredPlaces.map(p => ({ lat: p.lat, lng: p.lng }))} />
            {showUserLocation && userLocation && (
              <Marker position={[userLocation.lat, userLocation.lng]} icon={iconMe}>
                <Popup>Your Location</Popup>
              </Marker>
            )}
            {filteredPlaces.map((place) => (
              <Marker
                key={place.id}
                position={[place.lat, place.lng]}
                icon={makeCategoryPin(place.category_id, place.category?.name)}
              >
                <Popup>
                  <div className="fm-map-popup">
                    <strong>{place.name}</strong>
                    <br />
                    <small>{place.category?.name || place.category_id}</small>
                    <br />
                    <button onClick={() => setSelectedPlace(place)}>View Details</button>
                  </div>
                </Popup>
              </Marker>
            ))}
          </MapContainer>
        </div>

        {selectedPlace && (
          <PlaceDetailPanel
            place={selectedPlace}
            onClose={() => setSelectedPlace(null)}
            access={access}
          />
        )}
      </div>

      {loading && <div className="fm-map-loading">Loading places…</div>}
      {error && <div className="fm-map-error-banner">{error}</div>}
    </div>
  )
}