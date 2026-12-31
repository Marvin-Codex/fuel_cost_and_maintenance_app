import { distanceUnit, distanceValue, fmtDistance, inputNumber, toKm, useUnits } from '../utils/units'
import { useEffect, useMemo, useState } from 'react'
import {
  completeMaintenanceReminder,
  createMaintenanceRecord,
  createMaintenanceReminder,
  deleteMaintenanceRecord,
  updateMaintenanceRecord,
  deleteMaintenanceReminder,
  dismissMaintenanceReminder,
  fetchMaintenanceSummary,
  listMaintenanceRecords,
  listMaintenanceReminders,
} from '../api/resources'
import DetailsDialog from '../components/DetailsDialog'
import './Services.css'

function formatCost(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  return `UGX ${Math.round(number).toLocaleString('en-UG')}`
}

function formatKm(value) {
  const number = Number(value)
  if (!Number.isFinite(number)) return '—'
  return fmtDistance(number)
}

function formatDate(value) {
  if (!value) return '—'
  const date = new Date(`${String(value).slice(0, 10)}T00:00:00`)
  if (Number.isNaN(date.getTime())) return String(value)
  return date.toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })
}

function todayIso() {
  return new Date().toISOString().slice(0, 10)
}

const NOTIFIED_KEY = 'fuelmaintenance.notifiedReminders'

function readNotified() {
  try { return JSON.parse(window.localStorage.getItem(NOTIFIED_KEY) || '{}') } catch { return {} }
}

function writeNotified(value) {
  try { window.localStorage.setItem(NOTIFIED_KEY, JSON.stringify(value)) } catch { /* optional */ }
}

function notificationsAvailable() {
  return typeof window !== 'undefined' && 'Notification' in window
}

function repeatLabel(reminder) {
  const parts = []
  if (reminder.repeat_every_km) parts.push(fmtDistance(reminder.repeat_every_km))
  if (reminder.repeat_every_months) parts.push(`${reminder.repeat_every_months} month${reminder.repeat_every_months === 1 ? '' : 's'}`)
  return parts.length ? `Repeats every ${parts.join(' or ')}` : ''
}

function reminderUrgency(reminder) {
  const status = reminder.computed_status || reminder.status
  if (status === 'overdue') return 0
  if (status === 'due_soon') return 1
  return 2
}

function reminderDetail(reminder) {
  const parts = []
  if (reminder.km_remaining !== null && reminder.km_remaining !== undefined) {
    parts.push(reminder.km_remaining >= 0 ? `Due in ${formatKm(reminder.km_remaining)}` : `${formatKm(-reminder.km_remaining)} overdue`)
  }
  if (reminder.due_date) parts.push(`By ${formatDate(reminder.due_date)}`)
  const repeat = repeatLabel(reminder)
  if (repeat) parts.push(repeat)
  if (reminder.notes) parts.push(reminder.notes)
  return parts.join(' · ') || 'Scheduled maintenance'
}

const SERVICE_TYPES = ['Oil Change', 'Brake Inspection', 'Air Filter Replacement', 'Battery Service', 'Tyre Service', 'Timing Belt', 'Full Service']

/** Dropdown of common services; "Other…" reveals a box so the person can type their own. */
function ServiceTypeField({ name, value, onChange, label }) {
  const isOther = !SERVICE_TYPES.includes(value)
  const pick = (next) => onChange({ target: { name, value: next } })
  return (
    <>
      <label className={isOther ? '' : 'form-wide'}>
        {label}
        <select value={isOther ? '__other__' : value} onChange={(event) => pick(event.target.value === '__other__' ? '' : event.target.value)}>
          {SERVICE_TYPES.map((type) => <option key={type} value={type}>{type}</option>)}
          <option value="__other__">Other…</option>
        </select>
      </label>
      {isOther && (
        <label>
          Specify the service
          <input name={name} type="text" required maxLength={120} placeholder="e.g. Wheel alignment" value={value} onChange={onChange} />
        </label>
      )}
    </>
  )
}

