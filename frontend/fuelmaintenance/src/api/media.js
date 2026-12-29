import { authenticatedFetch } from './auth'

const BASE = '/api/v1/media/'

async function readJson(response) {
  try { return await response.json() } catch { return null }
}

/** Pictures anyone may see for a place or report (plus your own pending ones). */
export async function listPictures(purpose, targetId, signal) {
  const params = new URLSearchParams({ purpose, target_id: targetId })
  const response = await authenticatedFetch(`${BASE}?${params}`, { signal })
  if (!response.ok) throw new Error('Unable to load pictures.')
  return (await readJson(response)) ?? []
}

export async function uploadPicture(purpose, targetId, file) {
  const body = new FormData()
  body.append('file', file)
  body.append('purpose', purpose)
  body.append('target_id', targetId)
  const response = await authenticatedFetch(BASE, { method: 'POST', body })
  const data = await readJson(response)
  if (!response.ok) throw new Error(data?.detail || 'Unable to upload that picture.')
  return data
}

export async function deletePicture(id) {
  const response = await authenticatedFetch(`${BASE}${id}/`, { method: 'DELETE' })
  if (!response.ok) throw new Error('Unable to delete that picture.')
}
