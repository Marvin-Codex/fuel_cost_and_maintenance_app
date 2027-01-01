// Community map API client (places, reviews, moderation).
// Rights are decided by the server. Staff-only calls (approve/hide/pending queue) will return
// 403 for anyone else no matter what the UI shows.

import { authenticatedFetch } from './auth'

const BASE = '/api/v1'

/** Error carrying the server's `code`, HTTP status and (for 429) seconds to wait. */
export class MapApiError extends Error {
  constructor(message, { status, code, retryAfter } = {}) {
    super(message)
    this.name = 'MapApiError'
    this.status = status
    this.code = code
    this.retryAfter = retryAfter
  }
}

function firstMessage(body) {
  if (!body) return null
  if (typeof body.detail === 'string') return body.detail
  for (const value of Object.values(body)) {
    if (Array.isArray(value) && typeof value[0] === 'string') return value[0]
    if (typeof value === 'string') return value
  }
  return null
}

export const listPendingPictures = (signal) => request('/media/pending/', { signal })
export const listHiddenPictures = (signal) => request('/media/pending/', { signal, params: { status: 'hidden' } })
export const listHiddenContent = (signal, params) => request('/community-hidden/', { signal, params })
export const restoreContent = (target_type, target_id) => request('/community-hidden/', { method: 'POST', body: { target_type, target_id } })
export const reviewPicture = (id, action) => request(`/media/${id}/review/`, { method: 'POST', body: { action } })

export async function request(path, { method = 'GET', body, signal, params } = {}) {
  const query = params
    ? '?' + new URLSearchParams(Object.entries(params).filter(([, v]) => v !== undefined && v !== null && v !== '')).toString()
    : ''
  const response = await authenticatedFetch(`${BASE}${path}${query}`, {
    method,
    signal,
    headers: body ? { 'Content-Type': 'application/json' } : undefined,
    body: body ? JSON.stringify(body) : undefined,
  })
  if (response.status === 204) return null
  let data = null
  try {
    data = await response.json()
  } catch {
    /* empty or non-JSON body */
  }
  if (!response.ok) {
    if (response.status === 429) {
      const wait = Number(response.headers.get('Retry-After')) || 60
      throw new MapApiError('Too many requests. Please wait a moment.', { status: 429, retryAfter: wait })
    }
    if (response.status === 403) {
      throw new MapApiError(firstMessage(data) || 'You are not allowed to do this.', { status: 403, code: data?.code })
    }
    const message = firstMessage(data)
    if (!message) {
      // The server gave us nothing readable (typically an HTML 500 page). Say what failed so a
      // developer can act on it; the details also go to the console.
      console.error(`[map] ${method} ${path} -> HTTP ${response.status}`, data)
    }
    throw new MapApiError(
      message || (response.status >= 500
        ? `The server hit a problem (HTTP ${response.status}) loading ${path}. Please try again, and tell an admin if it keeps happening.`
        : `Something went wrong (HTTP ${response.status}). Please try again.`),
      { status: response.status, code: data?.code },
    )
  }
  return data
}

/** Trip-planning search: community places first, then OpenStreetMap. Public. */
export const searchPlaces = (q, signal) => request('/place-search/', { params: { q }, signal })
export const listCategories = (signal) => request('/place-categories/', { signal })

// Older servers do not send specializations / fuel_prices; default them so the UI never crashes.
const withPlaceDefaults = (place) => ({ specializations: [], fuel_prices: [], ...place })

export const nearbyPlaces = async ({ lat, lng, radius, category, q, specialization, limit = 100 }, signal) => {
  const data = await request('/places/', { params: { lat, lng, radius: Math.round(radius), category, q, specialization, limit }, signal })
  return { ...data, results: data.results.map(withPlaceDefaults) }
}

export const myPlaces = (signal) => request('/places/', { params: { mine: 'true' }, signal })
export const getPlace = (id, signal) => request(`/places/${id}/`, { signal })
export const createPlace = (payload) => request('/places/', { method: 'POST', body: payload })

export const listReviews = (id, signal) => request(`/places/${id}/reviews/`, { signal })
export const saveReview = (id, { rating, text }) => request(`/places/${id}/reviews/`, { method: 'POST', body: { rating, text } })
export const deleteReview = (id) => request(`/places/${id}/reviews/`, { method: 'DELETE' })