export default function Services({ onBack, vehicle, access }) {
  useUnits()
  const vehicleId = vehicle?.rawId ?? vehicle?.id ?? null
  const [history, setHistory] = useState([])
  const [reminders, setReminders] = useState([])
  const [summary, setSummary] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [reloadKey, setReloadKey] = useState(0)
  const [isFormOpen, setIsFormOpen] = useState(false)
  const [saving, setSaving] = useState(false)
  const [completingId, setCompletingId] = useState(null)
  const [formError, setFormError] = useState(null)
  const [isReminderOpen, setIsReminderOpen] = useState(false)
  const [savingReminder, setSavingReminder] = useState(false)
  const [reminderForm, setReminderForm] = useState({
    service_type: 'Oil Change', due_odometer_km: '', due_date: '', repeat_every_km: '', repeat_every_months: '', remind_before_km: '', remind_before_days: '', notes: '',
  })
  const [notifyState, setNotifyState] = useState(() => (notificationsAvailable() ? Notification.permission : 'unsupported'))
  const [savedMessage, setSavedMessage] = useState('')
  const [form, setForm] = useState({
    service_type: 'Oil Change',
    service_date: todayIso(),
    odometer_km: '',
    cost: '',
    parts: '',
    technician: '',
    service_center: '',
    notes: '',
  })

  const canAdd = Boolean(access?.can('maintenance.add'))
  const canEdit = Boolean(access?.can('maintenance.edit'))
  const [editingId, setEditingId] = useState(null)
  const [detail, setDetail] = useState(null) // { kind: 'record' | 'reminder', item }
  const canDelete = Boolean(access?.can('maintenance.delete'))

  useEffect(() => {
    if (!vehicleId) {
      setHistory([])
      setReminders([])
      setSummary(null)
      setLoading(false)
      return undefined
    }
    let cancelled = false
    setLoading(true)
    setError(null)
    Promise.all([
      listMaintenanceRecords({ vehicle: vehicleId }),
      listMaintenanceReminders({ vehicle: vehicleId }),
      fetchMaintenanceSummary({ vehicle: vehicleId }),
    ])
      .then(([records, reminderRows, maintSummary]) => {
        if (cancelled) return
        setHistory(records)
        setReminders(reminderRows)
        setSummary(maintSummary)
        setForm((current) => ({ ...current, odometer_km: inputNumber(distanceValue(Number(records[0]?.odometer_km ?? vehicle?.odometer)), 0) }))
        setLoading(false)
      })
      .catch((err) => {
        if (cancelled) return
        setError(err.message)
        setLoading(false)
      })
    return () => { cancelled = true }
  }, [vehicleId, vehicle?.odometer, reloadKey])

  const openReminders = useMemo(
    () => reminders
      .filter((reminder) => {
        const status = reminder.computed_status || reminder.status
        return status !== 'completed' && status !== 'done'
      })
      .sort((a, b) => reminderUrgency(a) - reminderUrgency(b)),
    [reminders],
  )
  const nextReminder = openReminders[0] ?? null
  const overdueCount = openReminders.filter((reminder) => (reminder.computed_status || reminder.status) === 'overdue').length
  const dueSoonCount = openReminders.filter((reminder) => (reminder.computed_status || reminder.status) === 'due_soon').length
  const healthScore = Math.max(0, Math.min(100, 100 - overdueCount * 25 - dueSoonCount * 10))
  const healthTone = overdueCount ? 'attention' : dueSoonCount ? 'watch' : 'good'

  // Browser notification for a reminder that has become due or overdue (once per reminder and status).
  useEffect(() => {
    if (notifyState !== 'granted' || !notificationsAvailable()) return
    const seen = readNotified()
    let changed = false
    openReminders.forEach((reminder) => {
      const status = reminder.computed_status || reminder.status
      if (status !== 'overdue' && status !== 'due_soon') return
      if (seen[reminder.id] === status) return
      seen[reminder.id] = status
      changed = true
      try {
        new Notification(`${reminder.service_type || 'Service'} ${status === 'overdue' ? 'is overdue' : 'is due soon'}`, {
          body: reminderDetail(reminder),
          tag: `reminder-${reminder.id}`,
        })
      } catch { /* notifications can be blocked by the browser */ }
    })
    if (changed) writeNotified(seen)
  }, [openReminders, notifyState])

  async function enableNotifications() {
    if (!notificationsAvailable()) return
    const result = await Notification.requestPermission()
    setNotifyState(result)
  }

  function updateReminderForm(event) {
    setReminderForm((current) => ({ ...current, [event.target.name]: event.target.value }))
  }

  async function saveReminder(event) {
    event.preventDefault()
    setFormError(null)
    if (!vehicleId) {
      setFormError('Select a vehicle first.')
      return
    }
    if (!reminderForm.due_odometer_km && !reminderForm.due_date) {
      setFormError('Set a due odometer reading, a due date, or both.')
      return
    }
    const payload = { vehicle: vehicleId, service_type: reminderForm.service_type.trim() }
    if (reminderForm.due_odometer_km) payload.due_odometer_km = Math.round(toKm(Number(reminderForm.due_odometer_km)))
    if (reminderForm.due_date) payload.due_date = reminderForm.due_date
    if (reminderForm.repeat_every_km) payload.repeat_every_km = Math.round(toKm(Number(reminderForm.repeat_every_km)))
    if (reminderForm.repeat_every_months) payload.repeat_every_months = Number(reminderForm.repeat_every_months)
    if (reminderForm.remind_before_km !== '') payload.remind_before_km = Math.round(toKm(Number(reminderForm.remind_before_km)))
    if (reminderForm.remind_before_days !== '') payload.remind_before_days = Number(reminderForm.remind_before_days)
    if (reminderForm.notes.trim()) payload.notes = reminderForm.notes.trim()
    setSavingReminder(true)
    try {
      const created = await createMaintenanceReminder(payload)
      setReminders((current) => [created, ...current])
      setSavedMessage(`Reminder for ${payload.service_type} added.`)
      setReminderForm({ service_type: 'Oil Change', due_odometer_km: '', due_date: '', repeat_every_km: '', repeat_every_months: '', remind_before_km: '', remind_before_days: '', notes: '' })
      setIsReminderOpen(false)
    } catch (err) {
      setFormError(err.message)
    } finally {
      setSavingReminder(false)
    }
  }

  async function removeReminder(reminder) {
    if (!window.confirm(`Delete the ${reminder.service_type || 'service'} reminder? This cannot be undone.`)) return
    setFormError(null)
    setCompletingId(reminder.id)
    try {
      await deleteMaintenanceReminder(reminder.id)
      setReminders((current) => current.filter((item) => item.id !== reminder.id))
      setSavedMessage(`${reminder.service_type || 'Reminder'} deleted.`)
    } catch (err) {
      setFormError(err.message)
    } finally {
      setCompletingId(null)
    }
  }

  async function dismissReminder(reminder) {
    setFormError(null)
    setCompletingId(reminder.id)
    try {
      await dismissMaintenanceReminder(reminder.id)
      setReminders((current) => current.filter((item) => item.id !== reminder.id))
      setSavedMessage(`${reminder.service_type || 'Reminder'} dismissed.`)
    } catch (err) {
      setFormError(err.message)
    } finally {
      setCompletingId(null)
    }
  }

  function updateForm(event) {
    setForm((current) => ({ ...current, [event.target.name]: event.target.value }))
  }

  async function reload() {
    const [records, reminderRows, maintSummary] = await Promise.all([
      listMaintenanceRecords({ vehicle: vehicleId }),
      listMaintenanceReminders({ vehicle: vehicleId }),
      fetchMaintenanceSummary({ vehicle: vehicleId }),
    ])
    setHistory(records)
    setReminders(reminderRows)
    setSummary(maintSummary)
  }

  function startEdit(record) {
    setEditingId(record.id)
    setForm({
      service_type: record.service_type || '',
      service_date: String(record.service_date || todayIso()).slice(0, 10),
      odometer_km: record.odometer_km == null ? '' : inputNumber(distanceValue(Number(record.odometer_km)), 0),
      cost: record.cost == null ? '' : String(Number(record.cost)),
      parts: Array.isArray(record.parts_replaced) ? record.parts_replaced.join(', ') : '',
      technician: record.technician || '',
      service_center: record.service_center || '',
      notes: record.notes || '',
    })
    setSavedMessage('')
    setFormError(null)
    setIsFormOpen(true)
  }

  async function removeService(record) {
    if (!window.confirm(`Delete the ${record.service_type || 'service'} record? This cannot be undone.`)) return
    setFormError(null)
    try {
      await deleteMaintenanceRecord(record.id)
      setHistory((current) => current.filter((item) => item.id !== record.id))
      setSavedMessage(`${record.service_type || 'Service'} record deleted.`)
      reload().catch(() => {})
    } catch (err) {
      setFormError(err.message)
    }
  }

  async function saveService(event) {
    event.preventDefault()
    setFormError(null)
    if (!vehicleId) {
      setFormError('Select a vehicle before logging a service.')
      return
    }
    const payload = {
      vehicle: vehicleId,
      service_type: form.service_type,
      service_date: form.service_date,
      odometer_km: Math.round(toKm(Number(form.odometer_km))),
      cost: Number(form.cost),
    }
    const parts = form.parts.split(',').map((part) => part.trim()).filter(Boolean)
    if (parts.length) payload.parts_replaced = parts
    payload.technician = form.technician.trim()
    payload.service_center = form.service_center.trim()
    if (form.notes.trim()) payload.notes = form.notes.trim()
    setSaving(true)
    try {
      const wasEditing = editingId
      const saved = wasEditing
        ? await updateMaintenanceRecord(wasEditing, payload)
        : await createMaintenanceRecord(payload)
      // Show it straight away; the lists are refreshed in the background (a service can also
      // complete or roll forward a reminder, so those are re-read too).
      setHistory((current) => (wasEditing
        ? current.map((item) => (item.id === saved.id ? saved : item))
        : [saved, ...current.filter((item) => item.id !== saved.id)]))
      setSavedMessage(wasEditing
        ? `${form.service_type} updated.`
        : `${form.service_type} on ${formatDate(form.service_date)} recorded.`)
      setForm((current) => ({ ...current, cost: '', parts: '', notes: '' }))
      setEditingId(null)
      setIsFormOpen(false)
      reload().catch(() => { /* the optimistic row stays; a refresh will correct it */ })
    } catch (err) {
      setFormError(err.message)
    } finally {
      setSaving(false)
    }
  }

  async function markComplete(reminder) {
    setFormError(null)
    setCompletingId(reminder.id)
    try {
      await completeMaintenanceReminder(reminder.id)
      await reload()
      setSavedMessage(`${reminder.service_type || 'Reminder'} marked complete.`)
    } catch (err) {
      setFormError(err.message)
    } finally {
      setCompletingId(null)
    }
  }

  return (
    <section className="services-view" aria-labelledby="services-title">
      <header className="services-heading">
        <button className="services-back" type="button" onClick={onBack} aria-label="Back to dashboard" title="Back to dashboard">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="m15 18-6-6 6-6M9 12h12" />
          </svg>
        </button>
        <div>
          <p className="services-eyebrow">VEHICLE MAINTENANCE</p>
          <h2 id="services-title">Services</h2>
          <p className="services-vehicle">{vehicle ? `${vehicle.make} ${vehicle.model} · ${vehicle.registration}` : 'Select a vehicle to see service data'}</p>
        </div>
        <span className="services-system-status"><i className={healthTone} /> {loading ? 'LOADING' : `${openReminders.length} OPEN`}</span>
      </header>

      {error && (
        <p className="services-demo-note" role="alert">
          {error} <button type="button" onClick={() => setReloadKey((key) => key + 1)}>Retry</button>
        </p>
      )}
      {savedMessage && <p className="service-saved-message" role="status">{savedMessage}</p>}
      {formError && <p className="services-demo-note" role="alert">{formError}</p>}

      <section className="services-panel service-health-panel" aria-labelledby="service-health-title">
        <div className="services-panel-heading">
          <div>
            <p className="services-eyebrow">SERVICE HEALTH</p>
            <h3 id="service-health-title">Vehicle maintenance</h3>
          </div>
          <span className="health-score">{loading ? '—' : healthScore}<span>%</span></span>
        </div>
        <div className="health-score-caption">
          <span className={`health-indicator ${healthTone}`} /> {overdueCount ? `${overdueCount} OVERDUE` : dueSoonCount ? 'DUE SOON' : 'GOOD'}
          <span>Based on your open reminders</span>
        </div>
        <div className="service-health-meter" role="meter" aria-label="Vehicle service health" aria-valuemin="0" aria-valuemax="100" aria-valuenow={healthScore}>
          <span style={{ width: `${loading ? 0 : healthScore}%` }} />
        </div>
      </section>

      <div className="service-summary-grid">
        <article className="services-panel service-summary-card">
          <p className="services-eyebrow">NEXT SERVICE</p>
          {loading ? (
            <strong>…</strong>
          ) : nextReminder ? (
            <>
              <strong>{nextReminder.km_remaining !== null && nextReminder.km_remaining !== undefined
                ? `${fmtDistance(Math.abs(nextReminder.km_remaining))}${nextReminder.km_remaining >= 0 ? '' : ' over'}`
                : nextReminder.due_date ? formatDate(nextReminder.due_date) : 'Due soon'}</strong>
              <p>{nextReminder.service_type || 'Service reminder'}</p>
              <span className="summary-date">{reminderDetail(nextReminder)}</span>
            </>
          ) : (
            <>
              <strong>None</strong>
              <p>No open reminders for this vehicle.</p>
              <span className="summary-date">Add a reminder below, or log a service.</span>
            </>
          )}
        </article>
        <article className="services-panel service-summary-card cost-summary">
          <p className="services-eyebrow">SERVICE COST · THIS MONTH</p>
          <strong>{summary ? formatCost(summary.this_month_cost) : '—'}</strong>
          <p>{summary ? `${formatCost(summary.this_year_cost)} this year` : 'Loading…'}</p>
          <span className="summary-date">{summary && summary.average_cost ? `Average service · ${formatCost(summary.average_cost)}` : 'No services yet'}</span>
        </article>
      </div>

      <section className="services-panel" aria-labelledby="upcoming-services-title">
        <div className="services-panel-heading">
          <div>
            <p className="services-eyebrow">PLAN AHEAD</p>
            <h3 id="upcoming-services-title">Upcoming services</h3>
          </div>
          <span className="services-count">{openReminders.length} DUE</span>
        </div>
        {openReminders.length ? (
          <div className="upcoming-list">
            {openReminders.map((reminder) => (
              <article className="upcoming-row" key={reminder.id}>
                <span className="upcoming-icon" aria-hidden="true">◉</span>
                <div className="upcoming-copy">
                  <strong>{reminder.service_type || 'Service reminder'}</strong>
                  <small>{reminderDetail(reminder)}</small>
                </div>
                <span className={`upcoming-distance ${reminderUrgency(reminder) === 0 ? 'overdue' : ''}`}>
                  {(reminder.computed_status || reminder.status || 'open').replace('_', ' ')}
                  <small>{reminder.km_remaining !== null && reminder.km_remaining !== undefined ? `${formatKm(Math.abs(reminder.km_remaining))} ${reminder.km_remaining >= 0 ? 'left' : 'over'}` : reminder.due_date ? formatDate(reminder.due_date) : ''}</small>
                </span>
                <button className="services-complete-button" type="button" onClick={() => setDetail({ kind: 'reminder', item: reminder })}>VIEW</button>
                {canEdit && (
                  <button
                    className="services-complete-button"
                    type="button"
                    disabled={completingId === reminder.id}
                    onClick={() => markComplete(reminder)}
                  >
                    {completingId === reminder.id ? '…' : 'DONE'}
                  </button>
                )}
                {canEdit && (
                  <button
                    className="services-complete-button"
                    type="button"
                    disabled={completingId === reminder.id}
                    onClick={() => dismissReminder(reminder)}
                    title="Dismiss without doing the service"
                  >
                    SKIP
                  </button>
                )}
                {canDelete && (
                  <button
                    className="services-complete-button"
                    type="button"
                    disabled={completingId === reminder.id}
                    onClick={() => removeReminder(reminder)}
                    title="Delete this reminder"
                  >
                    DELETE
                  </button>
                )}
              </article>
            ))}
          </div>
        ) : (
          <p className="services-empty">Nothing due right now. Completed reminders disappear from this list.</p>
        )}
        {notifyState === 'default' && (
          <button className="add-service-button" type="button" onClick={enableNotifications}>
            <span aria-hidden="true">🔔</span> NOTIFY ME WHEN A SERVICE IS DUE
          </button>
        )}
        {notifyState === 'denied' && <p className="services-empty">Notifications are blocked in this browser. Allow them in the site settings to be alerted.</p>}
        {canAdd && (
          <>
            <button className="add-service-button" type="button" onClick={() => { setIsReminderOpen((open) => !open); setSavedMessage(''); setFormError(null) }}>
              <span aria-hidden="true">{isReminderOpen ? '−' : '+'}</span> {isReminderOpen ? 'CANCEL' : 'ADD REMINDER'}
            </button>
            {isReminderOpen && (
              <form className="add-service-form" onSubmit={saveReminder}>
                <div className="form-grid">
                  <ServiceTypeField name="service_type" label="Service" value={reminderForm.service_type} onChange={updateReminderForm} />
                  <label>
                    Due at odometer ({distanceUnit()})
                    <input name="due_odometer_km" type="number" min="0" step="1" placeholder="e.g. 50000" value={reminderForm.due_odometer_km} onChange={updateReminderForm} />
                  </label>
                  <label>
                    Or due on
                    <input name="due_date" type="date" min={todayIso()} value={reminderForm.due_date} onChange={updateReminderForm} />
                  </label>
                  <label>
                    Repeat every ({distanceUnit()})
                    <input name="repeat_every_km" type="number" min="0" step="1" placeholder="e.g. 5000" value={reminderForm.repeat_every_km} onChange={updateReminderForm} />
                  </label>
                  <label>
                    Repeat every (months)
                    <input name="repeat_every_months" type="number" min="0" max="120" step="1" placeholder="e.g. 6" value={reminderForm.repeat_every_months} onChange={updateReminderForm} />
                  </label>
                  <label>
                    Remind me before (km)
                    <input name="remind_before_km" type="number" min="0" step="1" placeholder="1000" value={reminderForm.remind_before_km} onChange={updateReminderForm} />
                  </label>
                  <label>
                    Remind me before (days)
                    <input name="remind_before_days" type="number" min="0" max="365" step="1" placeholder="7" value={reminderForm.remind_before_days} onChange={updateReminderForm} />
                  </label>
                  <label className="form-wide">
                    Notes
                    <input name="notes" type="text" maxLength={200} value={reminderForm.notes} onChange={updateReminderForm} />
                  </label>
                </div>
                <p className="services-empty">When you log this service, the next reminder is scheduled automatically from the repeat settings.</p>
                <button className="save-service-button" type="submit" disabled={savingReminder}>{savingReminder ? 'SAVING…' : 'SAVE REMINDER'}</button>
              </form>
            )}
          </>
        )}
      </section>

      <section className="services-panel" aria-labelledby="service-history-title">
        <div className="services-panel-heading service-history-heading">
          <div>
            <p className="services-eyebrow">YOUR MAINTENANCE LOG</p>
            <h3 id="service-history-title">Service history</h3>
          </div>
          <span className="component-caption">{history.length} record{history.length === 1 ? '' : 's'}</span>
        </div>
        {loading ? (
          <p className="services-empty">Loading service records…</p>
        ) : history.length ? (
          <div className="service-history-list">
            {history.map((record) => (
              <article className="service-history-row" key={record.id}>
                <span className="history-date">{formatDate(record.service_date)}</span>
                <div className="history-service">
                  <strong>{record.service_type || 'Service'}</strong>
                  <small>{fmtDistance(record.odometer_km)} · {Array.isArray(record.parts_replaced) && record.parts_replaced.length ? record.parts_replaced.join(', ') : 'No parts listed'}</small>
                  {(record.service_center || record.technician) && <small>{[record.service_center, record.technician].filter(Boolean).join(' · ')}</small>}
                  {record.notes && <small>{record.notes}</small>}
                </div>
                <strong className="history-cost">{formatCost(record.cost)}</strong>
                <span className="history-actions">
                  <button type="button" className="services-complete-button" onClick={() => setDetail({ kind: 'record', item: record })}>VIEW</button>
                </span>
                {(canEdit || canDelete) && (
                  <span className="history-actions">
                    {canEdit && <button type="button" className="services-complete-button" onClick={() => startEdit(record)}>EDIT</button>}
                    {canDelete && <button type="button" className="services-complete-button" onClick={() => removeService(record)}>DELETE</button>}
                  </span>
                )}
              </article>
            ))}
          </div>
        ) : (
          <p className="services-empty">No service records yet. Your completed services will appear here.</p>
        )}
        {(canAdd || (editingId && canEdit)) && (
          <>
            <button className="add-service-button" type="button" onClick={() => { setIsFormOpen((open) => !open); setEditingId(null); setSavedMessage(''); setFormError(null) }}>
              <span aria-hidden="true">{isFormOpen ? '−' : '+'}</span> {isFormOpen ? 'CANCEL' : 'ADD SERVICE'}
            </button>
            {isFormOpen && (
              <form className="add-service-form" onSubmit={saveService}>
                <div className="form-grid">
                  <ServiceTypeField name="service_type" label="Service type" value={form.service_type} onChange={updateForm} />
                  <label>
                    Date
                    <input name="service_date" type="date" max={todayIso()} value={form.service_date} onChange={updateForm} required />
                  </label>
                  <label>
                    Odometer ({distanceUnit()})
                    <input name="odometer_km" type="number" min="0" step="1" value={form.odometer_km} onChange={updateForm} required />
                  </label>
                  <label>
                    Cost (UGX)
                    <input name="cost" type="number" min="0" step="1" placeholder="180000" value={form.cost} onChange={updateForm} required />
                  </label>
                  <label>
                    Technician
                    <input name="technician" type="text" maxLength={150} placeholder="Optional" value={form.technician} onChange={updateForm} />
                  </label>
                  <label>
                    Service center
                    <input name="service_center" type="text" maxLength={180} placeholder="Optional" value={form.service_center} onChange={updateForm} />
                  </label>
                  <label className="form-wide">
                    Parts replaced
                    <input name="parts" type="text" placeholder="e.g. Oil filter, 5W-30 oil (comma separated)" value={form.parts} onChange={updateForm} />
                  </label>
                  <label className="form-wide">
                    Notes
                    <textarea name="notes" rows="3" placeholder="Add any notes about this service" value={form.notes} onChange={updateForm} />
                  </label>
                </div>
                <button className="save-service-button" type="submit" disabled={saving}>{saving ? 'SAVING… (can take a few seconds)' : (editingId ? 'SAVE CHANGES' : 'SAVE SERVICE')}</button>
                {saving && <p className="services-empty" role="status">Saving your service. Please keep this page open.</p>}
              </form>
            )}
          </>
        )}
      </section>
      {detail?.kind === 'record' && (
        <DetailsDialog
          title={detail.item.service_type || 'Service'}
          subtitle={`${formatDate(detail.item.service_date)} · ${formatCost(detail.item.cost)}`}
          onClose={() => setDetail(null)}
          rows={[
            { label: 'Service', value: detail.item.service_type },
            { label: 'Date', value: formatDate(detail.item.service_date) },
            { label: 'Odometer', value: fmtDistance(detail.item.odometer_km) },
            { label: 'Cost', value: formatCost(detail.item.cost) },
            { label: 'Parts replaced', value: Array.isArray(detail.item.parts_replaced) ? detail.item.parts_replaced.join(', ') : '' },
            { label: 'Technician', value: detail.item.technician },
            { label: 'Service center', value: detail.item.service_center },
            { label: 'Notes', value: detail.item.notes },
            { label: 'Added', value: detail.item.created_at ? new Date(detail.item.created_at).toLocaleString() : '' },
            { label: 'Last updated', value: detail.item.updated_at ? new Date(detail.item.updated_at).toLocaleString() : '' },
          ]}
          actions={[
            ...(canEdit ? [{ label: 'Edit', onClick: () => startEdit(detail.item) }] : []),
            ...(canDelete ? [{ label: 'Delete', danger: true, onClick: () => removeService(detail.item) }] : []),
          ]}
        />
      )}
      {detail?.kind === 'reminder' && (
        <DetailsDialog
          title={detail.item.service_type || 'Service reminder'}
          subtitle={(detail.item.computed_status || detail.item.status || 'open').replace('_', ' ')}
          onClose={() => setDetail(null)}
          rows={[
            { label: 'Service', value: detail.item.service_type },
            { label: 'Status', value: (detail.item.computed_status || detail.item.status || '').replace('_', ' ') },
            { label: 'Due at odometer', value: detail.item.due_odometer_km != null ? fmtDistance(detail.item.due_odometer_km) : '' },
            { label: 'Remaining', value: detail.item.km_remaining != null ? `${formatKm(Math.abs(detail.item.km_remaining))} ${detail.item.km_remaining >= 0 ? 'left' : 'over'}` : '' },
            { label: 'Due date', value: detail.item.due_date ? formatDate(detail.item.due_date) : '' },
            { label: 'Days remaining', value: detail.item.days_remaining != null ? String(detail.item.days_remaining) : '' },
            { label: 'Repeats every', value: [detail.item.repeat_every_km ? fmtDistance(detail.item.repeat_every_km) : null, detail.item.repeat_every_months ? `${detail.item.repeat_every_months} month(s)` : null].filter(Boolean).join(' or ') },
            { label: 'Remind me before', value: [detail.item.remind_before_km != null ? fmtDistance(detail.item.remind_before_km) : null, detail.item.remind_before_days != null ? `${detail.item.remind_before_days} day(s)` : null].filter(Boolean).join(' or ') },
            { label: 'Notes', value: detail.item.notes },
            { label: 'Completed', value: detail.item.completed_at ? new Date(detail.item.completed_at).toLocaleString() : '' },
            { label: 'Created', value: detail.item.created_at ? new Date(detail.item.created_at).toLocaleString() : '' },
          ]}
          actions={canEdit && (detail.item.status || 'open') === 'open' ? [
            { label: 'Mark done', onClick: () => markComplete(detail.item) },
            { label: 'Dismiss', danger: true, onClick: () => dismissReminder(detail.item) },
          ] : []}
        />
      )}
    </section>
  )
}
