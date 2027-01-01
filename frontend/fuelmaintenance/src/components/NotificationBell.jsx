import { useCallback, useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { getStoredUser } from '../api/auth'
import { fetchNotifications, markRead, removeNotification, SCREEN_TAB } from '../api/notifications'
import './NotificationBell.css'

const POLL_MS = 60000

function ago(iso) {
  const seconds = Math.max(0, (Date.now() - new Date(iso).getTime()) / 1000)
  if (seconds < 60) return 'just now'
  if (seconds < 3600) return `${Math.floor(seconds / 60)} min ago`
  if (seconds < 86400) return `${Math.floor(seconds / 3600)} h ago`
  return `${Math.floor(seconds / 86400)} d ago`
}

/** Bell with an unread badge and a dropdown inbox. Polls quietly; offline just keeps the last list. */
export default function NotificationBell() {
  const navigate = useNavigate()
  const [open, setOpen] = useState(false)
  const [items, setItems] = useState([])
  const [unread, setUnread] = useState(0)
  const [error, setError] = useState('')
  const box = useRef(null)

  const load = useCallback(async () => {
    try {
      const data = await fetchNotifications()
      setItems(data.results)
      setUnread(data.unread_count)
      setError('')
    } catch (err) {
      // Stay quiet in the background; only show the problem when the panel is open.
      setError(err.message)
    }
  }, [])

  useEffect(() => {
    const first = setTimeout(load, 0)
    const timer = setInterval(() => { if (!document.hidden) load() }, POLL_MS)
    const onVisible = () => { if (!document.hidden) load() }
    document.addEventListener('visibilitychange', onVisible)
    return () => { clearTimeout(first); clearInterval(timer); document.removeEventListener('visibilitychange', onVisible) }
  }, [load])

  useEffect(() => {
    if (!open) return undefined
    const close = (e) => { if (box.current && !box.current.contains(e.target)) setOpen(false) }
    const esc = (e) => { if (e.key === 'Escape') setOpen(false) }
    document.addEventListener('mousedown', close)
    document.addEventListener('keydown', esc)
    return () => { document.removeEventListener('mousedown', close); document.removeEventListener('keydown', esc) }
  }, [open])

  async function openItem(item) {
    setOpen(false)
    if (!item.read) {
      setItems((list) => list.map((n) => (n.id === item.id ? { ...n, read: true } : n)))
      setUnread((n) => Math.max(0, n - 1))
      markRead([item.id]).catch(() => {})
    }
    goTo(SCREEN_TAB[item.data?.screen] ?? 'inbox')
  }

  /** Platform (super admin) pages have their own inbox route; everyone else switches dashboard tab. */
  function goTo(tab) {
    const platform = window.location.pathname.startsWith('/super-admin') || getStoredUser()?.is_superuser
    const PLATFORM_PAGE = { inbox: 'inbox', 'map-moderation': 'map-review', billing: 'payments', map: 'map', inquiries: 'inquiries' }
    if (platform && PLATFORM_PAGE[tab]) {
      navigate(`/super-admin/${PLATFORM_PAGE[tab]}`)
      return
    }
    try { localStorage.setItem('fuelmaintenance.activeTab', tab) } catch { /* optional */ }
    window.dispatchEvent(new CustomEvent('fm:goto-tab', { detail: tab }))
    // The tab also rides in the address, so it survives the page mounting after the event fired.
    navigate(`/dashboard?tab=${encodeURIComponent(tab)}`)
  }

  async function readAll() {
    setItems((list) => list.map((n) => ({ ...n, read: true })))
    setUnread(0)
    markRead('all').catch(() => load())
  }

  async function dismiss(e, item) {
    e.stopPropagation()
    setItems((list) => list.filter((n) => n.id !== item.id))
    if (!item.read) setUnread((n) => Math.max(0, n - 1))
    removeNotification(item.id).catch(() => load())
  }

  return (
    <div className="notif" ref={box}>
      <button type="button" className="notif-button" aria-label={unread ? `Notifications, ${unread} unread` : 'Notifications'} aria-expanded={open} onClick={() => { setOpen((v) => !v); if (!open) load() }}>
        <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="M6 9a6 6 0 1 1 12 0c0 6 2 7 2 7H4s2-1 2-7" /><path d="M10 20a2 2 0 0 0 4 0" /></svg>
        {unread ? <span className="notif-badge">{unread > 9 ? '9+' : unread}</span> : null}
      </button>
      {open ? (
        <div className="notif-panel" role="dialog" aria-label="Notifications">
          <div className="notif-head">
            <strong>Notifications</strong>
            {unread ? <button type="button" className="notif-link" onClick={readAll}>Mark all read</button> : null}
          </div>
          {error && !items.length ? <p className="notif-empty">{error}</p> : null}
          {!error && !items.length ? <p className="notif-empty">You are all caught up.</p> : null}
          <ul>
            {items.map((item) => (
              <li key={item.id} className={item.read ? '' : 'unread'}>
                <button type="button" className="notif-item" onClick={() => openItem(item)}>
                  <strong>{item.title}</strong>
                  {item.body ? <span>{item.body}</span> : null}
                  <small>{ago(item.created_at)}</small>
                </button>
                <button type="button" className="notif-x" aria-label="Remove notification" onClick={(e) => dismiss(e, item)}>×</button>
              </li>
            ))}
          </ul>
          <button type="button" className="notif-link notif-all" onClick={() => { setOpen(false); goTo('inbox') }}>Open inbox</button>
        </div>
      ) : null}
    </div>
  )
}
