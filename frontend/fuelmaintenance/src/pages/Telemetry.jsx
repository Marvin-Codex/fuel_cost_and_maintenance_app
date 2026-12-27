import { useEffect, useState } from 'react'
import './Telemetry.css'
import { UpgradeNotice } from '../components/ui/UpgradePrompt'
import {
  getLatestTelemetry,
  getTelemetryHistory,
  listTelemetryDevices,
  registerTelemetryDevice,
  revokeTelemetryDevice,
} from '../api/telemetry'

const HISTORY_PERIODS = [
  { value: 3600, label: 'Last hour' },
  { value: 86400, label: 'Last 24 hours' },
  { value: 604800, label: 'Last 7 days' },
]

function formatTime(value) {
  if (!value) return 'Not received yet'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return 'Time unavailable'
  return new Intl.DateTimeFormat(undefined, {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(date)
}

function formatValue(value) {
  return new Intl.NumberFormat(undefined, { maximumFractionDigits: 2 }).format(value)
}

function vehicleName(vehicle) {
  return vehicle?.name
    || [vehicle?.make, vehicle?.model].filter(Boolean).join(' ')
    || vehicle?.license_plate
    || 'No vehicle selected'
}

export default function Telemetry({ onBack, vehicle, access }) {
  const vehicleId = vehicle?.id
  const [snapshot, setSnapshot] = useState(null)
  const [historyState, setHistoryState] = useState(null)
  const [devicesState, setDevicesState] = useState(null)
  const [period, setPeriod] = useState(HISTORY_PERIODS[0].value)
  const [refreshKey, setRefreshKey] = useState(0)
  const [loading, setLoading] = useState(true)
  const [historyLoading, setHistoryLoading] = useState(true)
  const [error, setError] = useState(null)
  const [historyError, setHistoryError] = useState(null)
  const [pairingOpen, setPairingOpen] = useState(false)
  const [deviceName, setDeviceName] = useState('Vehicle gateway')
  const [pairing, setPairing] = useState(false)
  const [pairingError, setPairingError] = useState(null)
  const [newToken, setNewToken] = useState(null)
  const [copied, setCopied] = useState(false)
  const [revokingId, setRevokingId] = useState(null)

  useEffect(() => {
    if (!vehicleId) return undefined
    let active = true
    let inFlight = false
    const load = async () => {
      if (inFlight) return
      inFlight = true
      try {
        const [latestResult, deviceResult] = await Promise.all([
          getLatestTelemetry(vehicleId),
          listTelemetryDevices(vehicleId),
        ])
        if (!active) return
        setSnapshot({ vehicleId, data: latestResult })
        setDevicesState({ vehicleId, data: deviceResult })
        setError(null)
      } catch (loadError) {
        if (active) setError(loadError.message)
      } finally {
        inFlight = false
        if (active) setLoading(false)
      }
    }
    load()
    const intervalId = window.setInterval(load, 5000)
    return () => {
      active = false
      window.clearInterval(intervalId)
    }
  }, [vehicleId, refreshKey])

  useEffect(() => {
    if (!vehicleId) return undefined
    let active = true
    getTelemetryHistory(vehicleId, period)
      .then((result) => {
        if (active) {
          setHistoryState({ vehicleId, period, data: result.results ?? [] })
          setHistoryError(null)
        }
      })
      .catch((loadError) => {
        if (active) setHistoryError(loadError.message)
      })
      .finally(() => {
        if (active) setHistoryLoading(false)
      })
    return () => { active = false }
  }, [vehicleId, period, refreshKey])

  async function handleRegister(event) {
    event.preventDefault()
    if (!vehicleId) return
    setPairing(true)
    setPairingError(null)
    try {
      const result = await registerTelemetryDevice({
        vehicle: vehicleId,
        name: deviceName.trim(),
      })
      setNewToken(result.token)
      setCopied(false)
      setPairingOpen(false)
      setRefreshKey((key) => key + 1)
    } catch (registerError) {
      setPairingError(registerError.message)
    } finally {
      setPairing(false)
    }
  }

  async function handleRevoke(deviceId) {
    setRevokingId(deviceId)
    try {
      await revokeTelemetryDevice(deviceId)
      setNewToken(null)
      setRefreshKey((key) => key + 1)
    } catch (revokeError) {
      setError(revokeError.message)
    } finally {
      setRevokingId(null)
    }
  }

  async function copyToken() {
    try {
      await navigator.clipboard.writeText(newToken)
      setCopied(true)
    } catch {
      setCopied(false)
    }
  }

  const latest = snapshot && snapshot.vehicleId === vehicleId ? snapshot.data : null
  const history = historyState && historyState.vehicleId === vehicleId
    && historyState.period === period
    ? historyState.data
    : []
  const devices = devicesState && devicesState.vehicleId === vehicleId ? devicesState.data : []
  const connectionStatus = latest?.connection_status ?? 'not_paired'
  const activeDevices = devices.filter((device) => !device.revoked_at)
  const readings = latest?.readings ?? []

  return (
    <section className="telemetry-view" aria-labelledby="telemetry-title">
      <div className="telemetry-view-heading">
        <button className="telemetry-back" type="button" onClick={onBack} aria-label="Back to dashboard" title="Back to dashboard">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="m15 18-6-6 6-6M9 12h12" />
          </svg>
        </button>
        <div>
          <p className="telemetry-eyebrow">VEHICLE MONITORING</p>
          <h2 id="telemetry-title">Live telemetry</h2>
          <p className="telemetry-vehicle">{vehicleName(vehicle)}</p>
        </div>
      </div>

      {!vehicleId ? (
        <section className="telemetry-section">
          <p className="telemetry-empty">Select a vehicle to view its telemetry.</p>
        </section>
      ) : (
        <>
          <div className={`telemetry-connection ${connectionStatus}`} role="status" aria-live="polite">
            <span className="connection-dot" />
            <div>
              <strong>{connectionStatus === 'online'
                ? 'Gateway connected'
                : connectionStatus === 'awaiting_data'
                  ? 'Gateway registered'
                : connectionStatus === 'disconnected'
                  ? 'Gateway offline'
                  : 'No gateway paired'}</strong>
              <p>{latest?.device?.last_seen_at
                ? `Last contact ${formatTime(latest.device.last_seen_at)}`
                : 'No device contact has been received.'}</p>
            </div>
            <span className="connection-badge">{connectionStatus.replace('_', ' ').toUpperCase()}</span>
          </div>

          {error && <p className="telemetry-error" role="alert">{error}</p>}

          <section className="telemetry-section" aria-labelledby="live-readings-title">
            <div className="telemetry-section-heading">
              <div>
                <p className="telemetry-eyebrow">RECEIVED FROM VEHICLE</p>
                <h3 id="live-readings-title">Latest readings</h3>
              </div>
              <button className="compare-button" type="button" onClick={() => setRefreshKey((key) => key + 1)} disabled={loading}>
                {loading ? 'Updating…' : 'Refresh'}
              </button>
            </div>
            {readings.length ? (
              <div className="reading-grid">
                {readings.map((reading) => {
                  return (
                    <article className="reading-card" key={reading.code}>
                      <span>{reading.label}</span>
                      <strong>{formatValue(reading.value)}<small>{reading.unit}</small></strong>
                      <p>{reading.stale ? 'Stale · ' : ''}{formatTime(reading.observed_at)}</p>
                    </article>
                  )
                })}
              </div>
            ) : (
              <p className="telemetry-empty">
                {loading ? 'Checking for received signals…' : 'No vehicle readings have been received yet.'}
              </p>
            )}
          </section>

          <section className="telemetry-section" aria-labelledby="history-title">
            <div className="telemetry-section-heading">
              <div>
                <p className="telemetry-eyebrow">STORED DEVICE SAMPLES</p>
                <h3 id="history-title">Reading history</h3>
              </div>
              <label className="telemetry-period">
                <span>Period</span>
                <select value={period} onChange={(event) => { setHistoryLoading(true); setPeriod(Number(event.target.value)) }}>
                  {HISTORY_PERIODS.map((option) => (
                    <option key={option.value} value={option.value}>{option.label}</option>
                  ))}
                </select>
              </label>
            </div>
            {historyError && <p className="telemetry-error" role="alert">{historyError}</p>}
            {historyLoading && !history.length ? (
              <p className="telemetry-empty">Loading recorded samples…</p>
            ) : history.length ? (
              <div className="telemetry-history" role="table" aria-label="Telemetry reading history">
                {history.map((reading) => (
                  <div className="telemetry-history-row" role="row" key={reading.event_id}>
                    <span role="cell">{formatTime(reading.observed_at)}</span>
                    <strong role="cell">{reading.label}</strong>
                    <span role="cell">{formatValue(reading.value)} {reading.unit}</span>
                  </div>
                ))}
              </div>
            ) : (
              <p className="telemetry-empty">No stored samples in this period.</p>
            )}
          </section>

          <section className="telemetry-section" aria-labelledby="signals-title">
            <div className="telemetry-section-heading">
              <div>
                <p className="telemetry-eyebrow">INGESTION CONTRACT</p>
                <h3 id="signals-title">Supported signals</h3>
              </div>
            </div>
            <div className="telemetry-signal-list">
              {(latest?.supported_signals ?? []).map((signal) => (
                <div className="telemetry-history-row" key={signal.code}>
                  <strong>{signal.label}</strong>
                  <code>{signal.code} · PID {signal.pid}</code>
                  <span>{signal.unit}</span>
                </div>
              ))}
            </div>
            <p className="telemetry-empty">Only measurements received from a paired gateway are displayed. Unsupported vehicle signals remain unavailable rather than being estimated.</p>
          </section>

          {!access?.can('telemetry.manage') && <UpgradeNotice title="Connecting an OBD gateway is part of a paid package" />}
          {access?.can('telemetry.manage') && (
            <section className="telemetry-section" aria-labelledby="gateway-title">
              <div className="telemetry-section-heading">
                <div>
                  <p className="telemetry-eyebrow">DEVICE ACCESS</p>
                  <h3 id="gateway-title">Vehicle gateways</h3>
                </div>
                {!pairingOpen && (
                  <button className="compare-button" type="button" onClick={() => { setPairingOpen(true); setPairingError(null) }}>
                    Register gateway
                  </button>
                )}
              </div>
              {pairingOpen && (
                <form className="telemetry-pair-form" onSubmit={handleRegister}>
                  <label>
                    Gateway name
                    <input value={deviceName} maxLength={100} onChange={(event) => setDeviceName(event.target.value)} required />
                  </label>
                  {pairingError && <p className="telemetry-error" role="alert">{pairingError}</p>}
                  <div className="telemetry-actions">
                    <button className="compare-button" type="button" onClick={() => setPairingOpen(false)}>Cancel</button>
                    <button className="compare-button" type="submit" disabled={pairing || !deviceName.trim()}>
                      {pairing ? 'Registering…' : 'Create device credential'}
                    </button>
                  </div>
                </form>
              )}
              {newToken && (
                <div className="telemetry-token" role="status">
                  <strong>Copy this device credential now</strong>
                  <p>It is shown once and cannot be recovered. Revoke the device and register a replacement if it is lost.</p>
                  <code>{newToken}</code>
                  <button className="compare-button" type="button" onClick={copyToken}>
                    {copied ? 'Copied' : 'Copy credential'}
                  </button>
                  <p>Send readings to <code>POST /api/v1/telemetry/ingest/</code> using the <code>Telemetry</code> authorization scheme. Each measurement needs a unique event ID, a supported signal code, its measured value, and the observation timestamp. Reuse an event ID when retrying a batch.</p>
                </div>
              )}
              {activeDevices.map((device) => (
                <div className="telemetry-device-row" key={device.id}>
                  <div>
                    <strong>{device.name}</strong>
                    <p>Last contact: {formatTime(device.last_seen_at)}</p>
                  </div>
                  <button className="compare-button" type="button" disabled={revokingId === device.id} onClick={() => handleRevoke(device.id)}>
                    {revokingId === device.id ? 'Revoking…' : 'Revoke'}
                  </button>
                </div>
              ))}
            </section>
          )}
        </>
      )}
    </section>
  )
}
