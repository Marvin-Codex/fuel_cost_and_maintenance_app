import { useState } from 'react'

import { downloadMlTripsCsv, fetchMlAccuracy } from '../api/access'

/** Superadmin-only: the anonymised trip dataset and a check of the fuel estimates against the tank. */
export default function SuperAdminMl() {
  const [report, setReport] = useState(null)
  const [error, setError] = useState(null)
  const [busy, setBusy] = useState(false)

  async function run(task) {
    setError(null)
    setBusy(true)
    try { await task() } catch (e) { setError(e.message) } finally { setBusy(false) }
  }

  return (
    <section className="dashboard-content super-admin-content super-admin-page-content">
      <div className="super-admin-hero">
        <div>
          <p className="eyebrow">SUPER ADMIN / ML DATA</p>
          <h1>Fuel model data</h1>
          <p className="super-admin-section-description">Anonymised trip dataset (no names, plates, places or notes) and a check of how close our fuel estimates are to the tank.</p>
        </div>
        <span className="live-pill"><i /> PROTECTED</span>
      </div>
      <section className="panel super-admin-panel wide">
        <div className="panel-title"><h2>Estimate accuracy</h2><b>ML</b></div>
        {report && (
          <div className="super-admin-list">
            <div><span>Trips</span><strong>{report.summary.trips.total} ({report.summary.trips.with_measured_fuel} measured)</strong></div>
            <div><span>Full-tank intervals compared</span><strong>{report.summary.intervals}</strong></div>
            <div><span>Mean error</span><strong>{report.summary.mean_abs_error_percent ?? '—'}{report.summary.mean_abs_error_percent != null ? '%' : ''}</strong></div>
            <div><span>Bias (+ = we overestimate)</span><strong>{report.summary.bias_percent ?? '—'}{report.summary.bias_percent != null ? '%' : ''}</strong></div>
            {Object.entries(report.summary.by_basis).map(([basis, v]) => (
              <div key={basis}><span>Basis: {basis}</span><strong>{v.mean_abs_error_percent}% over {v.intervals}</strong></div>
            ))}
          </div>
        )}
        {error && <p className="super-admin-empty" role="alert">{error}</p>}
        <div className="super-admin-actions">
          <button type="button" disabled={busy} onClick={() => run(async () => setReport(await fetchMlAccuracy()))}>Check estimate accuracy</button>
          <button type="button" disabled={busy} onClick={() => run(downloadMlTripsCsv)}>Download trip dataset (CSV)</button>
        </div>
      </section>
    </section>
  )
}
