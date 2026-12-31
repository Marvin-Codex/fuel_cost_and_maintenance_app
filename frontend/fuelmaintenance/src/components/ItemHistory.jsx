import { useEffect, useRef, useState } from 'react'
import { itemDetail } from '../api/contributions'
import './ItemHistory.css'

const fmt = (v) => new Date(v).toLocaleString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })

/** Popup with an item's details and its full trail: added, edited, reviewed, flagged, suggested, appealed. */
export default function ItemHistory({ type, id, onClose }) {
  const ref = useRef(null)
  const [data, setData] = useState(null)
  const [error, setError] = useState('')

  useEffect(() => {
    const dialog = ref.current
    if (dialog && !dialog.open) dialog.showModal()
    const controller = new AbortController()
    itemDetail(type, id, controller.signal).then(setData).catch((err) => { if (err.name !== 'AbortError') setError(err.message) })
    return () => controller.abort()
  }, [type, id])

  return (
    <dialog ref={ref} className="ih-dialog" onClose={onClose} onClick={(e) => { if (e.target === ref.current) ref.current.close() }}>
      <div className="ih-body">
        <header>
          <div>
            <h3>{data?.label ?? 'Details'}</h3>
            {data ? <small>{data.target_type === 'place' ? 'Place' : 'Road report'} · {data.status_label} · added by {data.author} · {fmt(data.created_at)}</small> : null}
          </div>
          <button type="button" className="ghost" aria-label="Close" onClick={() => ref.current?.close()}>×</button>
        </header>
        {error ? <p className="ih-error" role="alert">{error}</p> : null}
        {!data && !error ? <p>Loading…</p> : null}
        {data ? (
          <>
            {data.detail ? <p>{data.detail}</p> : null}
            {data.review_note ? <p className="ih-reason">Reason: {data.review_note}</p> : null}
            {data.media.length ? (
              <div className="ih-media">
                {data.media.map((m) => (
                  <a key={m.id} href={m.url} target="_blank" rel="noreferrer" title={`${m.status_label}${m.review_note ? ` — ${m.review_note}` : ''}`}>
                    <img src={m.thumb_url} alt={m.kind === 'video' ? 'Video' : 'Picture'} />
                    <span className={`ih-badge ${m.status}`}>{m.kind === 'video' ? '▶ ' : ''}{m.status_label}</span>
                  </a>
                ))}
              </div>
            ) : null}
            <h4>History</h4>
            <ol className="ih-trail">
              {data.trail.map((e, i) => (
                <li key={i} className={e.tone}>
                  <span className="ih-dot" aria-hidden="true" />
                  <div>
                    <strong>{e.title}</strong>
                    <small>{fmt(e.at)}{e.by ? ` · ${e.by}` : ''}</small>
                    {e.detail ? <p>{e.detail}</p> : null}
                  </div>
                </li>
              ))}
            </ol>
          </>
        ) : null}
      </div>
    </dialog>
  )
}
