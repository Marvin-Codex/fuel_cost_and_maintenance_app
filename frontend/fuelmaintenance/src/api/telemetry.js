import { authenticatedFetch } from './auth'

async function request(path, options = {}) {
  let response
  try {
    response = await authenticatedFetch(path, options)
  } catch (error) {
    throw error instanceof Error
      ? error
      : new Error('Cannot reach the telemetry service.')
  }
  const data = response.status === 204
    ? null
    : await response.json().catch(() => null)
  if (!response.ok) {
    const detail = data?.detail
      ?? Object.values(data ?? {}).flat(Infinity).find((value) => typeof value === 'string')
    throw new Error(detail || `Telemetry request failed (${response.status}).`)
  }
  return data
}

function vehicleQuery(vehicleId) {
  return `?${new URLSearchParams({ vehicle: String(vehicleId) })}`
}

export function getLatestTelemetry(vehicleId) {
  return request(`/api/v1/telemetry/latest/${vehicleQuery(vehicleId)}`)
}

export function getTelemetryHistory(vehicleId, periodSeconds) {
  const until = new Date()
  const since = new Date(until.getTime() - periodSeconds * 1000)
  const query = new URLSearchParams({
    vehicle: String(vehicleId),
    since: since.toISOString(),
    until: until.toISOString(),
    limit: '500',
  })
  return request(`/api/v1/telemetry/history/?${query}`)
}

export function listTelemetryDevices(vehicleId) {
  return request(`/api/v1/telemetry/devices/${vehicleQuery(vehicleId)}`)
}

export function registerTelemetryDevice({ vehicle, name }) {
  return request('/api/v1/telemetry/devices/', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ vehicle, name }),
  })
}

export function revokeTelemetryDevice(deviceId) {
  return request(`/api/v1/telemetry/devices/${encodeURIComponent(deviceId)}/revoke/`, {
    method: 'POST',
  })
}