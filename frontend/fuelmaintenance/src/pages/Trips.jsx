import { createGpsNoiseFilter, Verdict } from '../utils/gpsNoiseFilter'
import { consumptionUnit, distanceUnit, distanceValue, fmtConsumption, fmtDistance, fmtSpeed, fmtVolume, priceUnit, toKm, toLitres, toPricePerLitre, useUnits, volumeUnit, volumeValue } from '../utils/units'
import { useEffect, useMemo, useRef, useState } from 'react'
import { createTrip, fetchTripFuelStatus, fetchTripSummary, updateFuelRecord, listTrips, listMaintenanceReminders } from '../api/resources'
import { completeTrip as completeOdometerTrip, confirmOdometer, startTrip as startOdometerTrip, uploadTripPoints } from '../api/trips'
import OdometerPrompt from '../components/ui/OdometerPrompt'
import TripRefillDialog from '../components/ui/TripRefillDialog'
import TripReplay from '../components/ui/TripReplay'
import InsightsSummary from '../components/ui/InsightsSummary'
import ShareTripPanel from '../components/ui/ShareTripPanel'
import { UpgradeNotice } from '../components/ui/UpgradePrompt'
import { drivingInsights } from '../utils/drivingInsights'
import { MapView } from '../components/ui/MapView'
import TripPlanner from '../components/ui/TripPlanner'
import LocationSearchInput from '../components/ui/LocationSearchInput'
import './Trips.css'

function formatUgxShort(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  if (Math.abs(number) >= 1000000) return `${(number / 1000000).toFixed(1)}M`
  if (Math.abs(number) >= 1000) return `${Math.round(number / 1000)}K`
  return String(Math.round(number))
}

function formatUgx(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  return formatUgxShort(number)
}

function formatNumber(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  return number.toLocaleString('en-UG')
}

function formatKm(km) {
  const number = Number(km)
  if (!Number.isFinite(number)) return '—'
  return distanceValue(number).toFixed(1)
}

function formatMin(sec) {
  const total = Number(sec)
  if (!Number.isFinite(total)) return '—'
  const m = Math.round(total / 60)
  if (m >= 60) return `${Math.floor(m / 60)}h ${m % 60}m`
  return `${m} min`
}

function formatDiff(value, unit) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  const sign = number > 0 ? '+' : ''
  if (unit === 'UGX') return `${sign}${Math.round(number).toLocaleString('en-UG')}`
  return `${sign}${number.toFixed(1)} ${unit}`
}

function formatDiffMin(seconds) {
  const total = Number(seconds)
  if (!Number.isFinite(total)) return '—'
  const sign = total > 0 ? '+' : ''
  const m = Math.round(total / 60)
  if (m >= 60) return `${sign}${Math.floor(m / 60)}h ${Math.abs(m) % 60}m`
  return `${sign}${m} min`
}

function formatDuration(seconds) {
  const total = Number(seconds)
  if (!Number.isFinite(total) || total <= 0) return '—'
  const hours = Math.floor(total / 3600)
  const minutes = Math.round((total % 3600) / 60)
  if (hours && minutes) return `${hours}h ${minutes}m`
  if (hours) return `${hours}h`
  return `${minutes} min`
}

function formatDateTime(value) {
  if (!value) return '—'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return String(value)
  return date.toLocaleString('en-GB', { day: '2-digit', month: 'short', hour: '2-digit', minute: '2-digit' })
}

