// Community Map API client — places, categories, specializations, reviews, prices, reports, proposals, flags, sync.
// Django mounts the places app at /api/v1/map/ (see fuelmaintenance/urls.py: path('api/v1/map/', include('places.urls')))

import { getActiveWorkspaceId } from './access'
import * as auth from './auth'

const API_BASE_URL = import.meta.env.VITE_API_BASE_URL ?? (import.meta.env.DEV ? '' : 'http://localhost:8000')
const MAP_BASE = '/api/v1/map'

function headers(workspaceId, json = false) {
  const token = auth.readToken()
  const out = {}
  if (token) out.Authorization = `Bearer ${token}`
  const workspace = workspaceId ?? getActiveWorkspaceId()
  if (workspace) out['X-Workspace'] = String(workspace)
  if (json) out['Content-Type'] = 'application/json'
  return out
}

function firstErrorMessage(data, fallback) {
  if (data && typeof data === 'object') {
    if (typeof data.detail === 'string') return data.detail
    const nested = Object.values(data).flat().find((value) => typeof value === 'string')
    if (nested) return nested
  }
  return fallback
}

async function request(path, { method = 'GET', body, workspaceId, errorMessage, signal } = {}) {
  async function doFetch() {
    try {
      return await fetch(`${API_BASE_URL}${path}`, {
        method,
        headers: headers(workspaceId, body !== undefined),
        body: body === undefined ? undefined : JSON.stringify(body),
        signal,
      })
    } catch (e) {
      if (e.name === 'AbortError') throw e
      throw new Error('Cannot reach the server. Check your connection and try again.')
    }
  }
  let response = await doFetch()
  if (response.status === 401) {
    const refreshed = await auth.refresh()
    if (refreshed) {
      response = await doFetch()
    } else {
      auth.logout()
      if (typeof window !== 'undefined') window.location.assign('/login')
      throw new Error('Your session expired. Please sign in again.')
    }
  }
  if (response.status === 401) {
    auth.logout()
    if (typeof window !== 'undefined') window.location.assign('/login')
    throw new Error('Your session expired. Please sign in again.')
  }
  if (response.status === 403) {
    const data = await response.json().catch(() => ({}))
    throw new Error(firstErrorMessage(data, 'You do not have permission for this action.'))
  }
  if (response.status === 404) throw new Error('That record no longer exists.')
  if (response.status === 429) {
    const retryAfter = response.headers.get('Retry-After')
    const waitTime = retryAfter ? `${retryAfter} seconds` : 'a while'
    throw new Error(`Too many requests. Please wait ${waitTime} before trying again.`)
  }
  const data = await response.json().catch(() => ({}))
  if (!response.ok) throw new Error(firstErrorMessage(data, errorMessage || 'The request failed.'))
  return data
}

function query(params) {
  const search = new URLSearchParams()
  for (const [key, value] of Object.entries(params ?? {})) {
    if (value !== undefined && value !== null && value !== '') search.set(key, String(value))
  }
  const text = search.toString()
  return text ? `?${text}` : ''
}

/* Categories & Specializations (Taxonomy) */

export async function listCategories(options = {}) {
  return request(`${MAP_BASE}/taxonomy/`, { ...options, errorMessage: 'Unable to load categories.' })
}

export async function listSpecializations(categoryId, options = {}) {
  return request(`${MAP_BASE}/taxonomy/${encodeURIComponent(categoryId)}/specialize/`, {
    ...options,
    errorMessage: 'Unable to load specializations.',
  })
}

/* Places */

export async function listPlaces(params = {}, options = {}) {
  return request(`${MAP_BASE}/places/${query(params)}`, { ...options, errorMessage: 'Unable to load places.' })
}

export async function getPlace(id, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(id)}/`, { ...options, errorMessage: 'Unable to load the place.' })
}

export async function createPlace(payload, options = {}) {
  return request(`${MAP_BASE}/places/`, { ...options, method: 'POST', body: payload, errorMessage: 'Unable to add the place.' })
}

export async function updatePlace(id, payload, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(id)}/`, { ...options, method: 'PATCH', body: payload, errorMessage: 'Unable to update the place.' })
}

export async function deletePlace(id, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(id)}/`, { ...options, method: 'DELETE', errorMessage: 'Unable to delete the place.' })
}

/* Nearby & Sync (offline-first) */

export async function fetchNearbyPlaces(lat, lng, radius = 5000, filters = {}, options = {}) {
  const params = { lat, lng, radius, ...filters }
  return request(`${MAP_BASE}/places/nearby/${query(params)}`, { ...options, errorMessage: 'Unable to load nearby places.' })
}

export async function syncPlaces(cells, since = null, options = {}) {
  const params = { cells: cells.join(',') }
  if (since) params.since = since
  return request(`${MAP_BASE}/places/sync/${query(params)}`, { ...options, errorMessage: 'Sync failed.' })
}

/* Place Edit Proposals */

export async function listProposals(params = {}, options = {}) {
  return request(`${MAP_BASE}/proposals/${query(params)}`, { ...options, errorMessage: 'Unable to load proposals.' })
}

export async function listProposalsForPlace(placeId, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(placeId)}/proposals/`, {
    ...options,
    errorMessage: 'Unable to load proposals.',
  })
}

export async function getProposal(id, options = {}) {
  return request(`${MAP_BASE}/proposals/${encodeURIComponent(id)}/`, { ...options, errorMessage: 'Unable to load the proposal.' })
}

