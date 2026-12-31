import { useEffect, useRef } from 'react'
import './DetailsDialog.css'

/** Read-only details popup: a list of label/value rows with optional action buttons. */
export default function DetailsDialog({ title, subtitle, rows, actions = [], onClose }) {
  const ref = useRef(null)
  useEffect(() => {
    const dialog = ref.current
    if (dialog && !dialog.open) dialog.showModal()
  }, [])
  const shown = rows.filter((row) => row && row.value !== null && row.value !== undefined && row.value !== '')
  return (
    <dialog ref={ref} className="dd-dialog" onClose={onClose} onClick={(e) => { if (e.target === ref.current) ref.current.close() }}>
      <div className="dd-body">
        <header>
          <div>
            <h3>{title}</h3>
            {subtitle ? <small>{subtitle}</small> : null}
          </div>
          <button type="button" className="dd-x" aria-label="Close" onClick={() => ref.current?.close()}>×</button>
        </header>
        <dl>
          {shown.map((row) => (
            <div key={row.label}>
              <dt>{row.label}</dt>
              <dd>{row.value}</dd>
            </div>
          ))}
        </dl>
        {actions.length ? (
          <footer>
            {actions.map((action) => (
              <button key={action.label} type="button" className={action.danger ? 'danger' : ''} onClick={() => { ref.current?.close(); action.onClick() }}>{action.label}</button>
            ))}
          </footer>
        ) : null}
      </div>
    </dialog>
  )
}
