import { useEffect, useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { getLegalDocument, getLegalIndex } from '../api/auth'
import { APP_NAME } from '../config/brand'
import ThemeToggle from '../components/ui/ThemeToggle'
import './Legal.css'

/** Groups consecutive "- " lines into one bullet list; everything else is a paragraph. */
function Body({ lines }) {
  const blocks = []
  for (const line of lines) {
    if (line.startsWith('- ')) {
      const last = blocks[blocks.length - 1]
      if (last?.list) last.list.push(line.slice(2))
      else blocks.push({ list: [line.slice(2)] })
    } else blocks.push({ text: line })
  }
  return blocks.map((b, i) => (b.list
    ? <ul key={i}>{b.list.map((item, j) => <li key={j}>{item}</li>)}</ul>
    : <p key={i}>{b.text}</p>))
}

/** Public legal pages: Terms of Service, Privacy Policy, Community Guidelines. No sign-in needed. */
export default function Legal() {
  const { slug } = useParams()
  const [index, setIndex] = useState(null)
  const [doc, setDoc] = useState(null)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    getLegalIndex().then((d) => { if (alive) setIndex(d) }).catch((e) => { if (alive) setError(e.message) })
    return () => { alive = false }
  }, [])

  useEffect(() => {
    if (!slug) return undefined
    let alive = true
    getLegalDocument(slug).then((d) => { if (alive) { setDoc(d); setError(''); document.title = `${d.title} · ${APP_NAME}` } })
      .catch((e) => { if (alive) { setDoc(null); setError(e.message) } })
    window.scrollTo?.(0, 0)
    return () => { alive = false }
  }, [slug])

  if (!slug) return <Navigate to="/legal/terms" replace />
  const current = doc && doc.slug === slug ? doc : null

  return (
    <main className="lg-page">
      <header className="lg-top">
        <Link to="/" className="lg-brand">{APP_NAME}</Link>
        <ThemeToggle />
      </header>
      <div className="lg-shell">
        <nav className="lg-nav" aria-label="Legal documents">
          {(index?.documents ?? []).map((d) => (
            <Link key={d.slug} to={`/legal/${d.slug}`} className={d.slug === slug ? 'is-active' : ''} aria-current={d.slug === slug ? 'page' : undefined}>{d.title}</Link>
          ))}
        </nav>
        <article className="lg-doc">
          {error && !current ? <p className="lg-error" role="alert">{error}</p> : null}
          {!current && !error ? <p className="lg-muted">Loading…</p> : null}
          {current ? (
            <>
              <h1>{current.title}</h1>
              <p className="lg-muted">Version {current.version} · last updated {current.updated}</p>
              <p className="lg-lead">{current.summary}</p>
              {current.sections.map((s) => (
                <section key={s.heading}>
                  <h2>{s.heading}</h2>
                  <Body lines={s.body} />
                </section>
              ))}
            </>
          ) : null}
        </article>
      </div>
    </main>
  )
}