export async function createProposal(placeId, payload, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(placeId)}/proposals/`, {
    ...options,
    method: 'POST',
    body: payload,
    errorMessage: 'Unable to submit the proposal.',
  })
}

// Note: Proposal moderation requires expert/trusted user status.
// Use ModerationAction API when needed: POST /api/v1/map/proposals/{id}/approve/ or /reject/

/* Reviews */

const REVIEWS_API = '/api/v1/reviews'

export async function listReviews(placeId, params = {}, options = {}) {
  // Reviews are available under PlaceViewSet.reviews action
  return request(`${MAP_BASE}/places/${encodeURIComponent(placeId)}/reviews/${query(params)}`, {
    ...options,
    errorMessage: 'Unable to load reviews.',
  })
}

export async function createReview(placeId, payload, options = {}) {
  // Create review - place is taken from the URL param in the PlaceViewSet.reviews action
  return request(`${MAP_BASE}/places/${encodeURIComponent(placeId)}/reviews/`, {
    ...options,
    method: 'POST',
    body: payload,
    errorMessage: 'Unable to post the review.',
  })
}

export async function voteReviewHelpful(reviewId, options = {}) {
  // Review helpful voting is at /api/v1/reviews/{id}/helpful/
  return request(`${REVIEWS_API}/${encodeURIComponent(reviewId)}/helpful/`, {
    ...options,
    method: 'POST',
    errorMessage: 'Unable to vote on the review.',
  })
}

/* Fuel Price Reports */

export async function listPriceReports(placeId, params = {}, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(placeId)}/prices/${query(params)}`, { ...options, errorMessage: 'Unable to load price reports.' })
}

export async function createPriceReport(placeId, payload, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(placeId)}/prices/`, {
    ...options,
    method: 'POST',
    body: payload,
    errorMessage: 'Unable to submit the price report.',
  })
}

/* Reports / Hazards */

// For hazard/road reports with confirm/dismiss voting
export async function listHazardReports(params = {}, options = {}) {
  return request(`${MAP_BASE}/reports/${query(params)}`, {
    ...options,
    errorMessage: 'Unable to load reports.',
  })
}

export async function createHazardReport(payload, options = {}) {
  return request(`${MAP_BASE}/reports/`, {
    ...options,
    method: 'POST',
    body: payload,
    errorMessage: 'Unable to submit the report.',
  })
}

export async function voteHazardReport(reportId, vote, options = {}) {
  // Vote on a report: vote is 'confirm' or 'dismiss'
  return request(`${MAP_BASE}/reports/${encodeURIComponent(reportId)}/vote/`, {
    ...options,
    method: 'POST',
    body: { value: vote === 'confirm' ? 'confirm' : 'dismiss' },
    errorMessage: 'Unable to vote on the report.',
  })
}

/* Content Flags (places, reviews) - moderated by experts/trusted users */

export async function listFlags(params = {}, options = {}) {
  return request(`${MAP_BASE}/flags/${query(params)}`, { ...options, errorMessage: 'Unable to load flags.' })
}

export async function createFlag(payload, options = {}) {
  return request(`${MAP_BASE}/flags/`, {
    ...options,
    method: 'POST',
    body: payload,
    errorMessage: 'Unable to submit the flag.',
  })
}

// Note: Flag moderation requires trusted user status. No direct voting endpoint.

/* Moderation (Superadmin) */

export async function moderatePlace(id, action, options = {}) {
  return request(`${MAP_BASE}/places/${encodeURIComponent(id)}/moderate/`, { ...options, method: 'POST', body: { action }, errorMessage: 'Unable to moderate place.' })
}

export async function moderateProposal(id, action, options = {}) {
  return request(`${MAP_BASE}/proposals/${encodeURIComponent(id)}/moderate/`, { ...options, method: 'POST', body: { action }, errorMessage: 'Unable to moderate proposal.' })
}

export async function moderateFlag(id, action, options = {}) {
  return request(`${MAP_BASE}/flags/${encodeURIComponent(id)}/vote/`, { ...options, method: 'POST', body: { action }, errorMessage: 'Unable to moderate flag.' })
}

/* User Trust */

export async function fetchUserTrust(options = {}) {
  return request(`${MAP_BASE}/trust/`, { ...options, errorMessage: 'Unable to load trust info.' })
}

export async function fetchUserTrustDetail(userId, options = {}) {
  return request(`${MAP_BASE}/trust/${encodeURIComponent(userId)}/`, { ...options, errorMessage: 'Unable to load trust info.' })
}

export async function listAllUserTrust(params = {}, options = {}) {
  return request(`${MAP_BASE}/trust/${query(params)}`, { ...options, errorMessage: 'Unable to load trust list.' })
}

/* Review Moderation */

export async function moderateReview(reviewId, action, options = {}) {
  // action: 'hide' or 'restore'
  return request(`${MAP_BASE}/reviews/${encodeURIComponent(reviewId)}/moderate/`, {
    ...options,
    method: 'POST',
    body: { action },
    errorMessage: 'Unable to moderate review.',
  })
}

/**
 * List all reviews for moderation (pending/hidden).
 * Uses the ReviewViewSet at /api/v1/map/reviews/ which returns all reviews.
 */
export async function listReviewsForModeration(params = {}, options = {}) {
  return request(`${MAP_BASE}/reviews/${query(params)}`, {
    ...options,
    errorMessage: 'Unable to load reviews for moderation.',
  })
}