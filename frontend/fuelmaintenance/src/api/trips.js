import { authenticatedFetch } from './auth'

async function request(path, { method = 'GET', body } = {}) {
  let response
  try {
    response = await authenticatedFetch(path, {
      method,
      headers: body ? { 'Content-Type': 'application/json' } : {},
      ...(body ? { body: JSON.stringify(body) } : {}),
    })
  } catch (error) {
    throw error instanceof Error
      ? error
      : new Error('Cannot reach the server. Check your connection and try again.')
  }

  const data = response.status === 204
    ? null
    : await response.json().catch(() => null)
  if (!response.ok) {
    const detail = data?.detail
      ?? Object.values(data ?? {}).flat(Infinity).find((value) => typeof value === 'string')
    throw new Error(detail || `Trip request failed (${response.status}).`)
  }
  return data
}

function queryString(filters = {}) {
  const params = new URLSearchParams()
  if (filters.vehicle) params.set('vehicle', filters.vehicle)
  if (filters.dateFrom) params.set('date_from', filters.dateFrom)
  if (filters.dateTo) params.set('date_to', filters.dateTo)
  return params.toString()
}

async function getAll(path) {
  const records = []
  let nextPath = path
  while (nextPath) {
    const page = await request(nextPath)
    records.push(...(Array.isArray(page) ? page : page.results ?? []))
    nextPath = !Array.isArray(page) && page.next
      ? new URL(page.next, window.location.origin).pathname
        + new URL(page.next, window.location.origin).search
      : null
  }
  return records
}

export function listTrips(filters) {
  const query = queryString(filters)
  return getAll(`/api/v1/trips/${query ? `?${query}` : ''}`)
}

export function getTripSummary(filters) {
  const query = queryString(filters)
  return request(`/api/v1/trips/summary/${query ? `?${query}` : ''}`)
}

export function startTrip({ vehicle, start_location, destination }) {
  return request('/api/v1/trips/', {
    method: 'POST',
    body: { vehicle, start_location, destination },
  })
}

export function completeTrip(tripId, endOdometerKm) {
  return request(`/api/v1/trips/${tripId}/`, {
    method: 'PATCH',
    body: {
      end_odometer_km: Number(endOdometerKm),
    },
  })
}

/** The recorded trail of a trip: {trip, points: [...], stats: {...}}. */
export function getTripTrack(tripId) {
  return request(`/api/v1/trips/${tripId}/track/`)
}

/** Upload recorded GPS points in chunks. Safe to repeat: the server ignores points it has. */
export async function uploadTripPoints(tripId, points, chunk = 500) {
  for (let i = 0; i < points.length; i += chunk) {
    await request(`/api/v1/trips/${tripId}/gps-points/batch/`, {
      method: 'POST',
      body: { points: points.slice(i, i + chunk) },
    })
  }
}

export const listTripShares = (tripId) => request(`/api/v1/trips/${tripId}/shares/`)
export const createTripShare = (tripId, body) => request(`/api/v1/trips/${tripId}/shares/`, { method: 'POST', body })
export const revokeTripShare = (tripId, shareId) => request(`/api/v1/trips/${tripId}/shares/${shareId}/`, { method: 'DELETE' })

const PUBLIC_API_BASE = import.meta.env.VITE_API_BASE_URL ?? (import.meta.env.DEV ? '' : 'http://localhost:8000')

/** Public: no login, no auth header (a stale session must not interfere). */
export async function getSharedTrip(token) {
  let response
  try {
    response = await fetch(`${PUBLIC_API_BASE}/api/v1/shared-trips/${encodeURIComponent(token)}/`, { credentials: 'omit' })
  } catch {
    throw new Error('Cannot reach the server. Check your connection and try again.')
  }
  if (response.status === 404) throw new Error('This link is no longer available. It may have expired or been withdrawn.')
  if (response.status === 429) throw new Error('Too many requests. Please wait a minute and try again.')
  if (!response.ok) throw new Error('Could not load this trip.')
  return response.json()
}

export const getOdometer = (vehicleId) => request(`/api/v1/vehicles/${vehicleId}/odometer/`)
export const confirmOdometer = (vehicleId, reading) =>
  request(`/api/v1/vehicles/${vehicleId}/odometer/`, { method: 'POST', body: { reading: Number(reading) } })
