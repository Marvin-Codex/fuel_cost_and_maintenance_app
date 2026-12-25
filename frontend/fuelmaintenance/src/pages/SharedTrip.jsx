import { useEffect, useMemo, useState } from 'react'
import { useParams } from 'react-router-dom'
import { getSharedTrip } from '../api/trips'
import TripReplay from '../components/ui/TripReplay'

/** Public read-only replay of one shared trip. Shows only what the owner chose to share. */
export default function SharedTrip() {
  const { token } = useParams()
  const [data, setData] = useState(null)
  const [error, setError] = useState(null)

  useEffect(() => {
    let cancelled = false
    getSharedTrip(token).then((d) => { if (!cancelled) setData(d) }).catch((e) => { if (!cancelled) setError(e.message) })
    return () => { cancelled = true }
  }, [token])

  useEffect(() => {
    const meta = document.createElement('meta')
    meta.name = 'robots'; meta.content = 'noindex'
    document.head.appendChild(meta)
    return () => meta.remove()
  }, [])

  const trip = useMemo(() => (data ? { id: 'shared', ...data.trip } : null), [data])

  return (
    <main style={{ maxWidth: 980, margin: '0 auto', padding: '16px' }}>
      <h1 style={{ fontSize: 18, margin: '0 0 8px' }}>Shared trip</h1>
      {error && <p role="alert">{error}</p>}
      {!error && !data && <p>Loading…</p>}
      {data && (
        <>
          <p style={{ fontSize: 12, opacity: 0.75, margin: '0 0 8px' }}>
            Read-only link · expires {new Date(data.expires_at).toLocaleString('en-UG')}
            {data.trimmed ? ' · the start and end of the route are hidden for privacy' : ''}
          </p>
          <TripReplay trip={trip} preloaded={data} />
        </>
      )}
    </main>
  )
}
