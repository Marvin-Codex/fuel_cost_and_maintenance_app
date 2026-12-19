import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import * as mapApi from '../api/map'
import { useAccess } from '../hooks/useAccess'
import DashboardHeader from '../components/DashboardHeader'
import Sidebar from '../components/Sidebar'
import { useSyncStatus } from '../hooks/useSyncStatus'
import * as auth from '../api/auth'
import { useDashboardNavItems, useDashboardTabChange, usePermittedTab } from '../utils/dashboardNav.jsx'
import './Dashboard.css'

const STATUS_LABELS = {
  active: 'Active',
  expired: 'Expired',
  hidden: 'Hidden',
}

const STATUS_COLORS = {
  active: '#22c55e',
  expired: '#6b7280',
  hidden: '#ef4444',
}

const SEVERITY_LABELS = {
  1: 'Low',
  2: 'Medium',
  3: 'High',
}

const SEVERITY_COLORS = {
  1: '#22c55e',
  2: '#f59e0b',
  3: '#ef4444',
}

function formatDate(iso) {
  if (!iso) return '—'
  try {
    return new Date(iso).toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'short' })
  } catch {
    return iso
  }
}

function StatusBadge({ status }) {
  const label = STATUS_LABELS[status] ?? status
  const color = STATUS_COLORS[status] ?? '#6b7280'
  return (
    <span style={{
      padding: '2px 8px',
      borderRadius: 999,
      fontSize: '0.6875rem',
      fontWeight: 600,
      textTransform: 'uppercase',
      background: `${color}20`,
      color,
      border: `1px solid ${color}40`,
    }}>
    {label}
  </span>
  )
}

function SeverityBadge({ severity }) {
  const label = SEVERITY_LABELS[severity] ?? severity
  const color = SEVERITY_COLORS[severity] ?? '#6b7280'
  return (
    <span style={{
      padding: '2px 8px',
      borderRadius: 999,
      fontSize: '0.6875rem',
      fontWeight: 600,
      textTransform: 'uppercase',
      background: `${color}20`,
      color,
      border: `1px solid ${color}40`,
    }}>
    {label}
  </span>
  )
}

function HazardReportCard({ report, onConfirm, onDismiss, onViewMap, loadingId }) {
  const isLoading = loadingId === report.id
  // report.report_type is a nested object with .name, .type_key, .icon
  const reportTypeName = report.report_type?.name ?? report.report_type_id ?? 'Unknown'
  return (
    <div className="moderation-card hazard-card">
      <div className="moderation-card-header">
        <div>
          <strong>{reportTypeName}</strong>
          <StatusBadge status={report.status} />
        </div>
        <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
          <SeverityBadge severity={report.severity ?? 1} />
          <small>{formatDate(report.created_at)}</small>
        </div>
      </div>

      <div className="moderation-card-body">
        {report.note && <p className="hazard-description">{report.note}</p>}

        <div className="hazard-meta-grid">
          <div className="hazard-meta-item">
            <span className="hazard-meta-label">Type</span>
            <span>{reportTypeName}</span>
          </div>
          <div className="hazard-meta-item">
            <span className="hazard-meta-label">Location</span>
            <span>{report.lat?.toFixed(6)}, {report.lng?.toFixed(6)}</span>
          </div>
          <div className="hazard-meta-item">
            <span className="hazard-meta-label">Reported by</span>
            <span>{report.created_by?.username ?? 'Anonymous'}</span>
          </div>
          <div className="hazard-meta-item">
            <span className="hazard-meta-label">Votes</span>
            <span>{report.confirmations ?? 0} confirm / {report.dismissals ?? 0} dismiss</span>
          </div>
          <div className="hazard-meta-item">
            <span className="hazard-meta-label">Radius</span>
            <span>{report.radius_m}m</span>
          </div>
          <div className="hazard-meta-item">
            <span className="hazard-meta-label">Expires</span>
            <span>{formatDate(report.expires_at)}</span>
          </div>
        </div>

        {report.resolution_note && (
          <div className="hazard-resolution">
            <strong>Resolution:</strong> {report.resolution_note}
          </div>
        )}
      </div>

      {(report.status === 'active' || report.status === 'expired') && (
        <div className="moderation-card-actions">
          {report.status === 'active' && (
            <>
              <button
                type="button"
                className="moderation-btn confirm"
                onClick={() => onConfirm(report.id)}
                disabled={isLoading}
              >
                {isLoading ? 'Confirming…' : 'Confirm'}
              </button>
              <button
                type="button"
                className="moderation-btn dismiss"
                onClick={() => onDismiss(report.id)}
                disabled={isLoading}
              >
                {isLoading ? 'Dismissing…' : 'Dismiss'}
              </button>
            </>
          )}
          {report.status !== 'hidden' && (
            <button
              type="button"
              className="moderation-btn view-map"
              onClick={() => onViewMap(report)}
              disabled={isLoading}
            >
              View on Map
            </button>
          )}
        </div>
      )}

      {report.status === 'hidden' && (
        <div className="moderation-card-resolution hidden">
          This report was hidden.
        </div>
      )}
      {report.status === 'expired' && (
        <div className="moderation-card-resolution expired">
          This report has expired.
        </div>
      )}
    </div>
  )
}

