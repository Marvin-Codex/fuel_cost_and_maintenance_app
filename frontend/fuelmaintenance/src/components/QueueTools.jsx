import { useEffect, useRef, useState } from 'react'
import './QueueTools.css'

/** Query state for a moderation queue: any change except the page itself goes back to page 1. */
export function useQueryState(initial) {
  const [query, setQuery] = useState({ q: '', filter: '', sort: '', page: 1, ...initial })
  const patch = (changes) => setQuery((cur) => ({ ...cur, page: 1, ...changes }))
  const goto = (page) => setQuery((cur) => ({ ...cur, page }))
  return [query, patch, goto]
}

/** Loads a server-paged list whenever the query changes. `fetcher(query, signal)` must be a stable function. */
export function useServerList(fetcher, query) {
  const [state, setState] = useState({ data: null, loading: true, error: null })
  const [tick, setTick] = useState(0)
  const key = JSON.stringify(query)
  useEffect(() => {
    const controller = new AbortController()
    setState((s) => ({ ...s, loading: true }))
    fetcher(JSON.parse(key), controller.signal)
      .then((data) => setState({ data, loading: false, error: null }))
      .catch((err) => { if (err.name !== 'AbortError') setState((s) => ({ ...s, loading: false, error: err.message })) })
    return () => controller.abort()
  }, [key, tick, fetcher])
  const setItems = (update) => setState((s) => (s.data ? { ...s, data: { ...s.data, results: update(s.data.results) } } : s))
  return {
    data: state.data, items: state.data?.results ?? [], loading: state.loading, error: state.error,
    setItems, setError: (error) => setState((s) => ({ ...s, error })), reload: () => setTick((t) => t + 1),
  }
}

/** Search box (debounced), optional filter dropdowns and a sort dropdown. */
export function QueueBar({ query, onChange, filters = [], sorts = [], placeholder = 'Search…' }) {
  const [text, setText] = useState(query.q)
  const timer = useRef(null)
  function typing(value) {
    setText(value)
    clearTimeout(timer.current)
    timer.current = setTimeout(() => onChange({ q: value.trim() }), 350)
  }
  useEffect(() => () => clearTimeout(timer.current), [])
  return (
    <div className="qt-bar">
      <input type="search" value={text} onChange={(e) => typing(e.target.value)} placeholder={placeholder} aria-label="Search" />
      {filters.map((f) => (
        <select key={f.key} aria-label={f.label} value={query[f.key] ?? ''} onChange={(e) => onChange({ [f.key]: e.target.value })}>
          {f.options.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select>
      ))}
      {sorts.length > 0 && (
        <select aria-label="Sort by" value={query.sort} onChange={(e) => onChange({ sort: e.target.value })}>
          {sorts.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
        </select>
      )}
    </div>
  )
}

export function Pager({ data, onPage }) {
  if (!data || data.pages <= 1) return data ? <p className="qt-count">{data.count} {data.count === 1 ? 'result' : 'results'}</p> : null
  return (
    <nav className="qt-pager" aria-label="Pages">
      <button type="button" className="ghost" disabled={data.page <= 1} onClick={() => onPage(data.page - 1)}>‹ Prev</button>
      <span>Page {data.page} of {data.pages} · {data.count} results</span>
      <button type="button" className="ghost" disabled={data.page >= data.pages} onClick={() => onPage(data.page + 1)}>Next ›</button>
    </nav>
  )
}
