import './InsightsSummary.css'

const LABEL = { harsh_braking: 'Harsh braking', harsh_acceleration: 'Harsh acceleration', speeding: 'Speeding', idle: 'Idling' }
const clock = (t) => new Date(t).toLocaleTimeString('en-UG', { hour: '2-digit', minute: '2-digit', second: '2-digit' })
const mins = (s) => (s >= 60 ? `${Math.floor(s / 60)}m ${s % 60}s` : `${s}s`)

// Compact live view of drivingInsights() output. With `asOf` (ms of the newest fix), an event from the
// last `alertWithinMs` is shown as an alert.
export default function InsightsSummary({ insights, asOf = null, alertWithinMs = 15000, limit = 4 }) {
  if (!insights) return null
  const recent = [...insights.events].reverse().slice(0, limit)
  const newest = insights.events.filter((e) => e.type !== 'idle').at(-1)
  const fresh = newest && asOf !== null && asOf - newest.timestamp <= alertWithinMs ? newest : null
  return (
    <div className="ins-sum" aria-label="Live driving insights">
      {fresh && <p className="ins-alert" role="alert">{LABEL[fresh.type]}{fresh.type === 'speeding' ? ` · ${fresh.speed_kmh} km/h` : ''}</p>}
      <div className="ins-row">
        <span>SCORE <b>{insights.score === null ? '—' : insights.score}</b></span>
        <span>BRAKING <b>{insights.harsh_braking}</b></span>
        <span>ACCEL <b>{insights.harsh_acceleration}</b></span>
        <span>SPEEDING <b>{insights.speeding}</b></span>
        <span>IDLE <b>{mins(insights.idle_seconds)}</b></span>
      </div>
      {recent.length > 0 && (
        <ul className="ins-list">
          {recent.map((e, i) => <li key={`${e.timestamp}-${i}`}><b>{LABEL[e.type]}</b> <span>{clock(e.timestamp)}</span></li>)}
        </ul>
      )}
    </div>
  )
}
