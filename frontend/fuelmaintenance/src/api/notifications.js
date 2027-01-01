// In-app inbox. Everything here is scoped to the signed-in user by the server.
import { authenticatedFetch } from './auth'

async function json(response, fallback) {
  if (!response.ok) throw new Error(fallback)
  return response.status === 204 ? null : response.json()
}

export async function fetchNotifications({ limit = 30 } = {}) {
  return json(await authenticatedFetch(`/api/v1/notifications/?limit=${limit}`), 'Unable to load notifications.')
}

export async function markRead(ids) {
  const body = ids === 'all' ? { all: true } : { ids }
  return json(await authenticatedFetch('/api/v1/notifications/read/', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  }), 'Unable to update notifications.')
}

export async function removeNotification(id) {
  return json(await authenticatedFetch(`/api/v1/notifications/${id}/`, { method: 'DELETE' }), 'Unable to remove it.')
}

// Where a notification's `data.screen` should open in the dashboard.
export const SCREEN_TAB = { billing: 'billing', maintenance: 'services', map: 'map', appeals: 'map-moderation', contributions: 'contributions', inbox: 'inbox', moderation: 'map-moderation', inquiries: 'inquiries' }

export const announce = async (fields) => json(await authenticatedFetch('/api/v1/notifications/announcements/', {
  method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(fields),
}), 'Unable to send the announcement.')

// Kinds a person may switch off (billing and appeal answers always arrive).
export const MUTABLE_KINDS = [
  ['welcome', 'Welcome messages'], ['plan', 'Plan expiry notices'], ['reminder', 'Maintenance reminders'],
  ['moderation', 'Community moderation notices'], ['system', 'Announcements'],
]
