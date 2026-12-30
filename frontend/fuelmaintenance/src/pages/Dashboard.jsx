import { consumptionUnit, distanceUnit, distanceValue, fmtConsumption, fmtDistance, setUnits, useUnits } from '../utils/units'
import { useCallback, useEffect, useState } from 'react';
import Sidebar from '../components/Sidebar';
import { PLATFORM_ROLE_LABEL, platformNavItems, platformRoute } from '../components/platformNav'
import DashboardHeader from '../components/DashboardHeader'
import { useNavigate } from 'react-router-dom'
import * as auth from '../api/auth'
import {
  fetchSuperadminOverview,
  forgetAccessCache,
  listVehiclePresets,
} from '../api/access'
import {
  createVehicle,
  activateVehicle,
  fetchDashboardSummary,
  fetchPreferences,
  listMaintenanceReminders,
  listTrips,
  listVehicles,
} from '../api/resources'
import { useAccess } from '../hooks/useAccess'
import { TAB_PERMISSIONS } from '../utils/permissions'
import { useSyncStatus } from '../hooks/useSyncStatus'
import Tracking from './Tracking'
import Analytics from './Analytics'
import CommunityMap from './CommunityMap'
import Fuel from './Fuel'
import MapModeration from './MapModeration'
import Contributions from './Contributions'
import Inbox from './Inbox'
import Billing from './Billing'
import Incidents from './Incidents'
import Payments from './Payments'
import UpgradeDialog, { UpgradeNotice } from '../components/ui/UpgradePrompt'
import Services from './Services'
import System from './System'
import Telemetry from './Telemetry'
import Trips from './Trips'
import './Dashboard.css'

function Icon({ children, size = 20 }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {children}
    </svg>
  )
}

function Metric({ icon, label, value, detail, accent = '' }) {
  return (
    <article className="metric-card">
      <div className="metric-heading"><span>{icon}</span><small>{label}</small></div>
      <strong className={accent}>{value}</strong>
      <p>{detail}</p>
    </article>
  )
}

function formatNumber(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  return number.toLocaleString('en-UG', { maximumFractionDigits: 1 })
}

function formatUgxShort(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  if (Math.abs(number) >= 1000000) return `${(number / 1000000).toFixed(1)}M`
  if (Math.abs(number) >= 1000) return `${Math.round(number / 1000)}K`
  return String(Math.round(number))
}

function tripConsumption(trip) {
  const liters = Number(trip.fuel_consumed_liters)
  const km = Number(trip.distance_km)
  if (Number.isFinite(liters) && Number.isFinite(km) && km > 0) return (liters / km) * 100
  return null
}

/** Build an SVG path from trip consumption points (oldest → newest). */
function consumptionChart(trips) {
  const points = trips
    .map((trip) => ({ at: trip.started_at || trip.created_at, value: tripConsumption(trip) }))
    .filter((point) => Number.isFinite(point.value))
    .sort((a, b) => String(a.at).localeCompare(String(b.at)))
    .slice(-8)
  if (points.length < 2) return null
  const values = points.map((point) => point.value)
  const min = Math.min(...values)
  const max = Math.max(...values)
  const span = max - min || 1
  const width = 600
  const height = 230
  const path = values.map((value, index) => {
    const x = values.length === 1 ? 0 : (index * width) / (values.length - 1)
    const y = 20 + (1 - (value - min) / span) * (height - 60)
    return `${index === 0 ? 'M' : 'L'}${x.toFixed(1)} ${y.toFixed(1)}`
  }).join(' ')
  const last = values.length - 1
  const lastX = values.length === 1 ? 0 : (last * width) / (values.length - 1)
  const lastY = 20 + (1 - (values[last] - min) / span) * (height - 60)
  return { d: path, min, max, lastX, lastY, count: values.length }
}

export default function Dashboard() {
  useUnits()
  // Apply the saved Units setting everywhere as soon as the dashboard opens.
  useEffect(() => {
    fetchPreferences().then((prefs) => { if (prefs?.units) setUnits(prefs.units) }).catch(() => {})
  }, [])
  const navigate = useNavigate()
  const hasSession = auth.hasSession()

  useEffect(() => {
    if (!hasSession) navigate('/login', { replace: true })
  }, [hasSession, navigate])

  if (!hasSession) return null
  return <DashboardContent />
}

