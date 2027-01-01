// Staff console for clients. The server only ever returns clients (never staff or admins).
import { request } from './map'

export const listClients = (signal, params) => request('/auth/staff/clients/', { signal, params })
export const getClient = (id) => request(`/auth/staff/clients/${id}/`)
export const suspendClient = (id, body) => request(`/auth/staff/clients/${id}/suspension/`, { method: 'POST', body })
export const resetClientPassword = (id) => request(`/auth/staff/clients/${id}/password/`, { method: 'POST', body: {} })
export const liftClient = (id) => request(`/auth/staff/clients/${id}/suspension/`, { method: 'DELETE' })
