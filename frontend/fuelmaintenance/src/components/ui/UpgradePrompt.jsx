import { useEffect, useState } from 'react'

import { goToBilling } from '../../api/planGate'
import './UpgradePrompt.css'

const MESSAGES = {
  plan_required: (d) => ({
    title: 'Upgrade to use this',
    body: `${d.feature || 'This feature'} is not part of your current package.${d.required_plan_name ? ` It comes with ${d.required_plan_name}.` : ''}`,
  }),
  limit_exceeded: (d) => ({
    title: 'Package limit reached',
    body: d.limit_key
      ? `Your package allows ${d.limit} ${String(d.limit_key).replace(/_/g, ' ')} and you are using ${d.used}. Upgrade for more.`
      : 'You have reached a limit of your package. Upgrade for more.',
  }),
  vehicle_read_only: () => ({
    title: 'This vehicle is read-only',
    body: 'Your package allows fewer vehicles than you have. Your data is safe, but you can only view this vehicle until you upgrade or deactivate another one.',
  }),
}

/** Inline notice for a feature the package does not include (use where the feature would be). */
export function UpgradeNotice({ title = 'Included in a paid package', children, compact = false }) {
  return (
    <div className={`upgrade-notice${compact ? ' compact' : ''}`} role="note">
      <div>
        <strong>{title}</strong>
        {children ? <p>{children}</p> : null}
      </div>
      <button type="button" className="upgrade-btn" onClick={goToBilling}>See packages</button>
    </div>
  )
}

/** One dialog for every package rule the API reports, mounted once in the dashboard. */
export default function UpgradeDialog() {
  const [gate, setGate] = useState(null)

  useEffect(() => {
    const onGate = (event) => setGate(event.detail)
    window.addEventListener('fm:plan-gate', onGate)
    return () => window.removeEventListener('fm:plan-gate', onGate)
  }, [])

  if (!gate) return null
  const { title, body } = (MESSAGES[gate.code] ?? MESSAGES.plan_required)(gate)
  return (
    <div className="upgrade-backdrop" role="dialog" aria-modal="true" aria-label={title} onClick={() => setGate(null)}>
      <div className="upgrade-dialog" onClick={(event) => event.stopPropagation()}>
        <h3>{title}</h3>
        <p>{body}</p>
        <div className="upgrade-actions">
          <button type="button" className="upgrade-ghost" onClick={() => setGate(null)}>Not now</button>
          <button type="button" className="upgrade-btn" onClick={() => { setGate(null); goToBilling() }}>See packages</button>
        </div>
      </div>
    </div>
  )
}
