import { useEffect, useState } from 'react'
import * as mapApi from '../api/map'
import * as auth from '../api/auth'
import { useNavigate } from 'react-router-dom'
import { useAccess } from '../hooks/useAccess'
import DashboardHeader from '../components/DashboardHeader'
import Sidebar from '../components/Sidebar'
import { useSyncStatus } from '../hooks/useSyncStatus'
import { useDashboardNavItems, useDashboardTabChange, usePermittedTab } from '../utils/dashboardNav.jsx'
import './Dashboard.css'

const TRUST_LEVELS = [
  { level: 0, name: 'New Contributor', color: '#94a3b8', description: 'Just getting started. Places and edits go through moderation.', icon: <><circle cx="12" cy="12" r="10" /><path d="M12 8v4M12 16h.01" /></> },
  { level: 1, name: 'Trusted Contributor', color: '#22c55e', description: '3+ approved contributions. Can moderate proposals and flags.', icon: <><circle cx="12" cy="12" r="10" /><path d="M9 12l2 2 4-4" /></> },
  { level: 2, name: 'Expert Curator', color: '#f59e0b', description: '20+ approved contributions, 30-day account, no upheld flags. Direct publishing, full moderation.', icon: <><circle cx="12" cy="12" r="10" /><path d="M12 6v6l4 2" /></> },
]

function getLevelInfo(level) {
  return TRUST_LEVELS.find(l => l.level === level) || TRUST_LEVELS[0]
}

function StatusBadge({ children, className }) {
  return <span className={`status-badge ${className}`}>{children}</span>
}

function TrustCard({ trust, currentUserId, isSuperAdmin }) {
  const levelInfo = getLevelInfo(trust.level)
  const isOwn = trust.user?.id === currentUserId

  return (
    <div className="trust-card">
      <div className="trust-header">
        <div className="trust-avatar" style={{ backgroundColor: levelInfo.color }}>
          {levelInfo.icon}
        </div>
        <div className="trust-info">
          <h3>{trust.user?.username ?? 'Unknown User'}</h3>
          <p className="trust-email">{trust.user?.email ?? ''}</p>
        </div>
        <div className="trust-level-badge" style={{ backgroundColor: levelInfo.color }}>
          {levelInfo.name}
        </div>
      </div>

      <div className="trust-stats">
        <div className="trust-stat">
          <span className="stat-value">{trust.approved_count}</span>
          <span className="stat-label">Approved</span>
        </div>
        <div className="trust-stat">
          <span className="stat-value">{trust.rejected_count}</span>
          <span className="stat-label">Rejected</span>
        </div>
        <div className="trust-stat">
          <span className="stat-value">{trust.upheld_flags_count}</span>
          <span className="stat-label">Upheld Flags</span>
        </div>
        {trust.suspended_until && (
          <div className="trust-stat suspended">
            <span className="stat-value">Suspended</span>
            <span className="stat-label">Until {new Date(trust.suspended_until).toLocaleDateString()}</span>
          </div>
        )}
      </div>

      <div className="trust-progress">
        <div className="progress-info">
          <span>Progress to next level</span>
          {trust.level < 2 && <span>{getNextLevelRequirements(trust)}</span>}
        </div>
        <div className="progress-bar">
          <div
            className="progress-fill"
            style={{
              width: `${getProgressPercent(trust)}%`,
              backgroundColor: levelInfo.color
            }}
          />
        </div>
      </div>

      {isSuperAdmin && !isOwn && (
        <div className="trust-actions">
          <button className="action-btn secondary" onClick={() => window.open(`/super-admin/users/${trust.user?.id}`, '_blank')}>
            Manage User
          </button>
        </div>
      )}

      {!isSuperAdmin && isOwn && (
        <div className="trust-description">
          <h4>What this means for you:</h4>
          <p>{levelInfo.description}</p>
          {trust.level === 0 && <p className="hint">Contribute 3 approved places or edits to reach Trusted Contributor.</p>}
          {trust.level === 1 && <p className="hint">Reach 20 approved contributions with no upheld flags and 30-day account age to become Expert Curator.</p>}
        </div>
      )}
    </div>
  )
}

function getProgressPercent(trust) {
  if (trust.level >= 2) return 100
  if (trust.level === 0) return Math.min((trust.approved_count / 3) * 100, 100)
  if (trust.level === 1) return Math.min((trust.approved_count / 20) * 100, 100)
  return 0
}