function CreateHazardModal({ isOpen, onClose, onSubmit }) {
  if (!isOpen) return null

  const [form, setForm] = useState({
    note: '',
    report_type_id: 'danger',
    severity: 2,
    lat: '',
    lng: '',
  })
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)

  // These would ideally come from the API, but for now use defaults matching seed data
  const categories = [
    { value: 'danger', label: 'Danger / Hazard' },
    { value: 'accident', label: 'Accident' },
    { value: 'traffic', label: 'Traffic' },
    { value: 'roadwork', label: 'Roadwork' },
    { value: 'closure', label: 'Road Closure' },
    { value: 'flood', label: 'Flood' },
    { value: 'police', label: 'Police' },
    { value: 'hazard', label: 'Other Hazard' },
  ]

  const handleSubmit = async (e) => {
    e.preventDefault()
    setLoading(true)
    setError(null)

    try {
      await onSubmit({
        note: form.note,
        report_type_id: form.report_type_id,
        severity: form.severity,
        lat: parseFloat(form.lat),
        lng: parseFloat(form.lng),
      })
      onClose()
    } catch (e) {
      setError(e.message)
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal hazard-modal" onClick={e => e.stopPropagation()}>
        <div className="modal-header">
          <h3>Report Hazard</h3>
          <button type="button" className="modal-close" onClick={onClose} aria-label="Close">×</button>
        </div>
        <form onSubmit={handleSubmit}>
          {error && <div className="modal-error">{error}</div>}

          <div className="form-group">
            <label>Report Type <span className="required">*</span></label>
            <select
              value={form.report_type_id}
              onChange={e => setForm({ ...form, report_type_id: e.target.value })}
              required
            >
              {categories.map(c => <option key={c.value} value={c.value}>{c.label}</option>)}
            </select>
          </div>

          <div className="form-group">
            <label>Note</label>
            <textarea
              value={form.note}
              onChange={e => setForm({ ...form, note: e.target.value })}
              placeholder="Describe the hazard, any workarounds, etc."
              rows={3}
            />
          </div>

          <div className="form-row">
            <div className="form-group">
              <label>Severity</label>
              <select
                value={form.severity}
                onChange={e => setForm({ ...form, severity: parseInt(e.target.value) })}
              >
                <option value="1">Low</option>
                <option value="2">Medium</option>
                <option value="3">High</option>
              </select>
            </div>

            <div className="form-group">
              <label>Radius (meters)</label>
              <input
                type="number"
                min="10"
                max="10000"
                value={form.radius_m ?? 200}
                onChange={e => setForm({ ...form, radius_m: parseInt(e.target.value) || 200 })}
                placeholder="200"
              />
            </div>
          </div>

          <div className="form-row">
            <div className="form-group">
              <label>Latitude <span className="required">*</span></label>
              <input
                type="number"
                step="0.000001"
                value={form.lat}
                onChange={e => setForm({ ...form, lat: e.target.value })}
                placeholder="-1.2921"
                required
              />
            </div>

            <div className="form-group">
              <label>Longitude <span className="required">*</span></label>
              <input
                type="number"
                step="0.000001"
                value={form.lng}
                onChange={e => setForm({ ...form, lng: e.target.value })}
                placeholder="36.8219"
                required
              />
            </div>
          </div>

          <div className="modal-actions">
            <button type="button" className="modal-btn secondary" onClick={onClose} disabled={loading}>Cancel</button>
            <button type="submit" className="modal-btn primary" disabled={loading}>
              {loading ? 'Submitting…' : 'Submit Report'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}

export default function HazardReports() {
  const navigate = useNavigate()
  const { state: syncState, pending } = useSyncStatus()
  const user = auth.getStoredUser()
  const { access } = useAccess()
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false)
  const [activeTab, setActiveTab] = useState('overview')

  const [reports, setReports] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [actionLoading, setActionLoading] = useState(null)
  const [createModalOpen, setCreateModalOpen] = useState(false)
  const [filters, setFilters] = useState({ status: 'active', report_type_id: '' })

  useEffect(() => {
    let mounted = true
    setLoading(true)
    mapApi.listHazardReports(filters)
      .then(data => {
        if (mounted) {
          setReports(data.results ?? data);
          setError(null)
        }
      })
      .catch(e => { if (mounted) setError(e.message) })
      .finally(() => { if (mounted) setLoading(false) })
    return () => { mounted = false }
  }, [filters])

  async function handleConfirm(id) {
    setActionLoading(id)
    try {
      await mapApi.voteHazardReport(id, 'confirm')
      setReports(prev => prev.map(r => r.id === id ? { ...r, status: 'active', confirmations: (r.confirmations ?? 0) + 1 } : r))
    } catch (e) {
      alert(e.message)
    } finally {
      setActionLoading(null)
    }
  }

  async function handleDismiss(id) {
    setActionLoading(id)
    try {
      await mapApi.voteHazardReport(id, 'dismiss')
      setReports(prev => prev.map(r => r.id === id ? { ...r, status: 'hidden', dismissals: (r.dismissals ?? 0) + 1 } : r))
    } catch (e) {
      alert(e.message)
    } finally {
      setActionLoading(null)
    }
  }

  function handleViewMap(report) {
    // Navigate to community map centered on this hazard
    navigate(`/map?lat=${report.lat}&lng=${report.lng}&zoom=15`)
  }

  async function handleCreateReport(data) {
    await mapApi.createHazardReport(data)
    // Refresh list
    const fresh = await mapApi.listHazardReports(filters)
    setReports(fresh.results ?? fresh)
  }

  function signOut() { auth.logout(); navigate('/login') }

  const navItems = useDashboardNavItems()
  const handleTabChange = useDashboardTabChange(navigate, setActiveTab, 'hazards')
  const permittedTab = usePermittedTab()
  const visibleTab = 'hazards'

  return (
    <main className={`dashboard-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
      <DashboardHeader
        subtitle="HAZARD REPORTS"
        syncState={syncState}
        pending={pending}
        profileName={user?.username ?? 'User'}
        roleLabel="Community Member"
        profilePath="/dashboard"
        onSignOut={signOut}
      />
      <Sidebar
        items={navItems}
        activeTab={visibleTab}
        onTabChange={handleTabChange}
        collapsed={sidebarCollapsed}
        onCollapsedChange={setSidebarCollapsed}
        title="SECTIONS"
        subtitle="Community Member"
        ariaLabel="Dashboard sections"
        footer={<div className="sidebar-footer-copy"><small>ACTIVE ROLE</small><strong>Community Member</strong></div>}
      />

      <section className="dashboard-content">
        <div className="panel">
          <div className="panel-title">
            <h2>Road Hazard Reports</h2>
            <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
              <select
                value={filters.status}
                onChange={e => setFilters({ ...filters, status: e.target.value })}
                style={{ padding: '6px 10px', borderRadius: 4, fontSize: '0.875rem' }}
              >
                <option value="active">Active</option>
                <option value="expired">Expired</option>
                <option value="hidden">Hidden</option>
                <option value="">All</option>
              </select>
              <button
                type="button"
                className="fm-map-btn-primary"
                onClick={() => setCreateModalOpen(true)}
              >
                + Report Hazard
              </button>
            </div>
          </div>

          {error && <div className="dashboard-notice" role="alert">{error}</div>}

          {loading ? (
            <div className="moderation-loading">Loading hazard reports…</div>
          ) : reports.length === 0 ? (
            <div className="moderation-empty">No hazard reports found for this filter.</div>
          ) : (
            <div className="moderation-list">
              {reports.map(r => (
                <HazardReportCard
                  key={r.id}
                  report={r}
                  onConfirm={handleConfirm}
                  onDismiss={handleDismiss}
                  onViewMap={handleViewMap}
                  loadingId={actionLoading}
                />
              ))}
            </div>
          )}
        </div>
      </section>

      <CreateHazardModal
        isOpen={createModalOpen}
        onClose={() => setCreateModalOpen(false)}
        onSubmit={handleCreateReport}
      />
    </main>
  )
}