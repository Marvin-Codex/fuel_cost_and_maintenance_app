import { useEffect, useState } from 'react'
import { getAdminUser, suspendUser, unsuspendUser } from '../api/access'
import './UserSuspension.css'

const PRESETS = [['1', '1 day'], ['3', '3 days'], ['7', '7 days'], ['14', '14 days'], ['30', '30 days'], ['90', '90 days'], ['until', 'Until a date…'], ['indefinite', 'Indefinitely']]
const fmt = (v) => new Date(v).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })

/** Platform admins: suspend an account for a set period or indefinitely, or lift a suspension. */
export default function UserSuspension({ userId, load = getAdminUser, suspend: doSuspend = suspendUser, lift: doLift = unsuspendUser, onChange }) {
  const [user, setUser] = useState(null)
  const [duration, setDuration] = useState('7')
  const [until, setUntil] = useState('')
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    load(userId).then((u) => { if (alive) setUser(u) }).catch((e) => { if (alive) setError(e.message) })
    return () => { alive = false }
  }, [userId, load])

  async function run(action) {
    setBusy(true); setError('')
    try { setUser(await action()); if (onChange) onChange() } catch (e) { setError(e.message) } finally { setBusy(false) }
  }

  function suspend() {
    const body = { reason }
    if (duration === 'indefinite') body.indefinite = true
    else if (duration === 'until') {
      if (!until) { setError('Pick the end date.'); return }
      body.until = new Date(until).toISOString()
    } else body.days = Number(duration)
    if (!window.confirm(`Suspend ${user.username}${duration === 'indefinite' ? ' indefinitely' : ''}? They are signed out everywhere and cannot sign in.`)) return
    run(() => doSuspend(userId, body))
  }

  if (!user) return error ? <p className="us-error" role="alert">{error}</p> : null
  return (
    <div className={`us-box${user.is_suspended ? ' is-on' : ''}`}>
      <strong>Suspension</strong>
      {user.is_suspended ? (
        <>
          <p className="us-status">
            Suspended {user.suspended_indefinitely ? 'indefinitely' : `until ${fmt(user.suspended_until)}`}
            {user.suspended_at ? ` · since ${fmt(user.suspended_at)}` : ''}
          </p>
          {user.suspension_reason ? <p className="us-reason">Reason: {user.suspension_reason}</p> : null}
          <button type="button" className="us-lift" disabled={busy} onClick={() => run(() => doLift(userId))}>Lift suspension</button>
        </>
      ) : user.is_superuser ? (
        <p className="us-note">Platform admins cannot be suspended.</p>
      ) : (
        <>
          <p className="us-note">Not suspended. They can sign in normally.</p>
          <label>For
            <select value={duration} onChange={(e) => setDuration(e.target.value)}>
              {PRESETS.map(([v, l]) => <option key={v} value={v}>{l}</option>)}
            </select>
          </label>
          {duration === 'until' ? <label>Ends<input type="datetime-local" value={until} onChange={(e) => setUntil(e.target.value)} /></label> : null}
          <label>Reason (they will see this)
            <input value={reason} maxLength={280} onChange={(e) => setReason(e.target.value)} placeholder="e.g. Repeated false reports" />
          </label>
          <button type="button" className="us-go" disabled={busy} onClick={suspend}>Suspend account</button>
        </>
      )}
      {error ? <p className="us-error" role="alert">{error}</p> : null}
    </div>
  )
}
