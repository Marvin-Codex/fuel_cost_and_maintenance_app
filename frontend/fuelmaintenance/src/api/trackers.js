// GPS tracker API client. Rights are enforced by the server; the UI only hides what a role cannot do.
import { request } from './map'

export const listTrackers = (signal) => request('/trackers/', { signal })
export const fleetPositions = (signal) => request('/trackers/fleet/', { signal })
export const registerTracker = (body) => request('/trackers/', { method: 'POST', body })
export const updateTracker = (id, body) => request(`/trackers/${id}/`, { method: 'PATCH', body })
export const revokeTracker = (id) => request(`/trackers/${id}/revoke/`, { method: 'POST' })
export const trackerHistory = (vehicle, from, to, signal) =>
  request('/trackers/history/', { params: { vehicle, from, to }, signal })
