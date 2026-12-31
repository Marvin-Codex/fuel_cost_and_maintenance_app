import { useCallback, useEffect, useState } from 'react'
import { myContributions } from '../api/contributions'
import { createAppeal } from '../api/appeals'
import './Contributions.css'


const STATUS_CLASS = { pending: 'wait', approved: 'ok', active: 'ok', resolved: 'ok', hidden: 'bad', rejected: 'bad' }

function Appeal({ item, targetType, targetId, onSent }) {
  const [open, setOpen] = useState(false)
  const [text, setText] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function send() {
    setBusy(true); setError('')
    try {
      await createAppeal(targetType, targetId, text.trim())
      setOpen(false); setText('')
      onSent()
    } catch (err) { setError(err.message) } finally { setBusy(false) }
  }
  const a = item.appeal
  return (
    <>
      {a ? (
        <div className={`ct-appeal ${a.status}`}>
          <strong>Appeal {a.status === 'open' ? 'sent — waiting for a moderator' : a.status === 'restored' ? 'accepted' : 'declined'}</strong>
          <p>“{a.message}”</p>
          {a.response ? <p><em>Moderator:</em> {a.response}</p> : null}
        </div>
      ) : null}
      {item.can_appeal ? (open ? (
        <div className="ct-appeal-form">
          <textarea rows={3} maxLength={1000} value={text} onChange={(e) => setText(e.target.value)} placeholder="Tell the moderators why this should be restored" />
          {error ? <p className="ct-error" role="alert">{error}</p> : null}
          <div><button type="button" disabled={busy || text.trim().length < 10} onClick={send}>Send appeal</button> <button type="button" className="ghost" onClick={() => setOpen(false)}>Cancel</button></div>
        </div>
      ) : <button type="button" className="ghost" onClick={() => setOpen(true)}>{a ? 'Appeal again' : 'Appeal'}</button>) : null}
    </>
  )
}

function MediaTile({ m, onSent }) {
  return (
    <figure className={`ct-media ${m.status}`}>
      <div className="ct-thumb">
        {m.kind === 'video' ? <span className="ct-play" aria-hidden="true">▶</span> : null}
        <img src={m.thumb_url} alt={m.kind === 'video' ? 'Video you added' : 'Picture you added'} loading="lazy" />
        <span className={`ct-chip ${STATUS_CLASS[m.status] ?? ''}`}>{m.status_label}</span>
      </div>
      {m.review_note && m.status !== 'approved' ? <figcaption>Reason: {m.review_note}</figcaption> : null}
      <Appeal item={m} targetType="media" targetId={m.id} onSent={onSent} />
    </figure>
  )
}

function Card({ item, onSent }) {
  const declinedMedia = item.media.filter((m) => m.status === 'rejected' || m.status === 'hidden').length
  return (
    <li className="ct-card">
      <header>
        <div>
          <strong>{item.label}</strong>
          <small>{item.detail}{item.detail ? ' · ' : ''}{new Date(item.created_at).toLocaleDateString('en-GB')}{item.mine ? '' : ' · pictures you added'}</small>
        </div>
        {item.mine ? <span className={`ct-chip ${STATUS_CLASS[item.status] ?? ''}`}>{item.status_label}</span> : null}
      </header>
      {item.review_note ? <p className="ct-reason">Reason: {item.review_note}</p> : null}
      {item.mine ? <Appeal item={item} targetType={item.target_type} targetId={item.target_id} onSent={onSent} /> : null}
      {item.media.length ? (
        <>
          <h4>Pictures and videos{declinedMedia ? ` · ${declinedMedia} not accepted` : ''}</h4>
          <div className="ct-media-grid">{item.media.map((m) => <MediaTile key={m.id} m={m} onSent={onSent} />)}</div>
        </>
      ) : null}
    </li>
  )
}

/** Everything the person has added to the community map, with its media, decisions and appeals. */
export default function Contributions() {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [tab, setTab] = useState('places')

  const load = useCallback(async (signal) => {
    try { setData(await myContributions(signal)); setError('') } catch (err) { if (err.name !== 'AbortError') setError(err.message) }
  }, [])
  useEffect(() => { const c = new AbortController(); const t = setTimeout(() => load(c.signal), 0); return () => { clearTimeout(t); c.abort() } }, [load])

  const list = data ? (tab === 'places' ? data.places : data.reports) : []
  const needsAttention = (rows) => rows.filter((i) => i.status === 'hidden' || i.media.some((m) => m.status === 'rejected' || m.status === 'hidden')).length

  return (
    <section className="cm-view ct-view" aria-labelledby="ct-title">
      <header className="cm-head"><div><p className="cm-eyebrow">COMMUNITY</p><h2 id="ct-title">My contributions</h2></div>
        <div className="cm-head-actions"><button type="button" className="ghost" onClick={() => load()}>Refresh</button></div></header>
      <div className="cm-chips" role="tablist">
        {[['places', 'Places'], ['reports', 'Road reports']].map(([key, label]) => (
          <button key={key} type="button" role="tab" aria-selected={tab === key} className={tab === key ? 'on' : ''} onClick={() => setTab(key)}>
            {label}{data && needsAttention(data[key]) ? ` · ${needsAttention(data[key])} need attention` : ''}
          </button>
        ))}
      </div>
      {error ? <p className="cm-error" role="alert">{error}</p> : null}
      {!data && !error ? <p className="cm-muted">Loading…</p> : null}
      {data && !list.length ? <p className="cm-muted">{tab === 'places' ? 'You have not added any places yet.' : 'You have not made any road reports yet.'}</p> : null}
      <ul className="ct-list">{list.map((item) => <Card key={`${item.target_type}-${item.target_id}`} item={item} onSent={() => load()} />)}</ul>
    </section>
  )
}