function DashboardContent() {
  const navigate = useNavigate()
  const { state: accessState, error: accessError, refresh, workspaces: workspaceOptions, active, access, switchWorkspace, roleLabel, isModerator } = useAccess()
  
  // Fetch and manage vehicles for this workspace
  const [vehicles, setVehicles] = useState([])
  const [vehicleLoading, setVehicleLoading] = useState(false)
  const [vehicleError, setVehicleError] = useState(null)
  
  useEffect(() => {
    async function loadVehicles() {
      setVehicleLoading(true)
      try {
        const result = await listVehicles()
        setVehicles(result)
        setVehicleError(null)
      } catch (err) {
        setVehicleError(err.message)
      } finally {
        setVehicleLoading(false)
      }
    }
    loadVehicles()
  }, [access, listVehicles])

  const [activeTab, setActiveTab] = useState(() => {
    try {
      return localStorage.getItem('fuelmaintenance.activeTab') || 'overview'
    } catch {
      return 'overview'
    }
  })
  useEffect(() => {
    try {
      localStorage.setItem('fuelmaintenance.activeTab', activeTab)
    } catch {
      /* storage unavailable — ignore */
    }
  }, [activeTab])

  // Any "See packages" button in the app asks the shell to open Billing.
  useEffect(() => {
    const open = () => setActiveTab('billing')
    const openSystem = () => setActiveTab('system')
    window.addEventListener('fm:goto-billing', open)
    window.addEventListener('fm:goto-system', openSystem)
    const openTab = (e) => { if (typeof e.detail === 'string') setActiveTab(e.detail) }
    window.addEventListener('fm:goto-tab', openTab)
    return () => {
      window.removeEventListener('fm:goto-tab', openTab)
      window.removeEventListener('fm:goto-billing', open)
      window.removeEventListener('fm:goto-system', openSystem)
    }
  }, [])

  const organization = active ? { name: active.workspace?.name, role: active.role?.key } : null
  const [vehiclesLoading, setVehiclesLoading] = useState(true)
  const [vehiclesError, setVehiclesError] = useState(null)
  const [vehicleSelectionError, setVehicleSelectionError] = useState(null)
  const [selectedVehicleId, setSelectedVehicleId] = useState(() => {
    try { return localStorage.getItem('fuelmaintenance.selectedVehicleId') } catch { return null }
  })
  const [isVehiclePickerOpen, setIsVehiclePickerOpen] = useState(false)
  const [presetVehicles, setPresetVehicles] = useState([])
  const [summary, setSummary] = useState(null)
  const [summaryLoading, setSummaryLoading] = useState(false)
  const [summaryError, setSummaryError] = useState(null)
  const [monthTrips, setMonthTrips] = useState([])
  const [reminders, setReminders] = useState([])
  const [showAddVehicle, setShowAddVehicle] = useState(false)
  const [vehicleForm, setVehicleForm] = useState({ name: '', make: '', model: '', year: '', license_plate: '', fuel_type: 'petrol', odometer_km: '', transmission: '', drive_type: '', body_type: '', color: '', doors: '', seats: '', engine: '', engine_capacity_cc: '', cylinders: '', power_hp: '', power_kw: '', torque_nm: '', top_speed_kmh: '', curb_weight_kg: '', tank_capacity_liters: '', combined_fuel_consumption_l_100km: '', city_fuel_consumption_l_100km: '', highway_fuel_consumption_l_100km: '', battery_capacity_kwh: '', electric_range_km: '' })
  const [vehicleFormError, setVehicleFormError] = useState(null)
  const [vehicleSaving, setVehicleSaving] = useState(false)
  const [sidebarCollapsed, setSidebarCollapsed] = useState(() => {
    try {
      return window.localStorage.getItem('fm.sidebar.collapsed') === '1'
    } catch {
      return false
    }
  })

  useEffect(() => {
    try {
      if (selectedVehicleId === null) localStorage.removeItem('fuelmaintenance.selectedVehicleId')
      else localStorage.setItem('fuelmaintenance.selectedVehicleId', String(selectedVehicleId))
    } catch { /* ignore */ }
  }, [selectedVehicleId])

  useEffect(() => {
    try {
      window.localStorage.setItem('fm.sidebar.collapsed', sidebarCollapsed ? '1' : '0')
    } catch {
      /* storage unavailable; collapse state just won't persist */
    }
  }, [sidebarCollapsed])
  // `vehicles` is the state above (real API rows); presets stay in presetVehicles.
  const ownedVehicles = vehicles.filter((vehicle) => !vehicle.isPreset && vehicle.is_active !== false)
  const selectedVehicle = ownedVehicles.find((vehicle) => String(vehicle.id) === String(selectedVehicleId)) ?? null
  const consumption = consumptionChart(monthTrips)
  const consumptionAvg = (() => {
    const values = monthTrips.map(tripConsumption).filter(Number.isFinite)
    if (!values.length) return null
    return values.reduce((total, value) => total + value, 0) / values.length
  })()
  const monthlyDistance = Number(summary?.trips?.month_distance_km ?? 0)
  const monthlyFuel = Number(summary?.trips?.month_fuel_liters ?? 0)
  const efficiency = monthlyDistance > 0 && monthlyFuel > 0
    ? fmtConsumption(monthlyFuel / monthlyDistance * 100).replace(` ${consumptionUnit()}`, '')
    : '—'
  const nextReminder = reminders[0] ?? null
  const reminderDueLabel = nextReminder
    ? (nextReminder.km_remaining !== null && nextReminder.km_remaining !== undefined
        ? `${formatNumber(distanceValue(nextReminder.km_remaining))} ${distanceUnit().toUpperCase()}`
        : nextReminder.days_remaining !== null && nextReminder.days_remaining !== undefined
          ? `${nextReminder.days_remaining} DAYS`
          : nextReminder.due_date ? String(nextReminder.due_date) : 'DUE')
    : 'NONE'
  // Most-repeated route this month, used by the prediction panel.
  const frequentTrip = (() => {
    if (!monthTrips.length) return null
    const counts = {}
    for (const trip of monthTrips) {
      const key = `${trip.start_location || '?'} \u2192 ${trip.destination || '?'}`
      counts[key] = (counts[key] || 0) + 1
    }
    const [key, count] = Object.entries(counts).sort((a, b) => b[1] - a[1])[0]
    if (count < 2) return null
    const legs = monthTrips.filter((trip) => `${trip.start_location || '?'} \u2192 ${trip.destination || '?'}` === key)
    const average = (field) => {
      const values = legs.map((trip) => Number(trip[field])).filter(Number.isFinite)
      return values.length ? values.reduce((total, value) => total + value, 0) / values.length : null
    }
    const [start, destination] = key.split(' \u2192 ')
    return {
      start,
      destination,
      count,
      avgKm: average('distance_km'),
      avgLiters: average('fuel_consumed_liters'),
      avgCost: average('fuel_cost'),
    }
  })()

  // Vehicle presets are platform-managed definitions people pick from when adding a vehicle.
  useEffect(() => {
    if (!isVehiclePickerOpen || presetVehicles.length) return undefined
    let mounted = true
    listVehiclePresets()
      .then((presets) => {
        if (!mounted) return
        setPresetVehicles(presets.map((preset) => ({
          id: `preset-${preset.id}`,
          isPreset: true,
          make: preset.make,
          model: preset.model,
          year: preset.year ?? '—',
          registration: preset.name,
          engine: preset.engine || preset.engine_type || '—',
          transmission: preset.transmission || '—',
          odometer: '0',
          tankReserve: 0,
          obdHealth: 100,
          efficiency: '—',
          fuelCost: '0',
          distance: '0',
          fuel_type: preset.fuel_type,
          category: preset.category,
          body_type: preset.body_type,
          doors: preset.doors,
          seats: preset.seats,
          color: preset.color,
          engine_capacity_cc: preset.engine_capacity_cc,
          displacement_cc: preset.displacement_cc,
          cylinders: preset.cylinders,
          stroke: preset.stroke,
          cooling_system: preset.cooling_system,
          drive_type: preset.drive_type,
          drive_system: preset.drive_system,
          power_hp: preset.power_hp,
          power_kw: preset.power_kw,
          power_rpm: preset.power_rpm,
          torque_nm: preset.torque_nm,
          torque_rpm: preset.torque_rpm,
          top_speed_kmh: preset.top_speed_kmh,
          wheelbase_mm: preset.wheelbase_mm,
          seat_height_mm: preset.seat_height_mm,
          ground_clearance_mm: preset.ground_clearance_mm,
          curb_weight_kg: preset.curb_weight_kg,
          dry_weight_kg: preset.dry_weight_kg,
          wet_weight_kg: preset.wet_weight_kg,
          gross_weight_kg: preset.gross_weight_kg,
          tank_capacity_l: preset.tank_capacity_l,
          tank_capacity_liters: preset.tank_capacity_liters,
          fuel_capacity_liters: preset.fuel_capacity_liters,
          combined_fuel_consumption_l_100km: preset.combined_fuel_consumption_l_100km,
          city_fuel_consumption_l_100km: preset.city_fuel_consumption_l_100km,
          highway_fuel_consumption_l_100km: preset.highway_fuel_consumption_l_100km,
          battery_capacity_kwh: preset.battery_capacity_kwh,
          electric_range_km: preset.electric_range_km,
        })))
      })
      .catch(() => { /* presets are optional; the picker still works with owned vehicles */ })
    return () => { mounted = false }
  }, [isVehiclePickerOpen, presetVehicles.length])

  /* Real vehicles for the active workspace. Reselect when the list or the
     workspace changes so the picker never points at a vanished vehicle. */
  const loadVehicles = useCallback(async () => {
    if (!access?.can('vehicles.view')) {
      setVehicles([])
      setVehiclesError('Your role cannot view vehicles in this workspace.')
      setVehiclesLoading(false)
      return []
    }
    setVehiclesLoading(true)
    setVehiclesError(null)
    try {
      const canManageVehicleLifecycle = access?.can('vehicles.delete')
        || access?.can('vehicles.edit')
      const rows = await listVehicles({}, { includeInactive: canManageVehicleLifecycle })
      const owned = rows.map((row) => ({
        ...row,
        id: String(row.id),
        rawId: row.id,
        name: row.name,
        make: row.make,
        model: row.model,
        year: row.year ?? '—',
        registration: row.license_plate || '—',
        engine: row.fuel_type || '—',
        transmission: '—',
        odometer: row.odometer_km ?? '—',
        is_selected: Boolean(row.is_selected),
      }))
      let currentId = null
      try {
        currentId = localStorage.getItem('fuelmaintenance.selectedVehicleId')
      } catch {
        // Vehicle selection still falls back to the server preference.
      }
      const activeVehicles = owned.filter((row) => row.is_active !== false)
      const initialSelection = activeVehicles.find((row) => row.is_selected)
        ?? activeVehicles.find((row) => String(row.id) === String(currentId))
        ?? activeVehicles[0]
        ?? null
      if (initialSelection && !initialSelection.is_selected) {
        try {
          await activateVehicle(initialSelection.rawId)
          initialSelection.is_selected = true
          for (const row of owned) {
            if (row.id !== initialSelection.id) row.is_selected = false
          }
          setVehicleSelectionError(null)
        } catch (err) {
          setVehicleSelectionError(err.message)
        }
      }
      setVehicles(owned)
      setSelectedVehicleId(initialSelection?.id ?? null)
      setVehiclesLoading(false)
      return owned
    } catch (err) {
      setVehiclesError(err.message)
      setVehiclesLoading(false)
      return []
    }
  }, [access])

  useEffect(() => {
    if (accessState !== 'ready') return undefined
    loadVehicles()
  }, [accessState, loadVehicles, active?.workspace?.id])

  /* Live per-vehicle aggregates for the overview cards. */
  useEffect(() => {
    let cancelled = false
    async function loadOverview() {
      if (!selectedVehicleId || !access?.can('analytics.view')) {
        setSummary(null)
        setSummaryError(selectedVehicleId && access && !access.can('analytics.view') ? 'Your role cannot view analytics in this workspace.' : null)
        setMonthTrips([])
        setReminders([])
        return
      }
      setSummaryLoading(true)
      setSummaryError(null)
      try {
        const data = await fetchDashboardSummary(selectedVehicleId)
        if (!cancelled) {
          setSummary(data?.vehicle ? data : null)
          setSummaryLoading(false)
        }
      } catch (err) {
        if (cancelled) return
        setSummary(null)
        setSummaryError(err.message)
        setSummaryLoading(false)
      }
      if (access?.can('trips.view')) {
        listTrips({ vehicle: selectedVehicleId }).then((rows) => {
          if (!cancelled) setMonthTrips(rows.slice(0, 8))
        }).catch(() => { if (!cancelled) setMonthTrips([]) })
      } else {
        setMonthTrips([])
      }
      if (access?.can('maintenance.view')) {
        listMaintenanceReminders({ vehicle: selectedVehicleId }).then((rows) => {
          if (!cancelled) setReminders(rows.filter((row) => (row.computed_status || row.status) !== 'done').slice(0, 4))
        }).catch(() => { if (!cancelled) setReminders([]) })
      } else {
        setReminders([])
      }
    }
    loadOverview()
    return () => { cancelled = true }
  }, [selectedVehicleId, access, active?.workspace?.id])

  const refreshOverview = useCallback(async () => {
    setSummaryError(null)
    setVehiclesError(null)
    try {
      await loadVehicles()
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err)
      if (message.includes('session expired') || message.includes('401')) {
        const refreshed = await auth.refresh()
        if (refreshed) {
          setSummaryError(null)
          setVehiclesError(null)
          await loadVehicles()
          return
        }
        auth.logout()
        navigate('/login', { replace: true })
        return
      }
      throw err
    }
  }, [loadVehicles, navigate])

  async function submitVehicle(event) {
    event.preventDefault()
    setVehicleFormError(null)
    if (!String(vehicleForm.name ?? '').trim()) {
      setVehicleFormError('Give the vehicle a name.')
      return
    }
    setVehicleSaving(true)
    try {
      const payload = { name: vehicleForm.name.trim() }
      for (const key of ['make', 'model', 'license_plate', 'fuel_type', 'transmission', 'drive_type', 'body_type', 'color', 'engine']) {
        const val = vehicleForm[key]
        if (val === undefined || val === null) continue
        if (typeof val === 'string' && val.trim() === '') continue
        payload[key] = typeof val === 'string' ? val.trim() : val
      }
      for (const key of ['year', 'odometer_km', 'doors', 'seats', 'engine_capacity_cc', 'cylinders', 'power_hp', 'power_kw', 'torque_nm', 'top_speed_kmh', 'curb_weight_kg', 'tank_capacity_liters', 'combined_fuel_consumption_l_100km', 'city_fuel_consumption_l_100km', 'highway_fuel_consumption_l_100km', 'battery_capacity_kwh', 'electric_range_km']) {
        const val = vehicleForm[key]
        if (val === undefined || val === null || val === '') continue
        const num = Number(val)
        if (!Number.isNaN(num)) payload[key] = num
      }
      const created = await createVehicle(payload)
      try {
        await activateVehicle(created.id)
        setVehicleSelectionError(null)
      } catch (err) {
        setVehicleSelectionError(err.message)
      }
      await loadVehicles()
      setSelectedVehicleId(String(created.id))
      setShowAddVehicle(false)
      setVehicleForm({ name: '', make: '', model: '', year: '', license_plate: '', fuel_type: 'petrol', odometer_km: '', transmission: '', drive_type: '', body_type: '', color: '', doors: '', seats: '', engine: '', engine_capacity_cc: '', cylinders: '', power_hp: '', power_kw: '', torque_nm: '', top_speed_kmh: '', curb_weight_kg: '', tank_capacity_liters: '', combined_fuel_consumption_l_100km: '', city_fuel_consumption_l_100km: '', highway_fuel_consumption_l_100km: '', battery_capacity_kwh: '', electric_range_km: '' })
    } catch (err) {
      setVehicleFormError(err.message)
    } finally {
      setVehicleSaving(false)
    }
  }
  const { pending, state: syncState } = useSyncStatus()

  const user = auth.getStoredUser()
  const isPlatformSuperUser = Boolean(user?.is_superuser)
  const [superAdminOverview, setSuperAdminOverview] = useState(null)
  const [superAdminLoading, setSuperAdminLoading] = useState(true)
  const [superAdminError, setSuperAdminError] = useState(null)

  useEffect(() => {
    if (!isPlatformSuperUser) return
    let mounted = true
    fetchSuperadminOverview()
      .then((data) => {
        if (mounted) {
          setSuperAdminOverview(data)
          setSuperAdminError(null)
        }
      })
      .catch((error) => {
        if (mounted) setSuperAdminError(error.message)
      })
      .finally(() => {
        if (mounted) setSuperAdminLoading(false)
      })
    return () => {
      mounted = false
    }
  }, [isPlatformSuperUser])

  const dashboardNavItems = [
    { id: 'overview', label: 'OVERVIEW', allowed: access.tabs.overview, icon: <Icon><rect x="3" y="3" width="7" height="7" /><rect x="14" y="3" width="7" height="7" /><rect x="3" y="14" width="7" height="7" /><rect x="14" y="14" width="7" height="7" /></Icon> },
    { id: 'telemetry', label: 'TELEMETRY', allowed: access.tabs.telemetry, icon: <Icon><path d="M4 16a8 8 0 1 1 8 4" /><path d="m12 12 4-4" /></Icon> },
    { id: 'fuel', label: 'FUEL', allowed: access.tabs.fuel, icon: <Icon><path d="M6 4v16M18 4v16M6 7h8M6 12h12M6 17h8" /><path d="M18 9l2 2v5" /></Icon> },
    { id: 'services', label: 'SERVICE', allowed: access.tabs.services, icon: <Icon><path d="m14 6 4 4M13 7l4-4 4 4-4 4M4 20l6-6" /></Icon> },
    { id: 'trips', label: 'TRIPS', allowed: access.tabs.trips, icon: <Icon><path d="M6 4v16M18 4v16M6 7c5 0 7 3 12 3M6 17c5 0 7-3 12-3" /></Icon> },
    { id: 'tracking', label: 'TRACKING', allowed: access.tabs.tracking, icon: <Icon><circle cx="12" cy="12" r="3" /><path d="M12 2v3M12 19v3M2 12h3M19 12h3" /><circle cx="12" cy="12" r="8" /></Icon> },
    { id: 'analytics', label: 'ANALYTICS', allowed: access.tabs.analytics, icon: <Icon><path d="M4 20V10M10 20V4M16 20v-7M22 20H2" /></Icon> },
    // Community map: open to every signed-in user (global community data, not workspace data).
    { id: 'map', label: 'MAP', allowed: true, icon: <Icon><path d="M12 21s7-6.2 7-12a7 7 0 1 0-14 0c0 5.8 7 12 7 12z" /><circle cx="12" cy="9" r="2.5" /></Icon> },
    // Personal pages: open to every signed-in user.
    { id: 'contributions', label: 'MY CONTRIBUTIONS', allowed: true, icon: <Icon><path d="M4 5h16v14H4z" /><path d="m4 15 4-4 4 4 3-3 5 5" /><circle cx="9" cy="9" r="1.2" /></Icon> },
    { id: 'inbox', label: 'INBOX', allowed: true, icon: <Icon><path d="M4 13V6a1 1 0 0 1 1-1h14a1 1 0 0 1 1 1v7" /><path d="M4 13h4l1 3h6l1-3h4v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1z" /></Icon> },
    // Moderation queue: staff/superuser only. Built conditionally so the item is never even
    // in the list for anyone else (the API still enforces it).
    ...(isModerator
      ? [{ id: 'map-moderation', label: 'MAP REVIEW', allowed: true, icon: <Icon><path d="M12 3l7 4v5c0 4-3 7-7 9-4-2-7-5-7-9V7z" /><path d="m9 12 2 2 4-4" /></Icon> }]
      : []),
    // Payment review: platform staff / superusers only (the API enforces it as well).
    ...(isModerator
      ? [{ id: 'incidents', label: 'INCIDENTS', allowed: true, icon: <Icon><path d="M12 3 2 20h20L12 3z" /><path d="M12 10v4M12 17h.01" /></Icon> }]
      : []),
    ...(isModerator
      ? [{ id: 'payments', label: 'PAYMENTS', allowed: true, icon: <Icon><rect x="2" y="5" width="20" height="14" rx="2" /><path d="M2 10h20M6 15h4" /></Icon> }]
      : []),
    { id: 'billing', label: 'BILLING', allowed: access.tabs.billing, icon: <Icon><path d="M12 3v18M16 7.5c0-1.7-1.8-3-4-3s-4 1.3-4 3 1.8 2.8 4 3 4 1.3 4 3-1.8 3-4 3-4-1.3-4-3" /></Icon> },
    { id: 'system', label: 'SYSTEM', allowed: access.tabs.system, icon: <Icon><path d="M4 6h16M4 12h16M4 18h16M8 4v4M15 10v4M11 16v4" /></Icon> },
  ]

  // A tab the current permissions don't allow must never stay selected. Deriving
  // it (rather than correcting in an effect) means the redirect happens in the
  // same render as the snapshot arriving.
  const permittedTab = Object.entries(access.tabs).find(([, allowed]) => allowed)?.[0] ?? 'overview'
  // Tabs outside TAB_PERMISSIONS: the map is open to all; moderation needs the staff flag.
  // A remembered 'map-moderation' tab from a previous (staff) session falls back here.
  const visibleTab =
    activeTab === 'overview' || activeTab === 'map' || activeTab === 'contributions' || activeTab === 'inbox' || access.tabs[activeTab] || (activeTab === 'map-moderation' && isModerator) || (activeTab === 'payments' && isModerator) || (activeTab === 'incidents' && isModerator)
      ? activeTab
      : permittedTab

  function signOut() {
    auth.logout()
    forgetAccessCache()
    navigate('/login')
  }

  async function selectVehicle(vehicle) {
    if (vehicle.is_active === false) {
      setVehicleSelectionError('Reactivate this vehicle before selecting it.')
      return
    }
    setVehicleSelectionError(null)
    try {
      await activateVehicle(vehicle.rawId ?? vehicle.id)
      setSelectedVehicleId(String(vehicle.id))
      setIsVehiclePickerOpen(false)
      setVehicles((current) => current.map((item) => ({
        ...item,
        is_selected: String(item.id) === String(vehicle.id),
      })))
    } catch (err) {
      setVehicleSelectionError(err.message)
    }
  }

  // The platform console is for Django superusers only. Workspace-level powers
  // such as `members.manage` belong to an organization owner, not the platform.
  const isSuperAdmin = isPlatformSuperUser

  // Every platform section is its own URL, so back/forward and bookmarks work and the
  // sidebar is identical on the overview and on the management pages.
  const handleSuperAdminNav = (id) => {
    if (id !== 'sa-overview') navigate(platformRoute(id))
  }

  if (isSuperAdmin) {
    return (
      <main className={`dashboard-shell super-admin-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
        <DashboardHeader
          subtitle="SUPER ADMIN"
          syncState={syncState}
          pending={pending}
          profileName={organization?.name ?? 'Platform Admin'}
          roleLabel={PLATFORM_ROLE_LABEL}
          onSignOut={signOut}
        />

        <Sidebar
          items={platformNavItems}
          activeTab="sa-overview"
          onTabChange={handleSuperAdminNav}
          collapsed={sidebarCollapsed}
          onCollapsedChange={setSidebarCollapsed}
          title="PLATFORM"
          subtitle="Super Admin"
          ariaLabel="Platform sections"
          footer={<div className="sidebar-footer-copy"><small>ACCESS LEVEL</small><strong>SUPER ADMIN</strong></div>}
        />

        <section className="dashboard-content super-admin-content">
          <div className="super-admin-hero" id="sa-overview">
            <div>
              <p className="eyebrow">SUPER ADMIN CONSOLE</p>
              <h1>Platform control center</h1>
            </div>
            <span className="live-pill"><i /> ALL SYSTEMS ONLINE</span>
          </div>

          {superAdminError && (
            <div className="dashboard-notice" role="alert">
              {superAdminError}
              <button type="button" onClick={() => {
                setSuperAdminError(null)
                setSuperAdminLoading(true)
                fetchSuperadminOverview()
                  .then(setSuperAdminOverview)
                  .catch((error) => setSuperAdminError(error.message))
                  .finally(() => setSuperAdminLoading(false))
              }}>Retry</button>
            </div>
          )}

          <div className="super-admin-stat-grid" aria-busy={superAdminLoading}>
            <article className="metric-card super-admin-metric">
              <small>ACTIVE ORGANIZATIONS</small>
              <strong>{superAdminOverview?.metrics?.active_workspaces ?? '—'}</strong>
              <p>Active workspaces</p>
            </article>
            <article className="metric-card super-admin-metric">
              <small>SUBSCRIPTIONS</small>
              <strong>{superAdminOverview?.metrics?.active_subscriptions ?? '—'}</strong>
              <p>Workspace subscriptions</p>
            </article>
            <article className="metric-card super-admin-metric">
              <small>MEMBERS</small>
              <strong>{superAdminOverview?.metrics?.active_members ?? '—'}</strong>
              <p>Unique active members</p>
            </article>
            <article className="metric-card super-admin-metric">
              <small>ACTIVE PLANS</small>
              <strong>{superAdminOverview?.metrics?.active_plans ?? '—'}</strong>
              <p>Available platform plans</p>
            </article>
          </div>

          <div className="super-admin-grid">
            <section className="panel super-admin-panel" id="sa-workspaces-overview">
              <div className="panel-title"><h2>Workspace overview</h2><b>LIVE</b></div>
              <div className="super-admin-list">
                {superAdminOverview?.workspaces?.length ? superAdminOverview.workspaces.map((workspace) => (
                  <div key={workspace.id}><span>{workspace.name}</span><strong>{workspace.plan} · {workspace.members} members</strong></div>
                )) : <p className="super-admin-empty">{superAdminLoading ? 'Loading workspaces…' : 'No active workspaces.'}</p>}
              </div>
            </section>

            <section className="panel super-admin-panel" id="sa-plans">
              <div className="panel-title"><h2>Plan access</h2><b>FEATURES</b></div>
              <div className="super-admin-list">
                {superAdminOverview?.plans?.length ? superAdminOverview.plans.map((plan) => (
                  <div key={plan.id}><span>{plan.name}{plan.is_default ? ' (default)' : ''}</span><strong>{plan.workspaces} workspaces</strong></div>
                )) : <p className="super-admin-empty">{superAdminLoading ? 'Loading plans…' : 'No active plans.'}</p>}
              </div>
            </section>

            <section className="panel super-admin-panel wide" id="sa-actions">
              <div className="panel-title"><h2>Platform actions</h2><b>CONTROL</b></div>
              <p className="super-admin-section-description">Full editors with every field live on their own pages.</p>
              <div className="super-admin-actions">
                <button type="button" onClick={() => handleSuperAdminNav('sa-workspaces')}>Manage workspaces</button>
                <button type="button" onClick={() => handleSuperAdminNav('sa-plans')}>Manage plans</button>
                <button type="button" onClick={() => handleSuperAdminNav('sa-users')}>Manage users</button>
                <button type="button" onClick={() => handleSuperAdminNav('sa-memberships')}>Manage memberships</button>
                <button type="button" onClick={() => handleSuperAdminNav('sa-roles')}>View roles</button>
                <button type="button" onClick={() => handleSuperAdminNav('sa-vehicle-presets')}>Manage vehicle presets</button>
                <button type="button" onClick={() => handleSuperAdminNav('sa-ml')}>Fuel model data</button>
              </div>
            </section>
          </div>
        </section>
      </main>
    )
  }

  if (accessState === 'loading') {
    return (
      <main className="dashboard-shell dashboard-denied-shell">
        <DashboardHeader subtitle="DASHBOARD" showProfile={false} />
        <section className="dashboard-content dashboard-denied">
          <div className="denied-card">
            <p className="eyebrow">CHECKING ACCESS</p>
            <h1>Checking your permissions…</h1>
          </div>
        </section>
      </main>
    )
  }

  // Staff with no workspace rights (or a plan that grants no tabs) still need the community
  // map and its moderation tools. Without this they would land on "Access restricted" with no
  // sidebar at all. Only the two community pages are offered; every workspace tab stays hidden.
  if (isModerator && accessState === 'ready' && !access.canAny(Object.values(TAB_PERMISSIONS).flat())) {
    const modTab = ['map-moderation', 'payments', 'incidents', 'contributions', 'inbox'].includes(activeTab) ? activeTab : 'map'
    return (
      <main className={`dashboard-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
      <UpgradeDialog />
        <DashboardHeader
          subtitle="MODERATION"
          syncState={syncState}
          pending={pending}
          profileName={organization?.name ?? 'Moderator'}
          roleLabel={roleLabel}
          onSignOut={signOut}
        />
        <Sidebar
          items={dashboardNavItems.filter((item) => item.id === 'map' || item.id === 'contributions' || item.id === 'inbox' || item.id === 'map-moderation' || item.id === 'payments' || item.id === 'incidents')}
          activeTab={modTab}
          onTabChange={setActiveTab}
          collapsed={sidebarCollapsed}
          onCollapsedChange={setSidebarCollapsed}
          title="SECTIONS"
          subtitle={roleLabel}
          ariaLabel="Community sections"
        />
        <section className="dashboard-content">
          {modTab === 'contributions'
            ? <Contributions />
            : modTab === 'inbox'
              ? <Inbox />
            : modTab === 'map-moderation'
            ? <MapModeration isModerator onBack={() => setActiveTab('map')} />
            : modTab === 'incidents'
              ? <Incidents onBack={() => setActiveTab('map')} />
            : modTab === 'payments'
              ? <Payments onBack={() => setActiveTab('map')} />
              : <CommunityMap isModerator onBack={() => setActiveTab('map')} />}
        </section>
      </main>
    )
  }

  // The server refused (403 not_a_member / no_workspace) or we could not reach
  // it and have no cached snapshot. Say so — do not fall back to "viewer".
  if (accessState === 'error' || !access.canAny(Object.values(TAB_PERMISSIONS).flat())) {
    return (
      <main className="dashboard-shell dashboard-denied-shell">
        <DashboardHeader
          subtitle="DASHBOARD"
          syncState={syncState}
          pending={pending}
          profileName={organization?.name ?? 'Fleet User'}
          roleLabel={roleLabel}
          onSignOut={signOut}
        />

        <section className="dashboard-content dashboard-denied">
          <div className="denied-card">
            <p className="eyebrow">ACCESS RESTRICTED</p>
            <h1>Dashboard access is unavailable</h1>
            <p>
              {accessError
                ?? `Your role (${roleLabel}) does not currently have access to this workspace's active plan features.`}
              {' '}Ask an administrator to grant the required permissions or upgrade the plan.
            </p>
            <button type="button" className="denied-button" onClick={refresh}>Try again</button>
            <button type="button" className="denied-button" onClick={signOut}>Back to login</button>
          </div>
        </section>
      </main>
    )
  }

  return (
    <main className={`dashboard-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
      <UpgradeDialog />
      <DashboardHeader
        subtitle="DASHBOARD"
        syncState={syncState}
        pending={pending}
        vehicle={selectedVehicle}
        profileName={organization?.name ?? 'Fleet User'}
        roleLabel={roleLabel}
        workspaceOptions={workspaceOptions}
        activeWorkspaceId={active?.workspace?.id}
        onSwitchWorkspace={(id) => {
          switchWorkspace(id)
          setActiveTab('overview')
        }}
        onSignOut={signOut}
      />

      <section className="dashboard-content">
        <div className="eyebrow">DIAGNOSTICS PANEL</div>
        <div className="dashboard-heading"><h1>VEHICLE SMART PERFORMANCE</h1><span className="live-pill"><i /> {selectedVehicle?.status?.replace('_', ' ').toUpperCase() ?? 'NO VEHICLE'}</span></div>

        <section className="package-status" aria-live="polite">
          <div><small>{active?.workspace?.kind === 'personal' ? 'PERSONAL PLAN' : 'WORKSPACE PLAN'}</small><strong>{active?.plan?.name ?? 'NO ACTIVE PLAN'}</strong></div>
          <span>{roleLabel} · {active?.role?.name ?? 'No role'}</span>
        </section>

        <section className="vehicle-card">
          {vehiclesLoading ? (
            <div className="vehicle-summary"><div className="vehicle-card-copy"><h2>Loading vehicles…</h2><p>Fetching your workspace vehicles.</p></div></div>
          ) : vehiclesError ? (
            <div className="vehicle-summary"><div className="vehicle-card-copy"><h2>No vehicle data</h2><p>{vehiclesError}</p></div><div className="vehicle-switcher"><button className="switch-label" type="button" onClick={() => refreshOverview()}>Try again</button><button className="switch-label" type="button" onClick={() => setShowAddVehicle(true)}>+ ADD VEHICLE</button></div></div>
          ) : !selectedVehicle ? (
            <div className="vehicle-summary"><span className="car-badge"><Icon size={27}><path d="M3 16v-3l2-5h14l2 5v3M5 16v2M19 16v2M6 13h12" /><circle cx="6" cy="16" r="1.5" /><circle cx="18" cy="16" r="1.5" /></Icon></span><div className="vehicle-card-copy"><h2>No vehicles yet</h2><p>Add your first vehicle to start tracking fuel, trips, and service.</p></div>{access?.can('vehicles.add') && <div className="vehicle-switcher"><button className="switch-label" type="button" onClick={() => setShowAddVehicle(true)}>+ ADD VEHICLE</button></div>}</div>
          ) : (
          <>
            <div className="vehicle-summary"><span className="car-badge"><Icon size={27}><path d="M3 16v-3l2-5h14l2 5v3M5 16v2M19 16v2M6 13h12" /><circle cx="6" cy="16" r="1.5" /><circle cx="18" cy="16" r="1.5" /></Icon></span><div className="vehicle-card-copy"><h2>{selectedVehicle.name ?? (`${selectedVehicle.make ?? ''} ${selectedVehicle.model ?? ''}`.trim() || 'Vehicle')} <em>{selectedVehicle.registration}</em></h2><p>{[selectedVehicle.engine, selectedVehicle.year].filter((part) => part && part !== '—').join(' • ') || '—'}</p></div>
              <div className="vehicle-switcher"><button className="switch-label" type="button" aria-expanded={isVehiclePickerOpen} aria-haspopup="listbox" onClick={() => setIsVehiclePickerOpen((open) => !open)}>⇄ SWITCH</button>{access?.can('vehicles.add') && <button className="switch-label" type="button" onClick={() => setShowAddVehicle(true)}>+ ADD</button>}{isVehiclePickerOpen && (
                <div className="vehicle-picker" role="listbox" aria-label="Select a vehicle">{ownedVehicles.map((vehicle) => <button className={String(vehicle.id) === String(selectedVehicleId) ? 'current' : ''} type="button" role="option" aria-selected={String(vehicle.id) === String(selectedVehicleId)} key={vehicle.id} onClick={() => selectVehicle(vehicle)}><strong>{vehicle.name ?? `${vehicle.make ?? ''} ${vehicle.model ?? ''}`.trim()}</strong><span>{vehicle.registration} · {vehicle.year}</span></button>)}{presetVehicles.length > 0 && <><small className="vehicle-picker-heading">ADD FROM A PRESET</small>{presetVehicles.map((vehicle) => <button type="button" key={vehicle.id} onClick={() => { const isBike = ['bike','scooter','atv','tricycle'].includes(vehicle.category); setVehicleForm({ name: vehicle.name || (vehicle.registration && vehicle.registration !== vehicle.make ? vehicle.registration : `${vehicle.make} ${vehicle.model}`), make: vehicle.make === '—' ? '' : vehicle.make || '', model: vehicle.model === '—' ? '' : vehicle.model || '', year: vehicle.year === '—' ? '' : vehicle.year || '', license_plate: '', fuel_type: vehicle.fuel_type || 'petrol', transmission: vehicle.transmission || (isBike ? 'manual' : 'automatic'), drive_type: vehicle.drive_type || '', body_type: vehicle.body_type || '', color: vehicle.color || '', doors: vehicle.doors || '', seats: vehicle.seats || '', engine: vehicle.engine || vehicle.engine_type || '', engine_capacity_cc: vehicle.engine_capacity_cc || vehicle.displacement_cc || '', cylinders: vehicle.cylinders || '', power_hp: vehicle.power_hp || '', power_kw: vehicle.power_kw || '', torque_nm: vehicle.torque_nm || '', top_speed_kmh: vehicle.top_speed_kmh || '', curb_weight_kg: vehicle.curb_weight_kg || vehicle.dry_weight_kg || '', tank_capacity_liters: vehicle.tank_capacity_liters || vehicle.tank_capacity_l || vehicle.fuel_capacity_liters || '', combined_fuel_consumption_l_100km: vehicle.combined_fuel_consumption_l_100km || '', city_fuel_consumption_l_100km: vehicle.city_fuel_consumption_l_100km || '', highway_fuel_consumption_l_100km: vehicle.highway_fuel_consumption_l_100km || '', battery_capacity_kwh: vehicle.battery_capacity_kwh || '', electric_range_km: vehicle.electric_range_km || '', odometer_km: '' }); setShowAddVehicle(true); setIsVehiclePickerOpen(false) }}><strong>{vehicle.make} {vehicle.model}</strong><span>{[vehicle.category, vehicle.year, vehicle.engine_capacity_cc ? `${vehicle.engine_capacity_cc}cc` : vehicle.displacement_cc ? `${vehicle.displacement_cc}cc` : vehicle.engine].filter(Boolean).join(' · ')}</span></button>)}</>}</div>
                )}</div>
            </div>
            <div className="health-bars masonry"><div><span>ODOMETER <b>{formatNumber(distanceValue(Number(selectedVehicle.odometer)))} {distanceUnit().toUpperCase()}</b></span><div className="bar"><i style={{ width: '100%' }} /></div><small>Current reading</small></div><div><span>MONTH FUEL <b>{summary ? `${formatNumber(summary.fuel.this_month_liters)} L` : '—'}</b></span><div className="bar green"><i style={{ width: summary && Number(summary.fuel.this_month_liters) > 0 ? '100%' : '0%' }} /></div><small>{summary ? `${summary.fuel.record_count} fill-ups logged` : 'No summary yet'}</small></div></div>
          </>
          )}
        </section>
        {vehicleSelectionError && <p className="vehicle-api-error" role="alert">{vehicleSelectionError}</p>}

        {selectedVehicle?.plan_read_only && <UpgradeNotice title="This vehicle is read-only">Your package allows fewer vehicles than you have. Your data is safe; you can view it, but not add or change records until you upgrade or deactivate another vehicle.</UpgradeNotice>}
        {showAddVehicle && (
          <section className="panel" aria-labelledby="add-vehicle-title">
            <div className="panel-title"><h2 id="add-vehicle-title">Add vehicle</h2><b>NEW</b></div>
            {access?.atLimit('vehicles') && <UpgradeNotice title={`Your ${active?.plan?.name ?? 'package'} allows ${access.limit('vehicles')} vehicle(s) and they are all in use`}>Upgrade for more vehicles, or deactivate one you no longer use.</UpgradeNotice>}
            <form className="super-admin-form" onSubmit={submitVehicle}>
              <input required placeholder="Name (e.g. My Premio)" value={vehicleForm.name} onChange={(event) => setVehicleForm({ ...vehicleForm, name: event.target.value })} />
              <input placeholder="Make (e.g. Toyota)" value={vehicleForm.make} onChange={(event) => setVehicleForm({ ...vehicleForm, make: event.target.value })} />
              <input placeholder="Model (e.g. Premio)" value={vehicleForm.model} onChange={(event) => setVehicleForm({ ...vehicleForm, model: event.target.value })} />
              <input placeholder="License plate (e.g. UBA 123A)" value={vehicleForm.license_plate} onChange={(event) => setVehicleForm({ ...vehicleForm, license_plate: event.target.value })} />
              <input placeholder="VIN" value={vehicleForm.vin || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, vin: event.target.value })} />
              <input type="number" min="1900" max="2100" placeholder="Year" value={vehicleForm.year} onChange={(event) => setVehicleForm({ ...vehicleForm, year: event.target.value })} />
              <input placeholder="Color" value={vehicleForm.color || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, color: event.target.value })} />
              <select value={vehicleForm.body_type || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, body_type: event.target.value })}>
                <option value="">Body type</option>
                {['sedan', 'hatchback', 'suv', 'crossover', 'wagon', 'pickup', 'van', 'coupe', 'convertible', 'bus', 'other'].map((value) => (
                  <option key={value} value={value}>{value.replace(/_/g, ' ').toUpperCase()}</option>
                ))}
              </select>
              <input type="number" min="1" placeholder="Doors" value={vehicleForm.doors || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, doors: event.target.value })} />
              <input type="number" min="1" placeholder="Seats" value={vehicleForm.seats || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, seats: event.target.value })} />
              <select value={vehicleForm.fuel_type} onChange={(event) => setVehicleForm({ ...vehicleForm, fuel_type: event.target.value })}><option value="petrol">Petrol</option><option value="diesel">Diesel</option><option value="electric">Electric</option><option value="hybrid">Hybrid</option><option value="lpg">LPG</option><option value="cng">CNG</option><option value="other">Other</option></select>
              <input type="number" min="1" placeholder="Engine (cc)" value={vehicleForm.engine_capacity_cc || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, engine_capacity_cc: event.target.value })} />
              <input type="number" min="1" placeholder="Cylinders" value={vehicleForm.cylinders || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, cylinders: event.target.value })} />
              <select value={vehicleForm.transmission || 'automatic'} onChange={(event) => setVehicleForm({ ...vehicleForm, transmission: event.target.value })}><option value="manual">Manual</option><option value="automatic">Automatic</option><option value="cvt">CVT</option><option value="dct">DCT</option><option value="amt">AMT</option><option value="other">Other</option></select>
              <select value={vehicleForm.drive_type || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, drive_type: event.target.value })}><option value="">Drive type</option><option value="fwd">FWD</option><option value="rwd">RWD</option><option value="awd">AWD</option><option value="4wd">4WD</option><option value="other">Other</option></select>
              <input type="number" min="0" step="0.01" placeholder="Power (hp)" value={vehicleForm.power_hp || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, power_hp: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Power (kW)" value={vehicleForm.power_kw || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, power_kw: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Torque (Nm)" value={vehicleForm.torque_nm || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, torque_nm: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Top speed (km/h)" value={vehicleForm.top_speed_kmh || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, top_speed_kmh: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Curb weight (kg)" value={vehicleForm.curb_weight_kg || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, curb_weight_kg: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Tank capacity (L)" value={vehicleForm.tank_capacity_liters || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, tank_capacity_liters: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Combined (L/100 km)" value={vehicleForm.combined_fuel_consumption_l_100km || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, combined_fuel_consumption_l_100km: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="City (L/100 km)" value={vehicleForm.city_fuel_consumption_l_100km || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, city_fuel_consumption_l_100km: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Highway (L/100 km)" value={vehicleForm.highway_fuel_consumption_l_100km || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, highway_fuel_consumption_l_100km: event.target.value })} />
              <input type="number" min="0" step="0.01" placeholder="Battery (kWh)" value={vehicleForm.battery_capacity_kwh || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, battery_capacity_kwh: event.target.value })} />
              <input type="number" min="0" placeholder="Electric range (km)" value={vehicleForm.electric_range_km || ''} onChange={(event) => setVehicleForm({ ...vehicleForm, electric_range_km: event.target.value })} />
              <input type="number" min="0" step="0.1" placeholder="Odometer (km)" value={vehicleForm.odometer_km} onChange={(event) => setVehicleForm({ ...vehicleForm, odometer_km: event.target.value })} />
              {vehicleFormError && <p className="dashboard-notice" role="alert">{vehicleFormError}</p>}
              <div className="super-admin-dialog-actions"><button type="button" onClick={() => setShowAddVehicle(false)}>Cancel</button><button type="submit" disabled={vehicleSaving || access?.atLimit('vehicles')}>{vehicleSaving ? 'Adding…' : 'Add vehicle'}</button></div>
            </form>
          </section>
        )}

        {visibleTab === 'telemetry' ? (
          <Telemetry
            onBack={() => setActiveTab('overview')}
            vehicle={selectedVehicle}
            access={access}
          />
        ) : visibleTab === 'fuel' ? (
          <Fuel onBack={() => setActiveTab('overview')} vehicle={selectedVehicle} access={access} />
        ) : visibleTab === 'services' ? (
          <Services onBack={() => setActiveTab('overview')} vehicle={selectedVehicle} access={access} />
        ) : visibleTab === 'trips' ? (
          <Trips onBack={() => setActiveTab('overview')} vehicle={selectedVehicle} access={access} />
        ) : visibleTab === 'tracking' ? (
          <Tracking onBack={() => setActiveTab('overview')} vehicles={vehicles} access={access} />
        ) : visibleTab === 'analytics' ? (
          <Analytics onBack={() => setActiveTab('overview')} vehicles={vehicles} access={access} />
        ) : visibleTab === 'map' ? (
          <CommunityMap isModerator={isModerator} onBack={() => setActiveTab('overview')} />
        ) : visibleTab === 'contributions' ? (
          <Contributions />
        ) : visibleTab === 'inbox' ? (
          <Inbox />
        ) : visibleTab === 'map-moderation' && isModerator ? (
          <MapModeration isModerator={isModerator} onBack={() => setActiveTab('overview')} />
        ) : visibleTab === 'incidents' && isModerator ? (
          <Incidents onBack={() => setActiveTab('overview')} />
        ) : visibleTab === 'payments' && isModerator ? (
          <Payments onBack={() => setActiveTab('overview')} />
        ) : visibleTab === 'billing' ? (
          <Billing onBack={() => setActiveTab('overview')} />
        ) : visibleTab === 'system' ? (
          <System key={selectedVehicle ? String(selectedVehicle.id) : 'system'} onBack={() => setActiveTab('overview')} vehicle={selectedVehicle} vehicles={vehicles} access={access} onVehiclesChanged={loadVehicles} />
        ) : (
          <div className="masonry">
        <section className="metric-grid">
          <Metric label="ODOMETER" value={selectedVehicle ? formatNumber(distanceValue(Number(selectedVehicle.odometer))) : '\u2014'} detail={summaryLoading ? 'LOADING\u2026' : `${distanceUnit().toUpperCase()} CURRENT`} accent="cyan" icon={<Icon><path d="M4 18a8 8 0 1 1 16 0" /><path d="m12 14 3-3M4 18h16" /></Icon>} />
          <Metric label="FUEL COST" value={summary ? formatUgxShort(summary.fuel.this_month_cost) : summaryLoading ? '\u2026' : '\u2014'} detail="UGX THIS MONTH" accent="white" icon={<Icon><rect x="3" y="6" width="17" height="12" rx="2" /><path d="M7 10h6v4H7zM20 9l2 2v5" /></Icon>} />
          <Metric label="DISTANCE" value={summary ? formatNumber(distanceValue(Number(summary.trips.month_distance_km))) : summaryLoading ? '\u2026' : '\u2014'} detail={summary ? `${distanceUnit().toUpperCase()} THIS MONTH  \u25c9 ${summary.trips.month_count} TRIPS` : 'NO TRIPS YET'} accent="white" icon={<Icon><path d="M6 4v16M18 4v16M6 7c5 0 7 3 12 3M6 17c5 0 7-3 12-3" /><circle cx="6" cy="4" r="2" /><circle cx="18" cy="4" r="2" /></Icon>} />
          <Metric label="EFFICIENCY" value={efficiency} detail={`MONTHLY TRIP FUEL / DISTANCE · ${consumptionUnit().toUpperCase()}`} accent="amber" icon={<Icon><path d="M12 3a9 9 0 1 1-9 9" /><path d="M12 7v5l3 2" /></Icon>} />
          <Metric label="SERVICE SPEND" value={summary ? formatUgxShort(summary.maintenance.this_month_cost) : summaryLoading ? '\u2026' : '\u2014'} detail={summary ? `UGX THIS MONTH \u00b7 ${summary.maintenance.record_count} RECORDS` : 'NO RECORDS YET'} accent="amber" icon={<Icon><path d="M12 3a9 9 0 1 1-9 9" /><path d="M12 7v5l3 2" /></Icon>} />
          {(summaryError || vehiclesError) && <p className="dashboard-notice" role="alert">{summaryError ?? vehiclesError} <button type="button" className="dashboard-retry" onClick={() => refreshOverview()}>Try again</button></p>}
        </section>
        <p className="sample-dashboard-note" role="note">Chart, alerts, and sensor-specific panels below are illustrative until records or live telemetry are connected.</p>

        <section className="panel telemetry-panel">
          <div className="panel-title"><h2><span className="trend-icon">⌁</span> TELEMETRY CURVES</h2></div>
          <div className="chart-meta"><span>TRIP CONSUMPTION ({consumptionUnit().toUpperCase()})</span><strong>{consumptionAvg !== null ? `Avg ${fmtConsumption(consumptionAvg)}` : 'No data yet'}</strong></div>
          {consumption ? (
            <div className="chart">
              <div className="chart-grid" />
              <svg viewBox="0 0 600 230" preserveAspectRatio="none" role="img" aria-label="Trip consumption curve">
                <defs><linearGradient id="area" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stopColor="#3bd4f2" stopOpacity=".34" /><stop offset="1" stopColor="#3bd4f2" stopOpacity="0" /></linearGradient></defs>
                <path className="chart-area" d={`${consumption.d} L600,230 L0,230Z`} />
                <path className="chart-line" d={consumption.d} />
                <circle className="point end-point" cx={consumption.lastX} cy={consumption.lastY} r="5" />
              </svg>
              <span className="chart-label peak">{consumption.max.toFixed(1)}L (Peak)</span>
              <span className="chart-label low">{consumption.min.toFixed(1)}L (Min)</span>
            </div>
          ) : (
            <p className="super-admin-empty">Log at least two trips with distance and fuel to see your real consumption curve.</p>
          )}
          <div className="trip-labels">{monthTrips.length ? `${monthTrips.length} recent trip${monthTrips.length === 1 ? '' : 's'} \u00b7 oldest \u2192 newest` : 'No trip data yet'}</div>
        </section>

        <section className="panel alert-panel service">
          <div className="panel-accent amber-line" />
          <div className="card-top"><span className="service-icon"><Icon><path d="m14 6 4 4M13 7l4-4 4 4-4 4M4 20l6-6M3 16l5 5 3-3-5-5z" /></Icon></span><div><small>NEXT SERVICE ALERT</small><h2>{nextReminder ? (nextReminder.service_type || 'Service due') : 'No open reminders'}</h2></div><b>{reminderDueLabel}</b></div>
          {nextReminder && (
            <div className="service-meter">
              <span>Maintenance threshold <b>{nextReminder.km_remaining !== null && nextReminder.km_remaining !== undefined ? `${fmtDistance(nextReminder.km_remaining)} remaining` : nextReminder.due_date ? `Due ${nextReminder.due_date}` : 'Due soon'}</b></span>
              <div className="meter"><i /></div>
              <span>{nextReminder.due_odometer_km ? `Target: ${fmtDistance(nextReminder.due_odometer_km)}` : 'No odometer target'}{nextReminder.due_date ? ` \u00b7 ${nextReminder.due_date}` : ''}</span>
            </div>
          )}
          <div className="service-bottom">
            <p>{reminders.length ? `${reminders.length} open reminder${reminders.length === 1 ? '' : 's'}\nfor this vehicle` : 'Nothing due right now'}</p>
            <button type="button" onClick={() => setActiveTab('services')}>VIEW<br />SERVICE <Icon size={15}><path d="M5 4h14v16H5zM8 2v4M16 2v4M5 9h14" /></Icon></button>
          </div>
        </section>

        {!access?.can('predictions.use') && <UpgradeNotice title="Route and fuel predictions are part of a paid package" />}
        {access?.can('predictions.use') && (
          <section className="panel alert-panel predictive">
            <div className="panel-accent cyan-line" />
            <div className="card-top"><span className="service-icon cyan-bg"><Icon><rect x="4" y="7" width="16" height="12" rx="2" /><path d="M8 7V4h8v3M8 12h.01M12 12h.01M16 12h.01M8 16h.01M12 16h.01M16 16h.01" /></Icon></span><div><small>FREQUENT ROUTE</small><h2>{frequentTrip ? `${formatNumber(frequentTrip.avgKm)} km ${frequentTrip.start} \u2192 ${frequentTrip.destination}` : 'Not enough trip history'}</h2></div><b className="optimized">{frequentTrip ? `${frequentTrip.count} TRIPS` : 'LEARNING'}</b></div>
            {frequentTrip ? (
              <>
                <p className="route">△ &nbsp;{frequentTrip.start}&nbsp; → &nbsp;{frequentTrip.destination} <small>Most repeated route this month</small></p>
                <div className="prediction-stats">
                  <div><small>ESTIMATED BURN</small><strong>{frequentTrip.avgLiters !== null ? `${frequentTrip.avgLiters.toFixed(1)} Liters` : '—'}</strong></div>
                  <div><small>PROJECTED COST</small><strong>{frequentTrip.avgCost !== null ? `UGX ${formatUgxShort(frequentTrip.avgCost)}` : '—'}</strong></div>
                </div>
                <div className="predictive-footer">
                  <p>Average of {frequentTrip.count} logged trips<br />on this route</p>
                  <button type="button" onClick={() => setActiveTab('trips')}>START<br />TRIP <span>→</span></button>
                </div>
              </>
            ) : (
              <div className="predictive-footer"><p>Log the same route twice and the estimate appears here.</p></div>
            )}
          </section>
        )}

        <section className="panel reminders">
          <div className="panel-title"><h2><span className="warning">△</span> ALERTS &amp; REMINDERS</h2><b>{reminders.length} ACTIVE</b></div>
          {reminders.length ? reminders.map((reminder) => (
            <div className="reminder" key={reminder.id}>
              <i />
              <div>
                <strong>{reminder.service_type || 'Service reminder'}</strong>
                <p>{[reminder.km_remaining !== null && reminder.km_remaining !== undefined ? `Due in ${fmtDistance(reminder.km_remaining)}` : null, reminder.due_date ? `By ${reminder.due_date}` : null, reminder.notes].filter(Boolean).join(' · ') || 'Scheduled maintenance'}</p>
              </div>
              <small className={reminder.computed_status === 'overdue' || (reminder.days_remaining !== null && reminder.days_remaining <= 7) ? 'warning-text' : ''}>{reminder.computed_status || reminder.status || 'open'}</small>
            </div>
          )) : <p className="super-admin-empty">No open reminders for this vehicle.</p>}
          {access?.can('maintenance.view') && (
            <button className="diagnostic-button" type="button" onClick={() => setActiveTab('services')}>
              <Icon size={16}><rect x="4" y="5" width="16" height="14" rx="2" /><path d="M8 5V3h8v2M8 12h3M14 12h3M8 15h3" /></Icon> OPEN MAINTENANCE
            </button>
          )}
        </section>
          </div>
        )}
      </section>

      <Sidebar
        items={dashboardNavItems}
        activeTab={visibleTab}
        onTabChange={setActiveTab}
        collapsed={sidebarCollapsed}
        onCollapsedChange={setSidebarCollapsed}
        title="SECTIONS"
        subtitle={roleLabel}
        ariaLabel="Dashboard sections"
        footer={<div className="sidebar-footer-copy"><small>ACTIVE ROLE</small><strong>{roleLabel}</strong></div>}
      />
    </main>
  )
}