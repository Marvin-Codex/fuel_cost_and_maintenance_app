import { useEffect, useRef, useState } from 'react'
import { getClient, liftClient, listClients, resetClientPassword, suspendClient } from '../api/clients'
import UserSuspension from '../components/UserSuspension'
import PasswordReset from '../components/PasswordReset'
import { Pager, QueueBar, useQueryState, useServerList } from '../components/QueueTools'
import './CommunityMap.css'
import './Clients.css'

const fetchClients = (query, signal) => listClients(signal, { q: query.q, sort: query.sort, page: query.page, filter: query.filter })
const fmt = (v) => (v ? new Date(v).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : 'Never')

function ClientDialog({ id, onClose, onChanged }) {
  const ref = useRef(null)
  const [client, setClient] = useState(null)
  const [error, setError] = useState('')
  useEffect(() => {
    const dialog = ref.current
    if (dialog && !dialog.open) dialog.showModal()
  }, [])
  useEffect(() => {
    let alive = true
    getClient(id).then((c) => { if (alive) setClient(c) }).catch((e) => { if (alive) setError(e.message) })
    return () => { alive = false }
  }, [id])
  return (
    <dialog ref={ref} className="cl-dialog" onClose={onClose} onClick={(e) => { if (e.target === ref.current) ref.current.close() }}>
      <div className="cl-body">
        <header>
          <div><h3>{client?.username ?? 'Client'}</h3>{client?.name ? <small>{client.name}</small> : null}</div>
          <button type="button" className="ghost" aria-label="Close" onClick={() => ref.current?.close()}>×</button>
        </header>
        {error ? <p className="cm-error" role="alert">{error}</p> : null}
        {client ? (
          <dl>
            <div><dt>Email</dt><dd>{client.email || '—'}</dd></div>
            <div><dt>Joined</dt><dd>{fmt(client.date_joined)}</dd></div>
            <div><dt>Last sign-in</dt><dd>{fmt(client.last_login)}</dd></div>
            <div><dt>Account</dt><dd>{client.is_active ? 'Active' : 'Deactivated'}</dd></div>
            {client.is_suspended && client.suspended_by ? <div><dt>Suspended by</dt><dd>{client.suspended_by}</dd></div> : null}
          </dl>
        ) : null}
        {client ? <PasswordReset userId={id} username={client.username} reset={resetClientPassword} /> : null}
        <UserSuspension userId={id} load={getClient} suspend={suspendClient} lift={liftClient} onChange={onChanged} />
      </div>
    </dialog>
  )
}

/** Staff: find clients and suspend or reinstate them. Staff and admins never appear here. */
export default function Clients({ isModerator }) {
  const [query, patch, goto] = useQueryState({ sort: 'newest', filter: '' })
  const { data, items, loading, error, reload } = useServerList(fetchClients, query)
  const [open, setOpen] = useState(null)
  if (!isModerator) return null
  return (
    <section className="cm-view" aria-labelledby="cl-title">
      <header className="cm-head"><div><p className="cm-eyebrow">STAFF</p><h2 id="cl-title">Clients</h2></div></header>
      <QueueBar query={query} onChange={patch} placeholder="Search by username, email or name…"
        filters={[{ key: 'filter', label: 'Status', options: [['', 'All clients'], ['active', 'Active'], ['suspended', 'Suspended'], ['inactive', 'Deactivated']] }]}
        sorts={[['newest', 'Newest first'], ['oldest', 'Oldest first'], ['username', 'Username A–Z'], ['last_login', 'Last sign-in']]} />
      {error && <p className="cm-error" role="alert">{error}</p>}
      {loading && !data ? <p className="cm-muted">Loading…</p> : items.length === 0 ? <p className="cm-muted">No clients match.</p> : (
        <ul className="cm-queue">
          {items.map((c) => (
            <li key={c.id}>
              <div className="cl-main" role="button" tabIndex={0} onClick={() => setOpen(c.id)} onKeyDown={(e) => { if (e.key === 'Enter') setOpen(c.id) }}>
                <strong>{c.username}{c.is_suspended ? <span className="cl-tag">Suspended</span> : null}{!c.is_active ? <span className="cl-tag muted">Deactivated</span> : null}</strong>
                <small>{[c.name, c.email].filter(Boolean).join(' · ') || 'No name or email'}</small>
                <small>Joined {fmt(c.date_joined)} · last sign-in {fmt(c.last_login)}</small>
                {c.is_suspended ? <small>{c.suspended_indefinitely ? 'Suspended indefinitely' : `Suspended until ${fmt(c.suspended_until)}`}{c.suspension_reason ? ` · ${c.suspension_reason}` : ''}</small> : null}
              </div>
              <div className="cm-row"><button type="button" className="ghost" onClick={() => setOpen(c.id)}>Manage</button></div>
            </li>
          ))}
        </ul>
      )}
      <Pager data={data} onPage={goto} />
      {open ? <ClientDialog id={open} onClose={() => setOpen(null)} onChanged={reload} /> : null}
    </section>
  )
}