function localDateTimeValue(date) {
  const pad = (part) => String(part).padStart(2, '0')
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`
}

function tripConsumption(trip) {
  const liters = Number(trip.fuel_consumed_liters)
  const km = Number(trip.distance_km)
  if (Number.isFinite(liters) && Number.isFinite(km) && km > 0) return (liters / km) * 100
  return null
}

function dayKey(value) {
  return String(value ?? '').slice(0, 10)
}

function summarizeTrips(rows) {
  const distances = rows.map((trip) => Number(trip.distance_km)).filter(Number.isFinite)
  const fuels = rows.map((trip) => Number(trip.fuel_consumed_liters)).filter(Number.isFinite)
  const durations = rows.map((trip) => Number(trip.duration_seconds)).filter(Number.isFinite)
  const consumptions = rows.map(tripConsumption).filter(Number.isFinite)
  const sum = (values) => values.reduce((total, value) => total + value, 0)
  return {
    count: rows.length,
    distance: distances.length ? sum(distances) : null,
    fuel: fuels.length ? sum(fuels) : null,
    duration: durations.length ? sum(durations) : null,
    consumption: consumptions.length ? sum(consumptions) / consumptions.length : null,
    month_distance_km: distances.length ? sum(distances) : null,
    month_fuel_liters: fuels.length ? sum(fuels) : null,
  }
}

const ODO_PROMPT_KEY = 'fuelmaintenance.odometerPrompt'

export default function Trips({ onBack, vehicle, access }) {
  useUnits()
  const vehicleId = vehicle?.rawId ?? vehicle?.id ?? null
  // A trip in a vehicle that is not stored: kept apart from every real vehicle's data. People assigned
  // to specific vehicles may only record trips in those, so for them it is not an option.
  const canUnknown = access?.vehicleScope === 'all'
  const [unknownPick, setUnknownPick] = useState(false)
  const unknown = unknownPick || !vehicleId
  const canRecord = unknown ? canUnknown : true
  const tripVehicleId = unknown ? null : vehicleId
  const tripFilter = unknown ? { vehicle: 'none' } : { vehicle: vehicleId }
  const [trips, setTrips] = useState([])
  const [summary, setSummary] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [reloadKey, setReloadKey] = useState(0)
  const [expandedTrip, setExpandedTrip] = useState(null)
  const [replayTrip, setReplayTrip] = useState(null)
  const [shareTrip, setShareTrip] = useState(null)
  const [odoAsk, setOdoAsk] = useState(null)
  const [askOdo, setAskOdo] = useState(() => {
    try { return localStorage.getItem(ODO_PROMPT_KEY) !== 'off' } catch { return true }
  })
  const [isFormOpen, setIsFormOpen] = useState(false)
  const [isPlannerOpen, setIsPlannerOpen] = useState(false)
  const [saving, setSaving] = useState(false)
  const [formError, setFormError] = useState(null)
  const [savedMessage, setSavedMessage] = useState('')
  const [plannedEstimate, setPlannedEstimate] = useState(null)
  const [tripComparison, setTripComparison] = useState(null)
  const [startLocation, setStartLocation] = useState('')
  const [destination, setDestination] = useState('')
  const [reminders, setReminders] = useState([])
  const [endOdometer, setEndOdometer] = useState('')
  const [form, setForm] = useState(() => {
    const now = new Date()
    const earlier = new Date(now.getTime() - 60 * 60 * 1000)
    return {
      start_location: '',
      destination: '',
      started_at: localDateTimeValue(earlier),
      ended_at: localDateTimeValue(now),
      distance_km: '',
      fuel_consumed_liters: '',
      fuel_price_per_liter: '',
      notes: '',
    }
  })

  /* ── Map-based location picking ── */
  const [startMapCoords, setStartMapCoords] = useState(null)
  const [destMapCoords, setDestMapCoords] = useState(null)

  function handleStartMapSelect(lat, lng) {
    setStartMapCoords({ lat, lng })
    setForm((current) => ({ ...current, start_location: `Lat ${lat.toFixed(4)}, Lng ${lng.toFixed(4)}` }))
  }

  function handleDestMapSelect(lat, lng) {
    setDestMapCoords({ lat, lng })
    setForm((current) => ({ ...current, destination: `Lat ${lat.toFixed(4)}, Lng ${lng.toFixed(4)}` }))
  }

  /* Place-search picks (from the dropdown) also drop a pin on the form maps. */
  function handleStartSearchSelect(place) {
    setStartMapCoords({ lat: place.lat, lng: place.lng })
  }

  function handleDestSearchSelect(place) {
    setDestMapCoords({ lat: place.lat, lng: place.lng })
  }

  const canAddTrips = Boolean(access?.can('trips.add'))
  const activeTrip = trips.find((trip) => !trip.ended_at)
  const currentOdometer = Number(vehicle?.odometer ?? vehicle?.odometer_km ?? 0)

  /* ── Real-time GPS trip recording ── */
  const [isRecording, setIsRecording] = useState(false)
  const [tripPoints, setTripPoints] = useState([])
  const [tripWatchId, setTripWatchId] = useState(null)
  const [tripStartTime, setTripStartTime] = useState(null)
  const [tripDestination, setTripDestination] = useState('')
  const [tripStartLocation, setTripStartLocation] = useState('')
  const [tripRecordingError, setTripRecordingError] = useState(null)
  // Live GPS health, shown while recording so "no fix yet" is visible instead of a silent blank map.
  const [lastFix, setLastFix] = useState(null) // [lat, lng] of the newest raw fix, even if the noise filter drops it
  const [gpsStatus, setGpsStatus] = useState({ state: 'idle', accuracy: null })
  const startPlaceResolvedRef = useRef(false)
  const restoredForMountRef = useRef(false)

  const TRIP_STORAGE_KEY = 'fuelmaintenance.inProgressTrip'

  // Persist the in-progress trip so a reload doesn't lose recorded points.
  useEffect(() => {
    if (!isRecording) return
    try {
      localStorage.setItem(TRIP_STORAGE_KEY, JSON.stringify({
        vehicleId,
        tripPoints,
        tripStartTime,
        tripDestination,
        tripStartLocation,
        plannedEstimate,
        isRecording: true,
      }))
    } catch {
      /* storage unavailable — ignore */
    }
  }, [isRecording, tripPoints, tripStartTime, tripDestination, tripStartLocation, plannedEstimate, vehicleId])

  // Restore an in-progress trip after a reload so the live journey isn't lost.
  useEffect(() => {
    if (restoredForMountRef.current) return
    if (!canRecord) return
    restoredForMountRef.current = true
    let saved = null
    try {
      const raw = localStorage.getItem(TRIP_STORAGE_KEY)
      if (raw) saved = JSON.parse(raw)
    } catch {
      saved = null
    }
    if (!saved || saved.vehicleId !== vehicleId || !saved.isRecording) return
    // eslint-disable-next-line react-hooks/set-state-in-effect
    if (Array.isArray(saved.tripPoints)) setTripPoints(saved.tripPoints)
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setTripStartTime(saved.tripStartTime ?? null)
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setTripDestination(saved.tripDestination ?? '')
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setTripStartLocation(saved.tripStartLocation ?? '')
    // eslint-disable-next-line react-hooks/set-state-in-effect
    if (saved.plannedEstimate) setPlannedEstimate(saved.plannedEstimate)
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setIsRecording(true)
    setTripRecordingError(null)
    startPlaceResolvedRef.current = Boolean(saved.tripStartLocation)
    beginWatching()
  }, [vehicleId])

  const EARTH_RADIUS_KM = 6371

  /** Geolocation gives DOMHighResTimeStamp; older code/points may be epoch ms, undefined, or 0. */
  function toTripISO(value) {
    return toTripISOTime(value).toISOString()
  }

  function toTripISOTime(value) {
    const now = Date.now()
    const boot = now - (typeof performance !== 'undefined' ? performance.now() : 0)
    if (!Number.isFinite(value) || value <= 0) return new Date(now)
    // Epoch milliseconds (>= year 2001) convert directly; anything smaller is high-res relative to boot.
    if (value > 1e12) return new Date(value)
    return new Date(boot + value)
  }

  function haversineDistance(lat1, lon1, lat2, lon2) {
    const toRad = (deg) => (deg * Math.PI) / 180
    const dLat = toRad(lat2 - lat1)
    const dLon = toRad(lon2 - lon1)
    const a =
      Math.sin(dLat / 2) ** 2 +
      Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2
    return 2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt(a))
  }

  function formatDistance(km) {
    const n = Number(km)
    if (!Number.isFinite(n)) return '—'
    return distanceValue(n).toFixed(2)
  }

  /** "0.34760, 32.58250" — precise coordinate label used as fallback / suffix. */
  function formatCoords(lat, lng) {
    return `${lat.toFixed(5)}, ${lng.toFixed(5)}`
  }

  /** Resolve a short place name for a coordinate via OSM Nominatim
   *  (free, no API key — same data source as the map tiles). */
  async function reverseGeocode(lat, lng) {
    try {
      const res = await fetch(
        `/osm-geocode/reverse?format=jsonv2&zoom=16&lat=${lat}&lon=${lng}`,
        { headers: { Accept: 'application/json' } },
      )
      if (!res.ok) return null
      const data = await res.json()
      const a = data.address || {}
      const label = [a.road, a.suburb || a.village || a.town || a.city || a.county]
        .filter(Boolean)
        .slice(0, 2)
        .join(', ')
      return label || (data.display_name ? data.display_name.split(',').slice(0, 2).join(',').trim() : null)
    } catch {
      return null
    }
  }

  function formatSpeed(kmh) {
    const n = Number(kmh)
    if (!Number.isFinite(n)) return '—'
    return n.toFixed(0)
  }

  /** Why GPS cannot work here, in plain words, or null when it can. */
  function gpsBlocker() {
    if (!navigator.geolocation) return 'This browser has no location support. Try Chrome, Edge or Firefox.'
    if (typeof window !== 'undefined' && window.isSecureContext === false) {
      return 'Browsers only share location on secure (https) pages. Open the app over https.'
    }
    return null
  }

  function explainGeoError(err) {
    if (err?.code === 1) return 'Location permission is blocked. Click the lock icon in the address bar, allow Location, then start again.'
    if (err?.code === 2) return 'Your device cannot determine its location right now. Check that location services/Wi-Fi are on.'
    return err?.message || 'Unable to access GPS.'
  }

  /** Warm the GPS up and show where you are before (and while) the trip starts. */
  function warmUpLocation() {
    if (gpsBlocker()) return
    setGpsStatus((s) => (s.state === 'ok' ? s : { state: 'locating', accuracy: null }))
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setLastFix([pos.coords.latitude, pos.coords.longitude])
        setGpsStatus({ state: 'ok', accuracy: pos.coords.accuracy })
      },
      (err) => setGpsStatus({ state: err?.code === 1 ? 'denied' : 'error', accuracy: null, message: explainGeoError(err) }),
      { enableHighAccuracy: false, maximumAge: 300000, timeout: 8000 },
    )
  }

  // Look up the position as soon as the page opens so the map and Start button are ready.
  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    warmUpLocation()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  // While recording with no accepted point yet, tell the person what is going on.
  useEffect(() => {
    if (!isRecording || tripPoints.length > 0) return undefined
    const t = setTimeout(() => {
      setGpsStatus((s) => (s.state === 'ok' ? s : {
        ...s, state: 'slow',
        message: 'Still looking for a GPS signal. Move near a window or outdoors. Desktop browsers can take a minute; the trip starts recording the moment a position arrives.',
      }))
    }, 15000)
    return () => clearTimeout(t)
  }, [isRecording, tripPoints.length])

  function beginWatching() {
    if (gpsBlocker()) return
    // Drops wrong first fixes, jumps and drift while parked before they count as movement.
    const noise = createGpsNoiseFilter()
    const onPosition = (pos) => {
        const { latitude, longitude, speed, heading, altitude, accuracy } = pos.coords
        setLastFix([latitude, longitude])
        setGpsStatus({ state: 'ok', accuracy })
        const verdict = noise.add({ latitude, longitude, time: pos.timestamp, accuracy, speed })
        if (verdict !== Verdict.ACCEPT) return
        setTripPoints((prev) => [...prev, {
          latitude,
          longitude,
          timestamp: pos.timestamp,
          speed_kmh: Number.isFinite(speed) && speed >= 0 ? speed * 3.6 : null,
          heading: Number.isFinite(heading) ? heading : null,
          altitude: Number.isFinite(altitude) ? altitude : null,
        }])
        // Resolve the real start place from the first GPS fix (keep user-typed text).
        if (!startPlaceResolvedRef.current) {
          startPlaceResolvedRef.current = true
          reverseGeocode(latitude, longitude).then((place) => {
            const label = place
              ? `${place} (${formatCoords(latitude, longitude)})`
              : formatCoords(latitude, longitude)
            setTripStartLocation((current) => current || label)
          })
        }
    }
    // Quick coarse fix first (network/Wi-Fi/cached): the trip gets a start point in about a second
    // while the high-accuracy GPS is still warming up.
    navigator.geolocation.getCurrentPosition(onPosition, () => {}, {
      enableHighAccuracy: false, maximumAge: 120000, timeout: 5000,
    })
    const watchId = navigator.geolocation.watchPosition(
      onPosition,
      (err) => {
        // A timeout only means "no fix yet": keep waiting rather than abandoning the trip.
        if (err.code === 3) return
        if (err.code === 2) {
          // No signal for now (tunnel, indoors): keep the trip and keep trying.
          setGpsStatus((st) => ({ ...st, state: 'slow', message: explainGeoError(err) }))
          return
        }
        setTripRecordingError(explainGeoError(err))
        setGpsStatus({ state: 'denied', accuracy: null, message: explainGeoError(err) })
        setIsRecording(false)
      },
      { enableHighAccuracy: true, maximumAge: 5000, timeout: 30000 },
    )
    setTripWatchId(watchId)
  }

  // Optional odometer check before/after a GPS trip. Never blocks the trip: skipping or a failure just carries on.
  function readingFromUser(kind) {
    if (!askOdo || unknown || !vehicleId || !access?.can('trips.add')) return Promise.resolve(null)
    return new Promise((resolve) => setOdoAsk({ kind, resolve }))
  }

  async function confirmReading(kind) {
    const reading = await readingFromUser(kind)
    if (reading === null) return null
    try { await confirmOdometer(vehicleId, reading) } catch (err) { setTripRecordingError(err.message) }
    return reading
  }

  // The reading confirmed at the start of this trip: a refill logged before setting off reuses it.
  const startReadingRef = useRef(null)

  function setAskOdometer(on) {
    setAskOdo(on)
    try { localStorage.setItem(ODO_PROMPT_KEY, on ? 'on' : 'off') } catch { /* ignore */ }
  }

  // Refills logged before/during a trip. GPS trips only get a server id when they end, so these wait here and are attached then.
  const pendingFuelRef = useRef([])
  const [refillAsk, setRefillAsk] = useState(null)
  const [askRefill, setAskRefillState] = useState(() => { try { return localStorage.getItem('fm-refill-prompt') !== 'off' } catch { return true } })
  const [tripFuel, setTripFuel] = useState(null)
  const canLogFuel = Boolean(access?.can('fuel.add')) && !unknown

  function setAskRefill(on) {
    setAskRefillState(on)
    try { localStorage.setItem('fm-refill-prompt', on ? 'on' : 'off') } catch { /* ignore */ }
  }

  function promptRefill(mode, tripId) {
    return new Promise((resolve) => setRefillAsk({ mode, tripId, resolve }))
  }

  async function refillBeforeStart() {
    if (!askRefill || !vehicle || unknown || !canLogFuel) return
    const record = await promptRefill('before', null)
    if (record) pendingFuelRef.current.push(record.id)
  }

  async function logTripFuel(tripId) {
    const record = await promptRefill('during', tripId)
    if (record && !tripId) pendingFuelRef.current.push(record.id)
    if (record && tripId) refreshTripFuel()
  }

  async function attachPendingFuel(tripId) {
    const ids = pendingFuelRef.current
    pendingFuelRef.current = []
    await Promise.all(ids.map((id) => updateFuelRecord(id, { trip: tripId }).catch(() => null)))
  }

  useEffect(() => {
    if (!activeTrip) { setTripFuel(null); return undefined }
    let cancelled = false
    fetchTripFuelStatus(activeTrip.id).then((status) => { if (!cancelled) setTripFuel(status) }).catch(() => {})
    return () => { cancelled = true }
  }, [activeTrip?.id, reloadKey]) // eslint-disable-line react-hooks/exhaustive-deps

  function refreshTripFuel() {
    if (!activeTrip) { setTripFuel(null); return }
    fetchTripFuelStatus(activeTrip.id).then(setTripFuel).catch(() => {})
  }

  async function startTrip() {
    const blocked = gpsBlocker()
    if (blocked) {
      setTripRecordingError(blocked)
      return
    }
    warmUpLocation()
    startReadingRef.current = await confirmReading('start')
    await refillBeforeStart()
    setTripRecordingError(null)
    setTripPoints([])
    setTripStartTime(Date.now())
    startPlaceResolvedRef.current = false
    setIsRecording(true)
    beginWatching()
  }

  async function startTripFromPlan(planData) {
    const blocked = gpsBlocker()
    if (blocked) {
      setTripRecordingError(blocked)
      return
    }
    if (!planData) return
    warmUpLocation()
    // Store the planned estimate so we can compare after the trip.
    setPlannedEstimate(planData)
    setTripComparison(null)
    // Pre-fill start/destination from the plan.
    setTripStartLocation(planData.startLocation || '')
    setTripDestination(planData.destination || '')
    // Begin GPS recording.
    setIsPlannerOpen(false)
    startReadingRef.current = await confirmReading('start')
    await refillBeforeStart()
    setTripRecordingError(null)
    setTripPoints([])
    setTripStartTime(Date.now())
    startPlaceResolvedRef.current = false
    setIsRecording(true)
    // Close the planner modal.
    setIsPlannerOpen(false)
    beginWatching()
  }

  async function stopTrip() {
    if (tripWatchId !== null) {
      navigator.geolocation.clearWatch(tripWatchId)
      setTripWatchId(null)
    }

    if (!canRecord || tripPoints.length < 2) {
      setIsRecording(false)
      setTripRecordingError('Not enough GPS points recorded to save a trip.')
      return
    }

    const start = tripPoints[0]
    const end = tripPoints[tripPoints.length - 1]
    let totalDistance = 0
    for (let i = 1; i < tripPoints.length; i++) {
      totalDistance += haversineDistance(
        tripPoints[i - 1].latitude,
        tripPoints[i - 1].longitude,
        tripPoints[i].latitude,
        tripPoints[i].longitude,
      )
    }
    const startTimeMs = toTripISOTime(start.timestamp).getTime()
    const endTimeMs = toTripISOTime(end.timestamp).getTime()
    const durationSeconds = Math.max(0, (endTimeMs - startTimeMs) / 1000)
    // Keep end strictly after start — backend validates ended_at > started_at.
    const startedAt = toTripISO(start.timestamp)
    let endedAt = toTripISO(end.timestamp)
    if (endedAt <= startedAt) {
      endedAt = new Date(toTripISOTime(start.timestamp).getTime() + 1000).toISOString()
    }

    // Resolve real place names + coordinates from the map (keep user-typed text).
    const [startPlace, endPlace] = await Promise.all([
      tripStartLocation.trim() ? null : reverseGeocode(start.latitude, start.longitude),
      tripDestination.trim() ? null : reverseGeocode(end.latitude, end.longitude),
    ])
    const startLabel = tripStartLocation.trim()
      || (startPlace ? `${startPlace} (${formatCoords(start.latitude, start.longitude)})` : formatCoords(start.latitude, start.longitude))
    const destLabel = tripDestination.trim()
      || (endPlace ? `${endPlace} (${formatCoords(end.latitude, end.longitude)})` : formatCoords(end.latitude, end.longitude))

    setSaving(true)
    try {
      const gpsSummary = tripPoints.length
        ? `${tripPoints.length} GPS points. Start ${formatCoords(start.latitude, start.longitude)} → End ${formatCoords(end.latitude, end.longitude)}.`
        : ''
      const payload = {
        ...(tripVehicleId ? { vehicle: tripVehicleId } : {}),
        start_location: startLabel,
        destination: destLabel,
        started_at: startedAt,
        ended_at: endedAt,
        distance_km: Math.round(totalDistance * 100) / 100,
      }
      if (gpsSummary) payload.notes = gpsSummary
      const created = await createTrip(payload)
      if (created?.id) await attachPendingFuel(created.id)
      let trailNote = ''
      try {
        const num = (v, d) => (Number.isFinite(Number(v)) && v !== null ? Number(Number(v).toFixed(d)) : undefined)
        const body = tripPoints.map((p) => {
          const o = {
            latitude: num(p.latitude, 6),
            longitude: num(p.longitude, 6),
            timestamp: toTripISO(p.timestamp),
          }
          const sp = num(p.speed_kmh, 2)
          if (sp !== undefined) o.speed_kmh = sp
          const hd = num(((Number(p.heading) % 360) + 360) % 360, 1)
          if (p.heading !== null && p.heading !== undefined && hd !== undefined) o.heading = hd
          const al = num(p.altitude, 2)
          if (al !== undefined) o.altitude = al
          return o
        })
        if (created?.id && body.length) await uploadTripPoints(created.id, body)
      } catch {
        trailNote = ' The trail could not be saved.'
      }
      await confirmReading('end')
      const [rows, tripSummary, maintenanceReminders] = await Promise.all([
        listTrips(tripFilter),
        fetchTripSummary(tripFilter),
        access?.can('maintenance.view') && !unknown
          ? listMaintenanceReminders({ vehicle: vehicleId })
          : [],
      ])
      setTrips(rows)
      const monthDistances = rows.map((trip) => Number(trip.distance_km)).filter(Number.isFinite)
      const monthFuels = rows.map((trip) => Number(trip.fuel_consumed_liters)).filter(Number.isFinite)
      const sum = (values) => values.reduce((total, value) => total + value, 0)
      const monthlyStats = {
        trip_count: rows.length,
        distance_km: monthDistances.length ? sum(monthDistances) : null,
        fuel_used_liters: monthFuels.length ? sum(monthFuels) : null,
      }
      const mergedSummary = {
        ...tripSummary,
        this_month: { ...tripSummary?.this_month, ...monthlyStats },
      }
      setSummary(mergedSummary)
      setReminders(maintenanceReminders || [])
      const actualDistance = Math.round(totalDistance * 100) / 100
      const actualDuration = durationSeconds
      const actualFuel = plannedEstimate?.consumption
        ? (actualDistance * plannedEstimate.consumption) / 100
        : null
      const actualCost = actualFuel !== null && plannedEstimate?.fuelPrice
        ? actualFuel * plannedEstimate.fuelPrice
        : null
      if (plannedEstimate) {
        setTripComparison({
          planned: plannedEstimate,
          actual: {
            distanceKm: actualDistance,
            durationSec: actualDuration,
            fuelLiters: actualFuel,
            cost: actualCost,
            startLocation: startLabel,
            destination: destLabel,
          },
        })
      }
      setSavedMessage(
        `${startLabel} → ${destLabel} recorded (${formatDistance(totalDistance)} ${distanceUnit()}).${trailNote}`,
      )
      setPlannedEstimate(null)
    } catch (err) {
      setTripRecordingError(err.message || 'Failed to save GPS trip.')
    } finally {
      setSaving(false)
      setIsRecording(false)
      setTripPoints([])
      setTripStartTime(null)
      setTripDestination('')
      setTripStartLocation('')
      setTripWatchId(null)
      startPlaceResolvedRef.current = false
      try { localStorage.removeItem(TRIP_STORAGE_KEY) } catch { /* ignore */ }
    }
  }

  useEffect(() => {
    return () => {
      if (tripWatchId !== null) {
        navigator.geolocation.clearWatch(tripWatchId)
      }
    }
  }, [tripWatchId])

  const liveInsights = useMemo(
    () => (isRecording && tripPoints.length >= 2 ? drivingInsights(tripPoints, null) : null),
    [isRecording, tripPoints],
  )
  const totalDistanceKm = useMemo(() => {
    let d = 0
    for (let i = 1; i < tripPoints.length; i++) {
      d += haversineDistance(
        tripPoints[i - 1].latitude,
        tripPoints[i - 1].longitude,
        tripPoints[i].latitude,
        tripPoints[i].longitude,
      )
    }
    return d
  }, [tripPoints])

  const currentDurationSeconds = useMemo(() => {
    if (!tripStartTime || tripPoints.length === 0) return 0
    return (Date.now() - tripStartTime) / 1000
  }, [tripStartTime, tripPoints.length])

  const currentAvgSpeed = useMemo(() => {
    const hours = currentDurationSeconds / 3600
    return hours > 0 ? totalDistanceKm / hours : 0
  }, [totalDistanceKm, currentDurationSeconds])

  useEffect(() => {
    if (!canRecord) {
      setTrips([])
      setSummary(null)
      setLoading(false)
      return undefined
    }
    let cancelled = false
    setLoading(true)
    setError(null)
    Promise.all([listTrips(tripFilter), fetchTripSummary(tripFilter)])
      .then(([rows, tripSummary]) => {
        if (cancelled) return
        // Compute monthly aggregates from trips data for alignment with Dashboard
        const monthDistances = rows.map((trip) => Number(trip.distance_km)).filter(Number.isFinite)
        const monthFuels = rows.map((trip) => Number(trip.fuel_consumed_liters)).filter(Number.isFinite)
        const sum = (values) => values.reduce((total, value) => total + value, 0)
        const monthlyStats = {
          trip_count: rows.length,
          distance_km: monthDistances.length ? sum(monthDistances) : null,
          fuel_used_liters: monthFuels.length ? sum(monthFuels) : null,
        }
        // Merge API summary with local monthly stats (local takes precedence for month fields)
        const mergedSummary = {
          ...tripSummary,
          this_month: { ...tripSummary?.this_month, ...monthlyStats },
        }
        setTrips(rows)
        setSummary(mergedSummary)
        setLoading(false)
      })
      .catch((err) => {
        if (cancelled) return
        setError(err.message)
        setLoading(false)
      })
    return () => { cancelled = true }
  }, [vehicleId, reloadKey, unknownPick]) // eslint-disable-line react-hooks/exhaustive-deps

  const orderedTrips = useMemo(
    () => [...trips].sort((a, b) => String(b.started_at || b.created_at).localeCompare(String(a.started_at || a.created_at))),
    [trips],
  )

  const todayTrips = useMemo(() => {
    const today = new Date().toISOString().slice(0, 10)
    return orderedTrips.filter((trip) => dayKey(trip.started_at) === today)
  }, [orderedTrips])
  const yesterdayTrips = useMemo(() => {
    const yesterday = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString().slice(0, 10)
    return orderedTrips.filter((trip) => dayKey(trip.started_at) === yesterday)
  }, [orderedTrips])
  const todayStats = summarizeTrips(todayTrips)
  const yesterdayStats = summarizeTrips(yesterdayTrips)
  const comparisonReady = todayStats.count > 0 && yesterdayStats.count > 0
  // efficiencyGain: positive = fuel efficiency improved (consumption decreased),
  // negative = fuel efficiency worsened (consumption increased)
  const efficiencyGain = comparisonReady && yesterdayStats.consumption && todayStats.consumption
    ? Math.round(((yesterdayStats.consumption - todayStats.consumption) / yesterdayStats.consumption) * 100)
    : null

  async function handleStartOdometerTrip(event) {
    event.preventDefault()
    if (!canRecord || !startLocation.trim() || activeTrip) return
    setSaving(true)
    setError(null)
    setSavedMessage('')
    try {
      startReadingRef.current = null
      await refillBeforeStart()
      const started = await startOdometerTrip({
        ...(tripVehicleId ? { vehicle: tripVehicleId } : {}),
        start_location: startLocation.trim(),
        destination: destination.trim(),
      })
      if (started?.id) await attachPendingFuel(started.id)
      setStartLocation('')
      setDestination('')
      setSavedMessage('Odometer trip started. Its starting reading has been saved.')
      setReloadKey((key) => key + 1)
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  async function handleCompleteOdometerTrip(event) {
    event.preventDefault()
    if (!activeTrip || endOdometer === '') return
    setSaving(true)
    setError(null)
    setSavedMessage('')
    try {
      const completed = await completeOdometerTrip(activeTrip.id, Math.round(toKm(Number(endOdometer))))
      setEndOdometer('')
      setSavedMessage(`Odometer trip completed: ${fmtDistance(completed.distance_km, 1)}.`)
      setReloadKey((key) => key + 1)
    } catch (err) {
      setError(err.message)
    } finally {
      setSaving(false)
    }
  }

  function updateForm(event) {
    setForm((current) => ({ ...current, [event.target.name]: event.target.value }))
  }

  async function saveTrip(event) {
    event.preventDefault()
    setFormError(null)
    if (!canRecord) {
      setFormError('Select a vehicle before logging a trip.')
      return
    }
    const payload = {
      ...(tripVehicleId ? { vehicle: tripVehicleId } : {}),
      start_location: form.start_location.trim(),
      destination: form.destination.trim(),
      started_at: form.started_at,
      ended_at: form.ended_at,
      distance_km: Math.round(toKm(Number(form.distance_km)) * 100) / 100,
    }
    if (Number(form.fuel_consumed_liters) > 0) payload.fuel_consumed_liters = Math.round(toLitres(Number(form.fuel_consumed_liters)) * 1000) / 1000
    if (Number(form.fuel_price_per_liter) > 0) payload.fuel_price_per_liter = Math.round(toPricePerLitre(Number(form.fuel_price_per_liter)) * 100) / 100
    if (form.notes.trim()) payload.notes = form.notes.trim()
    setSaving(true)
    try {
      await createTrip(payload)
      const [rows, tripSummary] = await Promise.all([
        listTrips(tripFilter),
        fetchTripSummary(tripFilter),
      ])
      setTrips(rows)
      setSummary(tripSummary)
      setSavedMessage(`${payload.start_location} → ${payload.destination} recorded.`)
      setStartMapCoords(null); setDestMapCoords(null)
      setForm((current) => ({ ...current, distance_km: '', fuel_consumed_liters: '', notes: '' }))
      setIsFormOpen(false)
    } catch (err) {
      setFormError(err.message)
    } finally {
      setSaving(false)
    }
  }

  return (
    <section className="trips-view" aria-labelledby="trips-title">
      {refillAsk && (
        <TripRefillDialog
          mode={refillAsk.mode}
          vehicle={vehicle}
          tripId={refillAsk.tripId}
          knownOdometer={refillAsk.mode === 'before' ? startReadingRef.current : null}
          onDone={(record) => { refillAsk.resolve(record); setRefillAsk(null) }}
          onSkip={({ dontAsk }) => { if (dontAsk) setAskRefill(false); refillAsk.resolve(null); setRefillAsk(null) }}
        />
      )}
      {odoAsk && (
        <OdometerPrompt
          kind={odoAsk.kind}
          vehicleId={vehicleId}
          onSubmit={(reading) => { odoAsk.resolve(reading); setOdoAsk(null) }}
          onSkip={({ dontAsk }) => { if (dontAsk) setAskOdometer(false); odoAsk.resolve(null); setOdoAsk(null) }}
        />
      )}
      {vehicleId && canUnknown && (
        <div className="trip-vehicle-bar" role="group" aria-label="Vehicle for this trip">
          <button type="button" aria-pressed={!unknownPick} onClick={() => setUnknownPick(false)} disabled={isRecording}>
            {vehicle?.name || 'My vehicle'}
          </button>
          <button type="button" aria-pressed={unknownPick} onClick={() => setUnknownPick(true)} disabled={isRecording}>
            Other / unknown vehicle
          </button>
        </div>
      )}
      {unknown && canUnknown && (
        <p className="trip-notice" data-testid="unknown-vehicle-note">Recording without a stored vehicle: no fuel, cost or odometer data is attached to any of your vehicles.</p>
      )}
      <header className="trips-heading">
        <button className="trips-back" type="button" onClick={onBack} aria-label="Back to dashboard" title="Back to dashboard">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="m15 18-6-6 6-6M9 12h12" />
          </svg>
        </button>
        <div>
          <p className="trips-eyebrow">VEHICLE JOURNEYS</p>
          <h2 id="trips-title">Trips</h2>
          <p className="trips-vehicle">{vehicle ? `${vehicle.make} ${vehicle.model} · ${vehicle.registration}` : 'Select a vehicle to see trips'}</p>
        </div>
        <div className="trips-header-actions">
          <button className="trips-add-toggle" type="button" onClick={() => { setIsPlannerOpen((open) => !open); setSavedMessage('') }}>
            {isPlannerOpen ? '− CLOSE PLANNER' : '🗺 PLAN TRIP'}
          </button>
          {canAddTrips && (
            <label className="trips-odo-toggle" title="A quick odometer check before and after GPS trips keeps service reminders accurate">
              <input type="checkbox" checked={askOdo} onChange={(e) => setAskOdometer(e.target.checked)} /> Odometer check
            </label>
          )}
          {canAddTrips && (
            <button className="trips-add-toggle" type="button" onClick={() => { setIsFormOpen((open) => !open); setSavedMessage(''); setFormError(null); setStartMapCoords(null); setDestMapCoords(null) }}>
              {isFormOpen ? '− CANCEL' : '+ LOG TRIP'}
            </button>
          )}
        </div>
      </header>

      {isRecording && (
        <section className="trips-panel current-trip-panel" aria-label="Current trip recording">
          <div className="trips-section-heading">
            <div>
              <p className="trips-eyebrow">LIVE GPS TRIP</p>
              <h3>Trip in progress</h3>
            </div>
            <span className={`trip-state ${isRecording ? 'active' : 'stopped'}`}>
              <i /> {isRecording ? 'RECORDING' : 'STOPPED'}
            </span>
          </div>

          {tripRecordingError && (
            <p className="trip-notice" role="alert">{tripRecordingError}</p>
          )}
          {canLogFuel && (
            <button type="button" className="trip-toggle-button start" onClick={() => logTripFuel(null)}>LOG FUEL</button>
          )}

          <div className="route-map-live">
            <MapView
              center={tripPoints.length > 0 ? [tripPoints[tripPoints.length - 1].latitude, tripPoints[tripPoints.length - 1].longitude] : (lastFix || [0.3476, 32.5825])}
              points={tripPoints.map((p, i) => ({ lat: p.latitude, lng: p.longitude, label: `Point ${i + 1}` }))}
              markers={[
                ...(tripPoints.length > 0
                  ? [
                      {
                        lat: tripPoints[0].latitude,
                        lng: tripPoints[0].longitude,
                        type: 'start',
                        popup: 'Trip start',
                      },
                    ]
                  : []),
                ...(tripPoints.length > 0
                  ? [
                      {
                        lat: tripPoints[tripPoints.length - 1].latitude,
                        lng: tripPoints[tripPoints.length - 1].longitude,
                        type: 'current',
                        popup: 'Current position',
                      },
                    ]
                  : []),
              ]}
              height="300px"
            />
            <p className="route-map-hint">
              {tripPoints.length} GPS point{tripPoints.length === 1 ? '' : 's'} captured
              {gpsStatus.state === 'ok' && Number.isFinite(gpsStatus.accuracy) ? ` · GPS accuracy ±${Math.round(gpsStatus.accuracy)} m` : ''}
              {tripPoints.length === 0 && gpsStatus.state !== 'slow' && gpsStatus.state !== 'ok' ? ' · locating…' : ''}
            </p>
            {gpsStatus.state === 'slow' && tripPoints.length === 0 && (
              <p className="trip-notice" role="status">{gpsStatus.message}</p>
            )}
            <InsightsSummary insights={liveInsights} asOf={tripPoints.length ? new Date(tripPoints[tripPoints.length - 1].timestamp).getTime() : null} />
          </div>

          <div className="current-trip-metrics">
            <div className="trip-metric">
              <span>DISTANCE</span>
              <strong>{formatDistance(totalDistanceKm)}</strong>
              <small>KM</small>
            </div>
            <div className="trip-metric">
              <span>DURATION</span>
              <strong>{formatDuration(currentDurationSeconds)}</strong>
              <small>ELAPSED</small>
            </div>
            <div className="trip-metric">
              <span>AVG SPEED</span>
              <strong>{formatSpeed(currentAvgSpeed)}</strong>
              <small>KM/H</small>
            </div>
          </div>

          <div className="trip-current-details">
            <div>
              <span>FROM</span>
              <b>{tripStartLocation || (tripPoints.length > 0 ? formatCoords(tripPoints[0].latitude, tripPoints[0].longitude) : 'Locating…')}</b>
            </div>
            <div>
              <span>TO</span>
              <b>{tripDestination || (tripPoints.length > 0 ? `Free destination (${formatCoords(tripPoints[tripPoints.length - 1].latitude, tripPoints[tripPoints.length - 1].longitude)})` : 'Free destination')}</b>
            </div>
          </div>

          <div className="trip-current-inputs">
            <label>
              Start location
              <LocationSearchInput
                name="trip_start_location"
                value={tripStartLocation}
                onChange={(e) => setTripStartLocation(e.target.value)}
                placeholder="Auto-filled from GPS — type to search instead"
              />
            </label>
            <label>
              Destination (set or free)
              <LocationSearchInput
                name="trip_destination"
                value={tripDestination}
                onChange={(e) => setTripDestination(e.target.value)}
                placeholder="Type to search — or leave blank for free"
              />
            </label>
          </div>

          <button
            className="trip-toggle-button end"
            type="button"
            onClick={stopTrip}
            disabled={saving}
          >
            {saving ? 'SAVING…' : 'END TRIP'}
          </button>
        </section>
      )}

      {!isRecording && canAddTrips && (
        <section className="trips-panel current-trip-panel" aria-label="Start GPS trip">
          <div className="trips-section-heading">
            <div>
              <p className="trips-eyebrow">START TRIP</p>
              <h3>Record a live journey</h3>
            </div>
          </div>
          {tripRecordingError && (
            <p className="trip-notice" role="alert">{tripRecordingError}</p>
          )}
          {!tripRecordingError && (gpsStatus.state === 'denied' || gpsStatus.state === 'error') && (
            <p className="trip-notice" role="alert">{gpsStatus.message}</p>
          )}
          <p className="trip-idle-copy">
            Tap <strong>START TRIP</strong> to begin recording your journey in real time using GPS.
            Your route, distance, duration and average speed will be tracked live on the map below.
            You can set a destination or leave it as a free destination.
          </p>
          <button
            className="trip-toggle-button start"
            type="button"
            onClick={startTrip}
            disabled={saving || !navigator.geolocation}
          >
            {saving ? 'STARTING…' : '▶ START TRIP'}
          </button>
          {!navigator.geolocation && (
            <p className="trip-notice" role="alert">
              Geolocation is not available in this browser.
            </p>
          )}
        </section>
      )}

      {(canAddTrips || activeTrip) && (
        <section className="trips-panel current-trip-panel" aria-labelledby="odometer-trip-title">
          <div className="trips-section-heading">
            <div>
              <p className="trips-eyebrow">ODOMETER WORKFLOW</p>
              <h3 id="odometer-trip-title">{activeTrip ? 'Trip in progress' : 'Start a trip without GPS'}</h3>
            </div>
            <span className={`trip-state ${activeTrip ? 'active' : 'stopped'}`}>
              <i /> {activeTrip ? 'ACTIVE' : 'READY'}
            </span>
          </div>
          {activeTrip ? (
            <>
              <div className="current-trip-metrics">
                <div className="trip-metric"><span>ROUTE</span><strong>{activeTrip.start_location} → {activeTrip.destination || '—'}</strong></div>
                <div className="trip-metric"><span>START ODOMETER</span><strong>{fmtDistance(activeTrip.start_odometer_km ?? 0)}</strong></div>
              </div>
              {tripFuel?.estimate && (
                <div className="current-trip-metrics" data-testid="trip-fuel-estimate">
                  <div className="trip-metric"><span>FUEL USED</span><strong>{fmtVolume(Number(tripFuel.estimate.fuel_used_liters ?? 0))}</strong></div>
                  <div className="trip-metric"><span>TRIP COST</span><strong>{formatUgx(tripFuel.estimate.fuel_cost)}</strong></div>
                  {tripFuel.estimate.tank_now_liters != null && <div className="trip-metric"><span>TANK NOW</span><strong>{fmtVolume(Number(tripFuel.estimate.tank_now_liters))}</strong></div>}
                </div>
              )}
              {canLogFuel && (
                <button type="button" className="trip-toggle-button start" onClick={() => logTripFuel(activeTrip.id)}>LOG FUEL</button>
              )}
              {canAddTrips && (
                <form className="trip-action-form" onSubmit={handleCompleteOdometerTrip}>
                  <label>Ending odometer ({distanceUnit()})
                    <input
                      type="number"
                      min={Math.ceil(distanceValue(Math.max(currentOdometer, Number(activeTrip.start_odometer_km ?? 0) + 1)))}
                      step="1"
                      required
                      value={endOdometer}
                      onChange={(event) => setEndOdometer(event.target.value)}
                    />
                  </label>
                  <button className="trip-toggle-button end" type="submit" disabled={saving || !vehicle}>
                    {saving ? 'SAVING…' : 'END ODOMETER TRIP'}
                  </button>
                </form>
              )}
              <p className="trip-idle-copy">Distance is calculated from the ending and starting odometer readings; GPS remains optional.</p>
            </>
          ) : (
            <form className="trip-action-form" onSubmit={handleStartOdometerTrip}>
              <label>Starting point
                <input required maxLength="200" value={startLocation} onChange={(event) => setStartLocation(event.target.value)} placeholder="e.g. Kampala" />
              </label>
              <label>Destination (optional)
                <input maxLength="200" value={destination} onChange={(event) => setDestination(event.target.value)} placeholder="e.g. Entebbe" />
              </label>
              <button className="trip-toggle-button start" type="submit" disabled={saving || !vehicle}>
                {saving ? 'SAVING…' : 'START ODOMETER TRIP'}
              </button>
              <p className="trip-idle-copy">Current odometer: {fmtDistance(currentOdometer)}.</p>
            </form>
          )}
        </section>
      )}

      {error && (
        <p className="trip-notice" role="alert">
          {error} <button type="button" onClick={() => setReloadKey((key) => key + 1)}>Retry</button>
        </p>
      )}
      {savedMessage && <p className="trip-notice success" role="status">{savedMessage}</p>}
      {tripComparison && (
        <section className="trips-panel trip-comparison-panel" aria-labelledby="trip-comparison-title">
          <div className="trips-section-heading">
            <div>
              <p className="trips-eyebrow">ESTIMATE vs ACTUAL</p>
              <h3 id="trip-comparison-title">Trip comparison</h3>
            </div>
            <button type="button" className="trip-toggle-button" onClick={() => setTripComparison(null)}>Dismiss</button>
          </div>
          <div className="trip-comparison-grid">
            <div className="trip-comparison-header">
              <span></span>
              <span>PLANNED</span>
              <span>ACTUAL</span>
              <span>DIFF</span>
            </div>
            <div className="trip-comparison-row">
              <span>Distance ({distanceUnit()})</span>
              <span>{formatKm(tripComparison.planned.estimatedDistanceKm)}</span>
              <span>{formatKm(tripComparison.actual.distanceKm)}</span>
              <span>{formatDiff(distanceValue(tripComparison.actual.distanceKm - tripComparison.planned.estimatedDistanceKm), distanceUnit())}</span>
            </div>
            <div className="trip-comparison-row">
              <span>Duration</span>
              <span>{formatMin(tripComparison.planned.estimatedDurationSec)}</span>
              <span>{formatDuration(tripComparison.actual.durationSec)}</span>
              <span>{formatDiffMin(tripComparison.actual.durationSec - tripComparison.planned.estimatedDurationSec)}</span>
            </div>
            {tripComparison.planned.estimatedFuelLiters !== null && (
              <div className="trip-comparison-row">
                <span>Fuel (L)</span>
                <span>{tripComparison.planned.estimatedFuelLiters.toFixed(1)}</span>
                <span>{tripComparison.actual.fuelLiters !== null ? tripComparison.actual.fuelLiters.toFixed(1) : '—'}</span>
                <span>{tripComparison.actual.fuelLiters !== null ? formatDiff(tripComparison.actual.fuelLiters - tripComparison.planned.estimatedFuelLiters, 'L') : '—'}</span>
              </div>
            )}
            {tripComparison.planned.estimatedCost !== null && (
              <div className="trip-comparison-row">
                <span>Cost (UGX)</span>
                <span>{formatUgx(tripComparison.planned.estimatedCost)}</span>
                <span>{tripComparison.actual.cost !== null ? formatUgx(tripComparison.actual.cost) : '—'}</span>
                <span>{tripComparison.actual.cost !== null ? formatDiff(tripComparison.actual.cost - tripComparison.planned.estimatedCost, 'UGX') : '—'}</span>
              </div>
            )}
            {reminders.length > 0 && (
              <div className="trip-comparison-row">
                <span>Service</span>
                <span>{'—'}</span>
                <span>{reminders[0]?.km_remaining !== null && reminders[0]?.km_remaining !== undefined ? fmtDistance(reminders[0].km_remaining) + ' remaining' : '—'}</span>
                <span>{'—'}</span>
              </div>
          )}
          </div>
        </section>
      )}
      {formError && <p className="trip-notice" role="alert">{formError}</p>}

      {isPlannerOpen && <TripPlanner vehicle={vehicle} onStartTrip={startTripFromPlan} />}

      {isFormOpen && (
        <section className="trips-panel trip-add-panel" aria-labelledby="trip-add-title">
          <div className="trips-section-heading">
            <div>
              <p className="trips-eyebrow">NEW RECORD</p>
              <h3 id="trip-add-title">Log a trip</h3>
            </div>
          </div>
          <form className="trip-add-form" onSubmit={saveTrip}>
            <label>From
              <LocationSearchInput
                name="start_location"
                value={form.start_location}
                onChange={updateForm}
                onSelect={handleStartSearchSelect}
                placeholder="e.g. Kampala — type to search"
                required
              />
            </label>
            <label>To
              <LocationSearchInput
                name="destination"
                value={form.destination}
                onChange={updateForm}
                onSelect={handleDestSearchSelect}
                placeholder="e.g. Entebbe — type to search"
                required
              />
            </label>
            <label>Start
              <input name="started_at" type="datetime-local" value={form.started_at} onChange={updateForm} required />
            </label>
            <label>End
              <input name="ended_at" type="datetime-local" value={form.ended_at} onChange={updateForm} required />
            </label>
            <label>Distance ({distanceUnit()})
              <input name="distance_km" type="number" min="0.01" step="0.1" inputMode="decimal" value={form.distance_km} onChange={updateForm} required />
            </label>
            <label>Fuel used ({volumeUnit()})
              <input name="fuel_consumed_liters" type="number" min="0" step="0.01" inputMode="decimal" value={form.fuel_consumed_liters} onChange={updateForm} />
            </label>
            <label>Fuel price (UGX {priceUnit()})
              <input name="fuel_price_per_liter" type="number" min="0" step="1" inputMode="numeric" value={form.fuel_price_per_liter} onChange={updateForm} />
            </label>
            <label className="trip-form-wide">Notes
              <textarea name="notes" rows="2" placeholder="Optional notes" value={form.notes} onChange={updateForm} />
            </label>

            {/* Map pickers for start / destination */}
            <div className="trip-form-wide trip-map-picker-section">
              <h4 className="trip-map-picker-title">Pick locations on map</h4>
              <div className="trip-map-picker-grid">
                <div className="trip-map-picker-panel">
                  <span className="trip-map-picker-label">Start</span>
                  <MapView
                    center={startMapCoords ? [startMapCoords.lat, startMapCoords.lng] : [0, 0]}
                    zoom={startMapCoords ? 16 : 2}
                    markers={startMapCoords ? [{ lat: startMapCoords.lat, lng: startMapCoords.lng, type: 'start', popup: 'Start point' }] : []}
                    height="120px"
                    onMapClick={handleStartMapSelect}
                    showMarker={false}
                  />
                  {startMapCoords && (
                    <span className="trip-map-coords">
                      {startMapCoords.lat.toFixed(4)}, {startMapCoords.lng.toFixed(4)}
                    </span>
                  )}
                </div>
                <div className="trip-map-picker-panel">
                  <span className="trip-map-picker-label">Destination</span>
                  <MapView
                    center={destMapCoords ? [destMapCoords.lat, destMapCoords.lng] : [0, 0]}
                    zoom={destMapCoords ? 16 : 2}
                    markers={destMapCoords ? [{ lat: destMapCoords.lat, lng: destMapCoords.lng, type: 'end', popup: 'Destination' }] : []}
                    height="120px"
                    onMapClick={handleDestMapSelect}
                    showMarker={false}
                  />
                  {destMapCoords && (
                    <span className="trip-map-coords">
                      {destMapCoords.lat.toFixed(4)}, {destMapCoords.lng.toFixed(4)}
                    </span>
                  )}
                </div>
              </div>
            </div>

            <button className="trip-save-button" type="submit" disabled={saving}>{saving ? 'SAVING…' : 'SAVE TRIP'}</button>
          </form>
        </section>
      )}

      <section className="trip-statistics" aria-label="Trip statistics">
        <div>
          <p className="trips-eyebrow">TODAY</p>
          <strong>{summary ? summary.today.trip_count : '—'}</strong>
          <span>{summary ? `${fmtDistance(summary.today.distance_km)} · ${formatDuration(summary.today.duration_seconds)}` : 'Loading…'}</span>
          <small>{summary ? `${fmtVolume(summary.today.fuel_used_liters)} fuel` : ''}</small>
        </div>
        <div>
          <p className="trips-eyebrow">THIS MONTH</p>
          <strong>{summary ? summary.this_month.trip_count : '—'}</strong>
          <span>{summary ? `${fmtDistance(summary.this_month.distance_km)} · ${formatDuration(summary.this_month.duration_seconds)}` : 'Loading…'}</span>
          <small>{summary ? `${fmtVolume(summary.this_month.fuel_used_liters)} fuel` : ''}</small>
        </div>
      </section>

      {comparisonReady && (
        <section className="trips-panel" aria-labelledby="trip-comparison-title">
          <div className="trips-section-heading">
            <div>
              <p className="trips-eyebrow">COMPARE JOURNEYS</p>
              <h3 id="trip-comparison-title">Today vs yesterday</h3>
            </div>
            {efficiencyGain !== null && (
              <span className={`comparison-tag ${efficiencyGain < 0 ? 'worse' : ''}`}>
                {efficiencyGain >= 0 ? '−' : '+'}{Math.abs(efficiencyGain)}% FUEL
              </span>
            )}
          </div>
          <div className="trip-comparison-table" role="table" aria-label="Trip comparison">
            <div className="comparison-row comparison-header" role="row"><span role="columnheader">METRIC</span><span role="columnheader">TODAY</span><span role="columnheader">YESTERDAY</span></div>
            <div className="comparison-row" role="row"><span role="cell">Trips</span><span role="cell">{todayStats.count}</span><span role="cell">{yesterdayStats.count}</span></div>
            <div className="comparison-row" role="row"><span role="cell">Distance</span><span role="cell">{todayStats.distance !== null ? fmtDistance(todayStats.distance, 1) : '—'}</span><span role="cell">{yesterdayStats.distance !== null ? fmtDistance(yesterdayStats.distance, 1) : '—'}</span></div>
            <div className="comparison-row" role="row"><span role="cell">Duration</span><span role="cell">{formatDuration(todayStats.duration)}</span><span role="cell">{formatDuration(yesterdayStats.duration)}</span></div>
            <div className="comparison-row" role="row"><span role="cell">Fuel</span><span role="cell">{todayStats.fuel !== null ? fmtVolume(todayStats.fuel) : '—'}</span><span role="cell">{yesterdayStats.fuel !== null ? fmtVolume(yesterdayStats.fuel) : '—'}</span></div>
            <div className="comparison-row" role="row"><span role="cell">Consumption</span><span role="cell">{todayStats.consumption !== null ? fmtConsumption(todayStats.consumption) : '—'}</span><span role="cell">{yesterdayStats.consumption !== null ? fmtConsumption(yesterdayStats.consumption) : '—'}</span></div>
          </div>
          {efficiencyGain !== null && (
            <p className="comparison-insight">
              Today {efficiencyGain >= 0
                ? <>was <strong>{efficiencyGain}% more fuel efficient</strong> than yesterday.</>
                : <>is <strong>{Math.abs(efficiencyGain)}% less fuel efficient</strong> than yesterday.</>}
            </p>
          )}
        </section>
      )}

      <section className="trips-panel" aria-labelledby="trip-history-title">
        <div className="trips-section-heading">
          <div>
            <p className="trips-eyebrow">JOURNEY LOG</p>
            <h3 id="trip-history-title">Trip history</h3>
          </div>
          <span className="trip-history-count">{orderedTrips.length} TRIP{orderedTrips.length === 1 ? '' : 'S'}</span>
        </div>
        {loading ? (
          <p className="trips-empty">Loading trips…</p>
        ) : orderedTrips.length ? (
          <div className="trip-history-list">
            {orderedTrips.slice(0, 12).map((trip) => {
              const expanded = expandedTrip === trip.id
              const consumption = tripConsumption(trip)
              const distance = Number(trip.distance_km)
              const liters = Number(trip.fuel_consumed_liters)
              return (
                <article className={`trip-history-item ${expanded ? 'expanded' : ''}`} key={trip.id}>
                  <button className="trip-history-row" type="button" aria-expanded={expanded} onClick={() => setExpandedTrip(expanded ? null : trip.id)}>
                    <span className="trip-history-date">{formatDateTime(trip.started_at)}</span>
                    <span className="trip-history-route">
                      <strong>{trip.start_location} → {trip.destination}</strong>
                      <small>{[
                        Number.isFinite(distance) ? fmtDistance(distance, 1) : null,
                        formatDuration(trip.duration_seconds),
                        Number.isFinite(liters) ? fmtVolume(liters) : null,
                      ].filter(Boolean).join(' · ')}</small>
                    </span>
                    <span className="trip-history-arrow" aria-hidden="true">{expanded ? '−' : '+'}</span>
                  </button>
                  {expanded && (
                    <div className="trip-expanded-details">
                      <span>AVG SPEED <b>{trip.average_speed_kmh !== null && trip.average_speed_kmh !== undefined ? fmtSpeed(trip.average_speed_kmh) : '—'}</b></span>
                      <span>CONSUMPTION <b>{consumption !== null ? fmtConsumption(consumption) : '—'}</b></span>
                      <span>FUEL COST <b>{trip.fuel_cost !== null && trip.fuel_cost !== undefined ? formatUgx(trip.fuel_cost) : '—'}</b></span>
                      <span>START ODO <b>{trip.start_odometer_km !== null && trip.start_odometer_km !== undefined ? fmtDistance(trip.start_odometer_km) : '—'}</b></span>
                      <span>END ODO <b>{trip.end_odometer_km !== null && trip.end_odometer_km !== undefined ? fmtDistance(trip.end_odometer_km) : '—'}</b></span>
                      {trip.est_fuel_used_liters != null && (
                        <>
                          <span>EST. FUEL USED <b>{fmtVolume(Number(trip.est_fuel_used_liters), 2)}</b></span>
                          <span>EST. FUEL COST <b>{trip.est_fuel_cost != null ? formatUgx(trip.est_fuel_cost) : '—'}</b></span>
                          <span>TANK START → END <b>{trip.est_tank_start_liters != null ? fmtVolume(Number(trip.est_tank_start_liters)) : '—'} → {trip.est_tank_end_liters != null ? fmtVolume(Number(trip.est_tank_end_liters)) : '—'}</b></span>
                          <span>ESTIMATE BASIS <b>{trip.est_basis || '—'}</b></span>
                        </>
                      )}
                      {trip.refuelled?.count > 0 && <span>REFILLS <b>{trip.refuelled.count} · {fmtVolume(Number(trip.refuelled.liters))}</b></span>}
                      {trip.notes && <span>NOTES <b>{trip.notes}</b></span>}
                      <button className="trips-add-toggle" type="button" onClick={() => setReplayTrip(replayTrip === trip.id ? null : trip.id)}>
                        {replayTrip === trip.id ? 'HIDE TRAIL' : 'VIEW TRAIL'}
                      </button>
                      {access?.can('trips.edit') && (
                        <button className="trips-add-toggle" type="button" onClick={() => setShareTrip(shareTrip === trip.id ? null : trip.id)}>
                          {shareTrip === trip.id ? 'HIDE SHARING' : 'SHARE'}
                        </button>
                      )}
                    </div>
                  )}
                  {expanded && shareTrip === trip.id && (access?.can('trips.share')
                    ? <ShareTripPanel trip={trip} onClose={() => setShareTrip(null)} />
                    : <UpgradeNotice title="Trip sharing links are part of a paid package">Share a live, read-only link to a trip with anyone.</UpgradeNotice>)}
                  {expanded && replayTrip === trip.id && <TripReplay trip={trip} onClose={() => setReplayTrip(null)} />}
                </article>
              )
            })}
          </div>
        ) : (
          <p className="trips-empty">No trips recorded yet. Use “Log trip” to add your first journey.</p>
        )}
      </section>
    </section>
  )
}
