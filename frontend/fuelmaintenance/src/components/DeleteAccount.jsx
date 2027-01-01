import { useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { deleteAccount, startAccountDeletion } from '../api/auth'
import './DeleteAccount.css'

/** Danger zone: permanently delete the account. Needs the password and a retyped random text. */
export default function DeleteAccount() {
  const navigate = useNavigate()
  const dialog = useRef(null)
  const [challenge, setChallenge] = useState(null)
  const [typed, setTyped] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function open() {
    setError(''); setTyped(''); setPassword(''); setChallenge(null)
    dialog.current?.showModal()
    try { setChallenge(await startAccountDeletion()) } catch (e) { setError(e.message) }
  }
  const close = () => dialog.current?.close()

  async function confirm(e) {
    e.preventDefault()
    setBusy(true); setError('')
    try {
      await deleteAccount({ token: challenge.token, typed, password })
      navigate('/', { replace: true })
    } catch (err) {
      setError(err.message)
      setBusy(false)
    }
  }

  const blocked = challenge?.blockers?.length > 0
  const matches = challenge && typed.trim().toUpperCase() === challenge.code

  return (
    <section className="bill-card da-zone">
      <h3>Delete account</h3>
      <p className="bill-muted">Permanently delete your account and everything in it. This cannot be undone.</p>
      <div className="bill-actions"><button type="button" className="da-open" onClick={open}>Delete my account…</button></div>

      <dialog ref={dialog} className="da-dialog" onClick={(e) => { if (e.target === dialog.current && !busy) close() }}>
        <form className="da-body" onSubmit={confirm}>
          <h3>Delete your account?</h3>
          <p className="da-lead">This is permanent. Here is exactly what will happen:</p>
          <ul className="da-list">
            <li>You are signed out everywhere and can never sign in to this account again.</li>
            <li>Deleted for good: your profile and picture, vehicles, fuel records, trips and their share links (shared links stop working), service records and reminders, trackers you added, and notifications.</li>
            <li>Deleted for good: the places, road reports, reviews, votes, pictures and videos you contributed to the community map. Reviews other people left on your places go with them.</li>
            <li>Deleted for good: your payment screenshots. Payment records (amount, reference, dates) are kept without your name. Any paid package ends with no refund.</li>
            <li>Not deleted: the moderation activity log (no longer linked to you) and backups, which are overwritten after a short time.</li>
            <li>Organizations you belong to keep running. If you are an organization's only owner, hand over ownership first.</li>
          </ul>
          {!challenge && !error ? <p className="bill-muted">Preparing…</p> : null}
          {blocked ? <div className="da-block" role="alert">{challenge.blockers.map((b) => <p key={b}>{b}</p>)}</div> : null}
          {challenge && !blocked ? (
            <>
              <label>To confirm, type <code className="da-code">{challenge.code}</code>
                <input value={typed} onChange={(e) => setTyped(e.target.value)} autoComplete="off" autoCapitalize="characters" spellCheck="false" placeholder="Type the text above" required />
              </label>
              <label>Your password
                <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} autoComplete="current-password" required />
              </label>
            </>
          ) : null}
          {error ? <p className="bill-error" role="alert">{error}</p> : null}
          <div className="da-actions">
            <button type="button" className="denied-button" onClick={close} disabled={busy}>Keep my account</button>
            <button type="submit" className="da-go" disabled={busy || blocked || !matches || !password}>{busy ? 'Deleting…' : 'Permanently delete'}</button>
          </div>
        </form>
      </dialog>
    </section>
  )
}