function getNextLevelRequirements(trust) {
  if (trust.level >= 2) return 'Maximum level reached'
  if (trust.level === 0) return `${3 - trust.approved_count} more approved contributions needed`
  if (trust.level === 1) return `${20 - trust.approved_count} more approved contributions needed`
  return ''
}

export default function UserTrust() {
  const navigate = useNavigate()
  const { state: syncState, pending } = useSyncStatus()
  const user = auth.getStoredUser()
  const { access } = useAccess()
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false)
  const [activeTab, setActiveTab] = useState('overview')
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)
  const [trustData, setTrustData] = useState(null)
  const [allTrust, setAllTrust] = useState([])
  const [viewMode, setViewMode] = useState('mine') // 'mine' or 'all'
  const [search, setSearch] = useState('')

  const isSuperAdmin = user?.is_superuser

  useEffect(() => {
    if (!user) { navigate('/login', { replace: true }); return }
    loadTrust()
  }, [user, viewMode])

  async function loadTrust() {
    setLoading(true)
    setError(null)
    try {
      if (viewMode === 'all' && isSuperAdmin) {
        const data = await mapApi.listAllUserTrust()
        setAllTrust(data.results ?? data ?? [])
      } else {
        const data = await mapApi.fetchUserTrust()
        setTrustData(data)
      }
    } catch (e) {
      setError(e.message)
    } finally {
      setLoading(false)
    }
  }

  function signOut() { auth.logout(); navigate('/login') }

  const filteredTrust = allTrust.filter(t =>
    t.user?.username?.toLowerCase().includes(search.toLowerCase()) ||
    t.user?.email?.toLowerCase().includes(search.toLowerCase())
  )

  const navItems = useDashboardNavItems()
  const handleTabChange = useDashboardTabChange(navigate, setActiveTab, 'trust')
  const permittedTab = usePermittedTab()
  const visibleTab = 'trust'

  return (
    <main className={`dashboard-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
      <DashboardHeader
        subtitle="USER TRUST"
        syncState={syncState}
        pending={pending}
        profileName={user?.username ?? 'User'}
        roleLabel={user?.is_superuser ? 'Super Admin' : 'Member'}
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
        subtitle={user?.is_superuser ? 'Super Admin' : 'Member'}
        ariaLabel="Dashboard sections"
        footer={<div className="sidebar-footer-copy"><small>ACTIVE ROLE</small><strong>{user?.is_superuser ? 'Super Admin' : 'Member'}</strong></div>}
      />
      <section className="dashboard-content">
        <div className="dashboard-hero">
          <div>
            <p className="eyebrow">COMMUNITY / TRUST LEVELS</p>
            <h1>User Trust &amp; Reputation</h1>
            <p className="dashboard-hero-description">
              {viewMode === 'mine'
                ? 'Your trust level determines what you can do on the community map. Higher levels unlock direct publishing and moderation abilities.'
                : 'View all user trust levels. Super Admin only.'}
            </p>
          </div>
          {isSuperAdmin && (
            <div className="view-toggle">
              <button
                className={viewMode === 'mine' ? 'active' : ''}
                onClick={() => setViewMode('mine')}
              >
                My Trust
              </button>
              <button
                className={viewMode === 'all' ? 'active' : ''}
                onClick={() => setViewMode('all')}
              >
                All Users
              </button>
            </div>
          )}
        </div>

        {error && <div className="dashboard-notice" role="alert">{error}</div>}

        {loading ? (
          <div className="loading">Loading trust data…</div>
        ) : viewMode === 'mine' ? (
          trustData && <TrustCard trust={trustData} currentUserId={user.id} isSuperAdmin={isSuperAdmin} />
        ) : (
          <div className="trust-list-page">
            {isSuperAdmin && (
              <div className="trust-search">
                <input
                  type="text"
                  placeholder="Search users by name or email…"
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                />
              </div>
            )}
            <div className="trust-grid">
              {filteredTrust.length ? filteredTrust.map(trust => (
                <TrustCard
                  key={trust.id ?? trust.user?.id}
                  trust={trust}
                  currentUserId={user.id}
                  isSuperAdmin={isSuperAdmin}
                />
              )) : (
                <p className="empty-state">No trust records found.</p>
              )}
            </div>
            {/* Trust Level Legend */}
            <div className="trust-legend">
              <h4>Trust Level Guide</h4>
              <div className="legend-items">
                {TRUST_LEVELS.map(level => (
                  <div key={level.level} className="legend-item">
                    <span className="legend-color" style={{ backgroundColor: level.color }} />
                    <div>
                      <strong>{level.name}</strong>
                      <small>{level.description}</small>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}
      </section>
    </main>
  )
}