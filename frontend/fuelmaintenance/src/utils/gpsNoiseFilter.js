// Cleans the raw GPS stream of a trip (same rules as the mobile app's GpsNoiseFilter).
//
// Phones often start with a wrong first fix (a cached or cell-tower position) that is corrected
// within seconds; recording it makes the trip "move" from a place the vehicle never was, even
// while parked. The filter ignores poor-accuracy fixes, waits for two consecutive fixes that
// agree before fixing the start (dropping the earlier wrong ones), rejects fixes that imply an
// impossible speed (accepting a new place only when three in a row agree), and ignores drift
// while stationary.

const EARTH_RADIUS_M = 6371008.8

export function metersBetween(a, b) {
  const rad = (deg) => (deg * Math.PI) / 180
  const dLat = rad(b.latitude - a.latitude)
  const dLon = rad(b.longitude - a.longitude)
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.latitude)) * Math.cos(rad(b.latitude)) * Math.sin(dLon / 2) ** 2
  return 2 * EARTH_RADIUS_M * Math.asin(Math.sqrt(h))
}

export const Verdict = Object.freeze({
  ACCEPT: 'accept',
  WARMING_UP: 'warming-up',
  POOR_ACCURACY: 'poor-accuracy',
  JUMP: 'jump',
  DRIFT: 'drift',
})

// A fix is { latitude, longitude, time (ms), accuracy (m) | null, speed (m/s) | null }.
const acc = (fix) => (Number.isFinite(fix.accuracy) && fix.accuracy > 0 ? fix.accuracy : null)
const spd = (fix) => (Number.isFinite(fix.speed) && fix.speed >= 0 ? fix.speed : null)

export function createGpsNoiseFilter({
  maxWarmupAccuracy = 40,
  maxAccuracy = 65,
  maxSpeed = 70, // m/s, about 252 km/h
  agreeRadius = 15,
  stationarySpeed = 0.8,
  maxWarmupFixes = 8,
} = {}) {
  let anchor = null
  let candidate = null
  let warmupSeen = 0
  let outliers = []

  function agree(a, b) {
    const d = metersBetween(a, b)
    const radius = Math.max(agreeRadius, acc(a) ?? 0, acc(b) ?? 0)
    if (d <= radius) return true
    const dt = (b.time - a.time) / 1000
    const speed = spd(b)
    if (dt > 0.5 && speed !== null && speed > 3) {
      return Math.abs(d / dt - speed) <= Math.max(3, speed * 0.5)
    }
    return false
  }

  function warmup(fix) {
    warmupSeen += 1
    const a = acc(fix)
    const decent = a === null || a <= maxWarmupAccuracy
    const tooLate = warmupSeen > maxWarmupFixes
    if (!decent && !(tooLate && (a ?? 0) <= maxAccuracy)) return Verdict.POOR_ACCURACY
    if (candidate && agree(candidate, fix)) {
      anchor = fix
      candidate = null
      return Verdict.ACCEPT
    }
    if (tooLate) {
      anchor = fix
      candidate = null
      return Verdict.ACCEPT
    }
    candidate = fix // the earlier one is dropped: it was probably the wrong one
    return Verdict.WARMING_UP
  }

  return {
    get started() { return anchor !== null },
    reset() { anchor = null; candidate = null; warmupSeen = 0; outliers = [] },
    add(fix) {
      if (!anchor) return warmup(fix)
      const a = acc(fix)
      if (a !== null && a > maxAccuracy) return Verdict.POOR_ACCURACY

      const d = metersBetween(anchor, fix)
      const dt = (fix.time - anchor.time) / 1000
      const reported = spd(fix)
      const implied = dt > 0.5 ? d / dt : d > 50 ? Infinity : 0
      const leap = implied > maxSpeed || (d > 150 && implied > 2.5 * ((reported ?? 0) > 8 ? reported : 8))
      if (leap) {
        outliers.push(fix)
        if (outliers.length > 3) outliers.shift()
        if (outliers.length === 3 && agree(outliers[0], outliers[1]) && agree(outliers[1], outliers[2])) {
          outliers = []
          anchor = fix
          return Verdict.ACCEPT
        }
        return Verdict.JUMP
      }
      outliers = []

      const still = (reported ?? Infinity) < stationarySpeed || (reported === null && d < 12)
      const wobble = Math.max(12, acc(anchor) ?? 0, a ?? 0)
      if (still && d < wobble) return Verdict.DRIFT

      anchor = fix
      return Verdict.ACCEPT
    },
  }
}
