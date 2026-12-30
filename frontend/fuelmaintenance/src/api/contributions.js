// What I added (with its media attached) and, for moderators, the submissions waiting for a decision.
import { request } from './map'

export const myContributions = (signal) => request('/contributions/', { signal })
export const listSubmissions = (signal, params) => request('/contributions/submissions/', { signal, params })
export const reviewSubmission = (body) => request('/contributions/review/', { method: 'POST', body })