// Staff only (server-enforced).
export const listPendingPlaces = (signal) => request('/places/', { params: { status: 'pending' }, signal })
export const approvePlace = (id) => request(`/places/${id}/approve/`, { method: 'POST' })
export const hidePlace = (id) => request(`/places/${id}/hide/`, { method: 'POST' })

// Road reports: short-lived conditions (accident, police, flood...). Public read, signed-in write.
export const REPORT_KINDS = [
  { value: 'accident', label: 'Accident', color: '#dc2626' },
  { value: 'police', label: 'Police checkpoint', color: '#2563eb' },
  { value: 'roadblock', label: 'Road closed', color: '#7c3aed' },
  { value: 'traffic', label: 'Heavy traffic', color: '#ea580c' },
  { value: 'pothole', label: 'Pothole / bad road', color: '#a16207' },
  { value: 'flood', label: 'Flooding', color: '#0891b2' },
  { value: 'breakdown', label: 'Broken-down vehicle', color: '#64748b' },
  { value: 'hazard', label: 'Other hazard', color: '#d97706' },
  { value: 'theft', label: 'Theft hotspot', color: '#be123c' },
  { value: 'robbery', label: 'Robbery / hijacking', color: '#9f1239' },
  { value: 'unsafe', label: 'Unsafe area', color: '#b91c1c' },
  { value: 'suspicious', label: 'Suspicious activity', color: '#c2410c' },
]

export const nearbyReports = ({ lat, lng, radius, limit = 100 }, signal) =>
  request('/road-reports/', { params: { lat, lng, radius: Math.round(radius), limit }, signal })
export const createReport = (payload) => request('/road-reports/', { method: 'POST', body: payload })
export const voteReport = (id, value) => request(`/road-reports/${id}/vote/`, { method: 'POST', body: { value } })
export const resolveReport = (id) => request(`/road-reports/${id}/resolve/`, { method: 'POST' })
// Staff only (server-enforced).
export const hideReport = (id) => request(`/road-reports/${id}/hide/`, { method: 'POST' })

// Flags (any signed-in user) and moderation (staff only, server-enforced).
export const FLAG_REASONS = [
  { value: 'spam', label: 'Spam or fake' },
  { value: 'wrong_info', label: 'Wrong information' },
  { value: 'closed', label: 'Closed or no longer exists' },
  { value: 'offensive', label: 'Offensive' },
  { value: 'duplicate', label: 'Duplicate' },
  { value: 'other', label: 'Other' },
]
export const createFlag = ({ targetType, targetId, reason, note }) =>
  request('/community-flags/', { method: 'POST', body: { target_type: targetType, target_id: targetId, reason, note } })
export const listFlags = (signal, params) => request('/community-flags/', { signal, params })
export const resolveFlag = (id, action) => request(`/community-flags/${id}/resolve/`, { method: 'POST', body: { action } })
export const listAuditLog = (signal, params) => request('/community-audit/', { signal, params })

// Specializations, fuel prices, edit proposals.
export const FUEL_TYPES = [
  { value: 'petrol', label: 'Petrol' },
  { value: 'diesel', label: 'Diesel' },
  { value: 'kerosene', label: 'Kerosene' },
]
export const listSpecializations = (signal) => request('/place-specializations/', { signal })
export const reportFuelPrice = (id, { fuelType, priceUgx }) =>
  request(`/places/${id}/fuel-prices/`, { method: 'POST', body: { fuel_type: fuelType, price_ugx: priceUgx } })
export const proposeEdit = (id, payload) => request(`/places/${id}/edits/`, { method: 'POST', body: payload })
// Staff only (server-enforced).
export const listPlaceEdits = (signal, params) => request('/place-edits/', { signal, params })
export const acceptPlaceEdit = (id) => request(`/place-edits/${id}/accept/`, { method: 'POST' })
export const rejectPlaceEdit = (id) => request(`/place-edits/${id}/reject/`, { method: 'POST' })

// Live (approved / active) community items, for staff.
export const listLiveContent = (signal, params) => request('/community-live/', { signal, params })
export const editLiveContent = (target_type, target_id, fields) => request('/community-live/', { method: 'PATCH', body: { target_type, target_id, fields } })
export const deleteLiveContent = (target_type, target_id) => request('/community-live/', { method: 'DELETE', params: { target_type, target_id } })
export const deactivateContent = (target_type, target_id, reason) => request(`/${target_type === 'place' ? 'places' : 'road-reports'}/${target_id}/hide/`, { method: 'POST', body: { reason } })
