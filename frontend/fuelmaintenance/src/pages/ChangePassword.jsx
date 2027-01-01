import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { changePassword, logout } from '../api/auth'
import './ChangePassword.css'

/** Shown when an admin issued a temporary password: nothing else works until it is replaced. */
export default function ChangePassword() {
  const navigate = useNavigate()
  const [f, setF] = useState({ current: '', next: '', again: '' })
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const set = (k) => (e) => setF((v) => ({ ...v, [k]: e.target.value }))

  async function submit(e) {
    e.preventDefault()
    setError('')
    if (f.next.length < 8) return setError('Use at least 8 characters.')
    if (f.next !== f.again) return setError('The new passwords do not match.')
    setBusy(true)
    try {
      await changePassword(f.current, f.next)
      navigate('/dashboard', { replace: true })
    } catch (err) {
      setError(err.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <main className="cp-page">
      <form className="cp-card" onSubmit={submit}>
        <h1>Choose a new password</h1>
        <p>You signed in with a temporary password. Set your own to continue.</p>
        <label>Temporary password<input type="password" autoComplete="current-password" value={f.current} onChange={set('current')} required /></label>
        <label>New password<input type="password" autoComplete="new-password" value={f.next} onChange={set('next')} required minLength={8} /></label>
        <label>Repeat new password<input type="password" autoComplete="new-password" value={f.again} onChange={set('again')} required /></label>
        {error && <p className="cp-error" role="alert">{error}</p>}
        <button type="submit" disabled={busy}>{busy ? 'Saving…' : 'Save and continue'}</button>
        <button type="button" className="cp-link" onClick={() => { logout(); navigate('/login') }}>Sign out</button>
      </form>
    </main>
  )
}
