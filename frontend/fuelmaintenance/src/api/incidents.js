// Incident history and hotspot statistics (staff / superadmin only; the server enforces it).
import { authenticatedFetch } from './auth'

export const PERIODS = [
  ['week', 'Past week'],
  ['month', 'Past month'],
  ['3months', '3 months'],
  ['6months', '6 months'],
  ['year', 'Past year'],
  ['all', 'All time'],
]

export async function fetchIncidentStats({ period = 'month', kinds = [], statuses = [] } = {}) {
  const params = new URLSearchParams({ period })
  if (kinds.length) params.set('kind', kinds.join(','))
  if (statuses.length) params.set('status', statuses.join(','))
  const response = await authenticatedFetch(`/api/v1/incident-stats/?${params}`)
  if (!response.ok) throw new Error(response.status === 403 ? 'Only staff can view incident history.' : 'Unable to load incident history.')
  return response.json()
}
