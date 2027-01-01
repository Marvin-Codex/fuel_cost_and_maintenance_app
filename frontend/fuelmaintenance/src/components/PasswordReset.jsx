import { useState } from 'react'
import './PasswordReset.css'

/** Issues a random temporary password (shown once) that the person must replace at next sign-in. */
export default function PasswordReset({ userId, username, reset }) {
  const [temp, setTemp] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [copied, setCopied] = useState(false)

  async function run() {
    if (!window.confirm(`Reset the password for ${username}? They are signed out everywhere and must choose a new password at next sign-in.`)) return
    setBusy(true); setError(''); setCopied(false)
    try { setTemp((await reset(userId)).temporary_password) } catch (e) { setError(e.message) } finally { setBusy(false) }
  }
  async function copy() {
    try { await navigator.clipboard.writeText(temp); setCopied(true) } catch { /* select manually */ }
  }

  return (
    <div className="pr-box">
      <strong>Password</strong>
      {temp ? (
        <>
          <p className="pr-note">Give this to {username} now. It will not be shown again, and they must change it when they sign in.</p>
          <div className="pr-temp"><code>{temp}</code><button type="button" onClick={copy}>{copied ? 'Copied' : 'Copy'}</button></div>
        </>
      ) : (
        <p className="pr-note">Forgot it or locked out? Generate a temporary password to hand over.</p>
      )}
      <button type="button" className="pr-go" disabled={busy} onClick={run}>{temp ? 'Generate another' : 'Reset password'}</button>
      {error ? <p className="pr-error" role="alert">{error}</p> : null}
    </div>
  )
}
