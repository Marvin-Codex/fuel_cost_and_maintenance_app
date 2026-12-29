import { useEffect, useState } from 'react'
import { deletePicture, listPictures, uploadPicture } from '../api/media'
import './PhotoStrip.css'

/** A row of pictures for a place or road report, with a full-size viewer and an add button. */
export default function PhotoStrip({ purpose, targetId, signedIn }) {
  const [items, setItems] = useState([])
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState(null)
  const [open, setOpen] = useState(null)

  useEffect(() => {
    const controller = new AbortController()
    listPictures(purpose, targetId, controller.signal).then(setItems).catch(() => {})
    return () => controller.abort()
  }, [purpose, targetId])

  async function add(file) {
    if (!file) return
    setBusy(true); setMessage(null)
    try {
      const item = await uploadPicture(purpose, targetId, file)
      setItems((current) => [item, ...current])
      if (item.status === 'pending') setMessage('Thanks! Your picture will appear once a moderator has checked it.')
    } catch (err) {
      setMessage(err.message)
    } finally {
      setBusy(false)
    }
  }

  async function remove(item) {
    try {
      await deletePicture(item.id)
      setItems((current) => current.filter((i) => i.id !== item.id))
      setOpen(null)
    } catch (err) {
      setMessage(err.message)
    }
  }

  return (
    <div className="photo-strip">
      <div className="photo-row">
        {items.map((item) => (
          <button key={item.id} type="button" className="photo-thumb" onClick={() => setOpen(item)} aria-label="View picture">
            <img src={item.thumb_url} alt="" loading="lazy" />
            {item.kind === 'video' ? <span className="photo-play" aria-label="Video">▶</span> : null}
            {item.status === 'pending' ? <span className="photo-tag">In review</span> : null}
            {item.taken_on_site ? <span className="photo-tag on-site">On site</span> : null}
          </button>
        ))}
        {signedIn ? (
          <label className="photo-add">
            {busy ? 'Uploading…' : '+ Add photo'}
            <input type="file" accept="image/jpeg,image/png,image/webp" hidden disabled={busy} onChange={(e) => { add(e.target.files?.[0]); e.target.value = '' }} />
          </label>
        ) : null}
      </div>
      {message ? <p className="photo-note" role="status">{message}</p> : null}
      {open ? (
        <div className="photo-lightbox" role="dialog" aria-label="Picture" onClick={() => setOpen(null)}>
          {open.kind === 'video'
            ? <video src={open.url} poster={open.thumb_url} controls autoPlay loop playsInline onClick={(e) => e.stopPropagation()} />
            : <img src={open.url} alt="" />}
          <div className="photo-lightbox-actions" onClick={(e) => e.stopPropagation()}>
            {open.taken_on_site ? <span>Taken on site</span> : null}
            {open.mine ? <button type="button" onClick={() => remove(open)}>Delete</button> : null}
            <button type="button" onClick={() => setOpen(null)}>Close</button>
          </div>
        </div>
      ) : null}
    </div>
  )
}
