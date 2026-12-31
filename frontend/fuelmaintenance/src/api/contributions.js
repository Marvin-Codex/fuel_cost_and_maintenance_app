// What I added (with its media attached) and, for moderators, the submissions waiting for a decision.
import { request } from './map'

export const myContributions = (signal) => request('/contributions/', { signal })
export const listSubmissions = (signal, params) => request('/contributions/submissions/', { signal, params })
export const reviewSubmission = (body) => request('/contributions/review/', { method: 'POST', body })
export const itemDetail = (type, id, signal) => request(`/contributions/${type}/${id}/`, { signal })
export const editOwn = (type, id, body) => request(`/contributions/${type}/${id}/`, { method: 'PATCH', body })
export const deleteOwn = (type, id) => request(`/contributions/${type}/${id}/`, { method: 'DELETE' })
export const deleteOwnMedia = (id) => request(`/media/${id}/`, { method: 'DELETE' })
export const switchOwn = (type, id, action) => request(`/contributions/${type}/${id}/${action}/`, { method: 'POST' })
