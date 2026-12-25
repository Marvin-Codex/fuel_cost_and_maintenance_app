import { useSyncExternalStore } from 'react'

/**
 * Display units. Everything is stored and sent metric (km, litres, km/h, L/100 km, price per
 * litre); values are converted only where they are shown or typed.
 */
const KM_PER_MILE = 1.609344
const LITRES_PER_GALLON = 3.785411784 // US gallon
const MPG_FACTOR = 235.214583
const KEY = 'fm-units'

function readStored() {
  try { return localStorage.getItem(KEY) === 'imperial' ? 'imperial' : 'metric' } catch { return 'metric' }
}

let mode = readStored()
const listeners = new Set()

export function setUnits(next) {
  const value = next === 'imperial' ? 'imperial' : 'metric'
  if (value === mode) return
  mode = value
  try { localStorage.setItem(KEY, value) } catch { /* private mode */ }
  listeners.forEach((fn) => fn())
}

export const getUnits = () => mode
export const isImperial = () => mode === 'imperial'

/** Re-renders the calling component when the units setting changes. */
export function useUnits() {
  return useSyncExternalStore(
    (fn) => { listeners.add(fn); return () => listeners.delete(fn) },
    () => mode,
  )
}

export const distanceUnit = () => (isImperial() ? 'mi' : 'km')
export const volumeUnit = () => (isImperial() ? 'gal' : 'L')
export const speedUnit = () => (isImperial() ? 'mph' : 'km/h')
export const consumptionUnit = () => (isImperial() ? 'mpg' : 'L/100 km')
export const priceUnit = () => (isImperial() ? '/gal' : '/L')

// metric -> shown
export const distanceValue = (km) => (isImperial() ? km / KM_PER_MILE : km)
export const volumeValue = (l) => (isImperial() ? l / LITRES_PER_GALLON : l)
export const speedValue = (kmh) => (isImperial() ? kmh / KM_PER_MILE : kmh)
export const priceValue = (perLitre) => (isImperial() ? perLitre * LITRES_PER_GALLON : perLitre)
export const consumptionValue = (lPer100) => {
  if (!isImperial()) return lPer100
  return lPer100 > 0 ? MPG_FACTOR / lPer100 : null
}

// typed -> metric
export const toKm = (v) => (isImperial() ? v * KM_PER_MILE : v)
export const toLitres = (v) => (isImperial() ? v * LITRES_PER_GALLON : v)
export const toPricePerLitre = (v) => (isImperial() ? v / LITRES_PER_GALLON : v)

const num = (v) => (v === null || v === undefined || v === '' ? NaN : Number(v))
const grouped = (n, digits = 0) => n.toLocaleString('en-UG', { maximumFractionDigits: digits, minimumFractionDigits: digits })

export function fmtDistance(km, digits = 0) {
  const n = num(km); if (!Number.isFinite(n)) return '—'
  return `${grouped(distanceValue(n), digits)} ${distanceUnit()}`
}
export function fmtVolume(l, digits = 1) {
  const n = num(l); if (!Number.isFinite(n)) return '—'
  return `${grouped(volumeValue(n), digits)} ${volumeUnit()}`
}
export function fmtSpeed(kmh, digits = 0) {
  const n = num(kmh); if (!Number.isFinite(n)) return '—'
  return `${grouped(speedValue(n), digits)} ${speedUnit()}`
}
export function fmtConsumption(l100, digits = 1) {
  const n = num(l100); if (!Number.isFinite(n)) return '—'
  const v = consumptionValue(n)
  return v === null ? `— ${consumptionUnit()}` : `${v.toFixed(digits)} ${consumptionUnit()}`
}
export function fmtPrice(perLitre, digits = 0) {
  const n = num(perLitre); if (!Number.isFinite(n)) return '—'
  return `${grouped(priceValue(n), digits)}${priceUnit()}`
}
/** A stored value as the plain number shown in an input (no thousands separators). */
export const inputNumber = (v, digits = 2) => {
  const n = num(v); if (!Number.isFinite(n)) return ''
  return String(Math.round(n * 10 ** digits) / 10 ** digits)
}
