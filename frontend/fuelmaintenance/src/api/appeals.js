// Appeals against hidden content. The server only lets authors appeal their own items.
import { request } from './map'

export const createAppeal = (target_type, target_id, message) => request('/appeals/', { method: 'POST', body: { target_type, target_id, message } })
export const myAppeals = (signal) => request('/appeals/', { signal })
export const listAppealQueue = (signal, params) => request('/appeals/queue/', { signal, params })
export const decideAppeal = (id, decision, response) => request(`/appeals/${id}/decide/`, { method: 'POST', body: { decision, response } })
