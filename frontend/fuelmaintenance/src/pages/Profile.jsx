import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { changePassword, fetchProfile, removeAvatar, uploadAvatar, fetchSessions, revokeOtherSessions, revokeSession, updateProfile } from '../api/auth'
import { useAccess } from '../hooks/useAccess'
import DeleteAccount from '../components/DeleteAccount'
import './Billing.css'
import './Profile.css'

export default function Profile() {
  const navigate = useNavigate()
  const { active, roleLabel } = useAccess()
  const [profile, setProfile] = useState(null)
  const [form, setForm] = useState({ first_name: '', last_name: '', email: '' })
  const [loadError, setLoadError] = useState(null)
  const [saving, setSaving] = useState(false)
  const [saveMsg, setSaveMsg] = useState(null)
  const [pw, setPw] = useState({ current: '', next: '', again: '' })
  const [pwBusy, setPwBusy] = useState(false)
  const [pwMsg, setPwMsg] = useState(null)

  const [picBusy, setPicBusy] = useState(false)
  const [picMsg, setPicMsg] = useState(null)

  async function changePicture(file) {
    if (!file) return
    setPicBusy(true)
    setPicMsg(null)
    try {
      const url = await uploadAvatar(file)
      setProfile((p) => ({ ...p, avatar_url: url }))
    } catch (err) { setPicMsg({ ok: false, text: err.message }) } finally { setPicBusy(false) }
  }

  async function deletePicture() {
    setPicBusy(true)
    setPicMsg(null)
    try { await removeAvatar(); setProfile((p) => ({ ...p, avatar_url: null })) } catch (err) { setPicMsg({ ok: false, text: err.message }) } finally { setPicBusy(false) }
  }

  const [sessions, setSessions] = useState(null)
  const [sessionMsg, setSessionMsg] = useState(null)

  const loadSessions = () => fetchSessions().then(setSessions).catch((err) => setSessionMsg({ ok: false, text: err.message }))

  useEffect(() => { loadSessions() }, [])

  async function signOutDevice(id) {
    setSessionMsg(null)
    try { await revokeSession(id); await loadSessions() } catch (err) { setSessionMsg({ ok: false, text: err.message }) }
  }

  async function signOutOthers() {
    setSessionMsg(null)
    try {
      const { signed_out: count } = await revokeOtherSessions()
      setSessionMsg({ ok: true, text: count ? `Signed out ${count} other device${count === 1 ? '' : 's'}.` : 'No other devices were signed in.' })
      await loadSessions()
    } catch (err) { setSessionMsg({ ok: false, text: err.message }) }
  }

  useEffect(() => {
    let live = true
    fetchProfile()
      .then((data) => {
        if (!live) return
        setProfile(data)
        setForm({ first_name: data.first_name ?? '', last_name: data.last_name ?? '', email: data.email ?? '' })
      })
      .catch((err) => live && setLoadError(err.message))
    return () => { live = false }
  }, [])

  const dirty = profile && ['first_name', 'last_name', 'email'].some((k) => (profile[k] ?? '') !== form[k])

  async function save(event) {
    event.preventDefault()
    setSaving(true)
    setSaveMsg(null)
    try {
      const data = await updateProfile({ first_name: form.first_name.trim(), last_name: form.last_name.trim(), email: form.email.trim() })
      setProfile(data)
      setSaveMsg({ ok: true, text: 'Profile saved.' })
    } catch (err) {
      setSaveMsg({ ok: false, text: err.message })
    } finally {
      setSaving(false)
    }
  }

  async function savePassword(event) {
    event.preventDefault()
    setPwMsg(null)
    if (pw.next !== pw.again) return setPwMsg({ ok: false, text: 'The new passwords do not match.' })
    setPwBusy(true)
    try {
      await changePassword(pw.current, pw.next)
      setPw({ current: '', next: '', again: '' })
      setPwMsg({ ok: true, text: 'Password changed. Your other devices were signed out.' })
      loadSessions()
    } catch (err) {
      setPwMsg({ ok: false, text: err.message })
    } finally {
      setPwBusy(false)
    }
  }

  function openSettings() {
    try { localStorage.setItem('fuelmaintenance.activeTab', 'system') } catch { /* optional */ }
    navigate('/dashboard')
  }

  const joined = profile?.date_joined ? new Date(profile.date_joined).toLocaleDateString() : null

  return (
    <main className="profile-page">
      <div className="billing">
        <div className="bill-head">
          <button type="button" className="denied-button" onClick={() => navigate('/dashboard')}>← Back</button>
          <h2>My profile</h2>
        </div>

        {loadError ? <p className="bill-error" role="alert">{loadError}</p> : null}

        <section className="bill-card">
          <div className="bill-current">
            <div>
              <div className="bill-kicker">Signed in as</div>
              <h3>{profile?.username ?? '…'}</h3>
              <p className="bill-muted">
                {active?.workspace?.name ? `${active.workspace.name} · ` : ''}{roleLabel}{joined ? ` · member since ${joined}` : ''}
              </p>
            </div>
            <div className="bill-actions">
              <button type="button" className="denied-button" onClick={openSettings}>Settings</button>
            </div>
          </div>
        </section>

        <section className="bill-card">
          <h3>Profile picture</h3>
          <div className="avatar-row">
            <div className="avatar-preview">
              {profile?.avatar_url ? <img src={profile.avatar_url} alt="Your profile picture" /> : <span>{(profile?.username ?? '?').slice(0, 1).toUpperCase()}</span>}
            </div>
            <div className="bill-actions">
              <label className="denied-button avatar-pick">
                {picBusy ? 'Uploading…' : profile?.avatar_url ? 'Change picture' : 'Add a picture'}
                <input type="file" accept="image/jpeg,image/png,image/webp" hidden disabled={picBusy} onChange={(e) => { changePicture(e.target.files?.[0]); e.target.value = '' }} />
              </label>
              {profile?.avatar_url ? <button type="button" className="denied-button" disabled={picBusy} onClick={deletePicture}>Remove</button> : null}
            </div>
          </div>
          {picMsg ? <p className={picMsg.ok ? 'bill-ok' : 'bill-error'} role="alert">{picMsg.text}</p> : null}
        </section>

        <section className="bill-card">
          <h3>Your details</h3>
          <form className="bill-form" onSubmit={save}>
            <label>First name<input value={form.first_name} maxLength={150} onChange={(e) => setForm({ ...form, first_name: e.target.value })} /></label>
            <label>Last name<input value={form.last_name} maxLength={150} onChange={(e) => setForm({ ...form, last_name: e.target.value })} /></label>
            <label>Email<input type="email" value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} /></label>
            <label>Username<input value={profile?.username ?? ''} disabled /></label>
            {saveMsg ? <p className={saveMsg.ok ? 'bill-muted' : 'bill-error'} role="status">{saveMsg.text}</p> : null}
            <div className="bill-actions">
              <button type="submit" className="denied-button" disabled={!dirty || saving}>{saving ? 'Saving…' : 'Save changes'}</button>
            </div>
          </form>
        </section>

        <section className="bill-card">
          <h3>Change password</h3>
          <form className="bill-form" onSubmit={savePassword}>
            <label>Current password<input type="password" autoComplete="current-password" value={pw.current} onChange={(e) => setPw({ ...pw, current: e.target.value })} required /></label>
            <label>New password<input type="password" autoComplete="new-password" minLength={8} value={pw.next} onChange={(e) => setPw({ ...pw, next: e.target.value })} required /></label>
            <label>Repeat new password<input type="password" autoComplete="new-password" minLength={8} value={pw.again} onChange={(e) => setPw({ ...pw, again: e.target.value })} required /></label>
            {pwMsg ? <p className={pwMsg.ok ? 'bill-muted' : 'bill-error'} role="status">{pwMsg.text}</p> : null}
            <div className="bill-actions">
              <button type="submit" className="denied-button" disabled={pwBusy}>{pwBusy ? 'Updating…' : 'Update password'}</button>
            </div>
          </form>
        </section>

        <section className="bill-card">
          <div className="bill-current">
            <h3>Signed-in devices</h3>
            <button type="button" className="denied-button" onClick={signOutOthers} disabled={!sessions || sessions.length < 2}>Sign out all other devices</button>
          </div>
          {sessionMsg ? <p className={sessionMsg.ok ? 'bill-muted' : 'bill-error'} role="status">{sessionMsg.text}</p> : null}
          {sessions === null ? <p className="bill-muted">Loading…</p> : sessions.map((row) => (
            <div className="bill-row session-row" key={row.id}>
              <div>
                <strong>{row.device}</strong>{row.current ? <span className="bill-status approved">This device</span> : null}
                <div className="bill-muted">
                  {row.ip_address ? `${row.ip_address} · ` : ''}last active {new Date(row.last_seen_at).toLocaleString()} · signed in {new Date(row.created_at).toLocaleDateString()}
                </div>
              </div>
              {row.current ? null : <button type="button" className="denied-button" onClick={() => signOutDevice(row.id)}>Sign out</button>}
            </div>
          ))}
        </section>

        <DeleteAccount />
      </div>
    </main>
  )
}
