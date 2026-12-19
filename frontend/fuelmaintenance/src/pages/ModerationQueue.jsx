import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import * as mapApi from '../api/map'
import { useSyncStatus } from '../hooks/useSyncStatus'
import * as auth from '../api/auth'
import { useAccess } from '../hooks/useAccess'
import Sidebar from '../components/Sidebar'
import DashboardHeader from '../components/DashboardHeader'
import { useDashboardNavItems, useDashboardTabChange, usePermittedTab } from '../utils/dashboardNav.jsx'
import './Dashboard.css'

function Icon({ children, size = 20 }) {
  return <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{children}</svg>
}

const TABS = [
  { id: 'proposals', label: 'Edit Proposals', icon: <Icon><path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7" /><path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z" /></Icon> },
  { id: 'flags', label: 'Content Flags', icon: <Icon><path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z" /><line x1="4" y1="22" x2="4" y2="15" /></Icon> },
  { id: 'reviews', label: 'Reviews', icon: <Icon><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z" /><polyline points="14 2 14 8 20 8" /><line x1="16" y1="13" x2="8" y2="13" /><line x1="16" y1="17" x2="8" y2="17" /><polyline points="10 9 9 9 8 9" /></Icon> },
]

const PROPOSAL_STATUSES = ['pending', 'accepted', 'rejected']
const FLAG_STATUSES = ['open', 'upheld', 'dismissed']
const REVIEW_STATUSES = ['published', 'pending', 'hidden']

const STATUS_LABELS = {
  pending: 'Pending',
  accepted: 'Accepted',
  rejected: 'Rejected',
  open: 'Open',
  upheld: 'Upheld',
  dismissed: 'Dismissed',
  published: 'Published',
  hidden: 'Hidden',
}

const STATUS_COLORS = {
  pending: '#f59e0b',
  accepted: '#22c55e',
  rejected: '#ef4444',
  open: '#f59e0b',
  upheld: '#3b82f6',
  dismissed: '#6b7280',
  published: '#22c55e',
  hidden: '#6b7280',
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

function ProposalCard({ proposal, onApprove, onReject, onViewPlace, loadingId }) {
  const isLoading = loadingId === proposal.id
  // proposal.place is a UUID string, not an object with .name
  const placeLabel = proposal.place ? `Place (${proposal.place.slice(0, 8)}...)` : 'Unknown Place'
  return (
    <div className="moderation-card">
      <div className="moderation-card-header">
        <div>
          <strong>{placeLabel}</strong>
          <StatusBadge status={proposal.status} />
        </div>
        <small>{formatDate(proposal.server_updated_at)}</small>
      </div>
      <div className="moderation-card-body">
        <p className="proposal-reason">{proposal.reason ?? 'No reason provided'}</p>
        <details className="proposal-changes">
          <summary>Proposed changes ({Object.keys(proposal.changes ?? {}).length})</summary>
          <pre>{JSON.stringify(proposal.changes, null, 2)}</pre>
        </details>
        <div className="moderation-card-meta">
          <span>By: {proposal.proposed_by?.username ?? 'Unknown'}</span>
          {proposal.reviewed_by && <span>Reviewed by: {proposal.reviewed_by?.username ?? 'Unknown'} at {formatDate(proposal.reviewed_at)}</span>}
        </div>
      </div>
      {proposal.status === 'pending' && (
        <div className="moderation-card-actions">
          <button
            type="button"
            className="moderation-btn approve"
            onClick={() => onApprove(proposal.id)}
            disabled={isLoading}
          >
            {isLoading ? 'Approving…' : 'Approve'}
          </button>
          <button
            type="button"
            className="moderation-btn reject"
            onClick={() => onReject(proposal.id)}
            disabled={isLoading}
          >
            {isLoading ? 'Rejecting…' : 'Reject'}
          </button>
        </div>
      )}
      {proposal.status !== 'pending' && (
        <div className="moderation-card-resolution">
          <strong>Resolution:</strong> {proposal.reason ?? 'No reason provided'}
        </div>
      )}
    </div>
  )
}

function FlagCard({ flag, onConfirm, onDismiss, onViewTarget, loadingId }) {
  const isLoading = loadingId === flag.id
  const targetType = flag.target_type === 'place' ? 'Place' :
                     flag.target_type === 'review' ? 'Review' : 'Report'
  return (
    <div className="moderation-card">
      <div className="moderation-card-header">
        <div>
          <strong>{targetType} Flag</strong>
          <StatusBadge status={flag.status} />
        </div>
        <small>{formatDate(flag.server_updated_at)}</small>
      </div>
      <div className="moderation-card-body">
        <p className="flag-reason"><strong>Reason:</strong> {flag.reason}</p>
        {flag.note && <p className="flag-note"><strong>Note:</strong> {flag.note}</p>}
        <div className="moderation-card-meta">
          <span>Flagged by: {flag.flagged_by?.username ?? 'Unknown'}</span>
          {flag.resolution_note && <span>Resolution: {flag.resolution_note}</span>}
        </div>
      </div>
      {flag.status === 'open' && (
        <div className="moderation-card-actions">
          <button
            type="button"
            className="moderation-btn confirm"
            onClick={() => onConfirm(flag.id)}
            disabled={isLoading}
          >
            {isLoading ? 'Confirming…' : 'Confirm'}
          </button>
          <button
            type="button"
            className="moderation-btn dismiss"
            onClick={() => onDismiss(flag.id)}
            disabled={isLoading}
          >
            {isLoading ? 'Dismissing…' : 'Dismiss'}
          </button>
        </div>
      )}
    </div>
  )
}

function ReviewCard({ review, onHide, onRestore, loadingId }) {
  const isLoading = loadingId === review.id
  // review.place is a UUID string, not an object with .name
  const placeLabel = review.place ? `Place (${review.place.slice(0, 8)}...)` : 'Unknown Place'
  return (
    <div className="moderation-card">
      <div className="moderation-card-header">
        <div>
          <strong>Review for {placeLabel}</strong>
          <StatusBadge status={review.status} />
        </div>
        <small>{formatDate(review.server_updated_at)}</small>
      </div>
      <div className="moderation-card-body">
        <div className="review-rating">{'★'.repeat(review.rating)}{'☆'.repeat(5 - review.rating)}</div>
        {review.text && <p className="review-text">{review.text}</p>}
        <div className="moderation-card-meta">
          <span>By: {review.user?.username ?? 'Unknown'}</span>
          {review.visited_verified && <span className="verified-badge">✓ Verified visit</span>}
        </div>
      </div>
      <div className="moderation-card-actions">
        {review.status === 'published' && (
          <button
            type="button"
            className="moderation-btn hide"
            onClick={() => onHide(review.id)}
            disabled={isLoading}
          >
            {isLoading ? 'Hiding…' : 'Hide'}
          </button>
        )}
        {review.status === 'hidden' && (
          <button
            type="button"
            className="moderation-btn restore"
            onClick={() => onRestore(review.id)}
            disabled={isLoading}
          >
            {isLoading ? 'Restoring…' : 'Restore'}
          </button>
        )}
      </div>
    </div>
  )
}

export default function ModerationQueue() {
  const navigate = useNavigate()
  const { state: syncState, pending } = useSyncStatus()
  const user = auth.getStoredUser()
  const { access, isPlatformStaff } = useAccess()
  const [activeTab, setActiveTab] = useState('proposals')
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false)

  // Proposals
  const [proposals, setProposals] = useState([])
  const [proposalsLoading, setProposalsLoading] = useState(true)
  const [proposalsError, setProposalsError] = useState(null)
  const [proposalActionLoading, setProposalActionLoading] = useState(null)

  // Flags
  const [flags, setFlags] = useState([])
  const [flagsLoading, setFlagsLoading] = useState(true)
  const [flagsError, setFlagsError] = useState(null)
  const [flagActionLoading, setFlagActionLoading] = useState(null)

  // Reviews
  const [reviews, setReviews] = useState([])
  const [reviewsLoading, setReviewsLoading] = useState(true)
  const [reviewsError, setReviewsError] = useState(null)
  const [reviewActionLoading, setReviewActionLoading] = useState(null)

  // Load proposals
  useEffect(() => {
    if (activeTab !== 'proposals') return
    let mounted = true
    setProposalsLoading(true)
    mapApi.listProposals({ status: 'pending' })
      .then(data => { if (mounted) { setProposals(data.results ?? data); setProposalsError(null) } })
      .catch(e => { if (mounted) setProposalsError(e.message) })
      .finally(() => { if (mounted) setProposalsLoading(false) })
    return () => { mounted = false }
  }, [activeTab])

  // Load flags
  useEffect(() => {
    if (activeTab !== 'flags') return
    let mounted = true
    setFlagsLoading(true)
    mapApi.listFlags({ status: 'open' })
      .then(data => { if (mounted) { setFlags(data.results ?? data); setFlagsError(null) } })
      .catch(e => { if (mounted) setFlagsError(e.message) })
      .finally(() => { if (mounted) setFlagsLoading(false) })
    return () => { mounted = false }
  }, [activeTab])

  // Load reviews (hidden/pending for moderation)
  useEffect(() => {
    if (activeTab !== 'reviews') return
    let mounted = true
    setReviewsLoading(true)
    // Fetch all reviews for moderation - the ReviewViewSet supports status filtering
    mapApi.listReviewsForModeration({ status: 'pending,hidden' })
      .then(data => {
        if (mounted) {
          // The API should already filter, but we double-check
          const filtered = (data.results ?? data).filter(r => r.status === 'pending' || r.status === 'hidden')
          setReviews(filtered);
          setReviewsError(null)
        }
      })
      .catch(e => { if (mounted) setReviewsError(e.message) })
      .finally(() => { if (mounted) setReviewsLoading(false) })
    return () => { mounted = false }
  }, [activeTab])

  async function handleApproveProposal(id) {
    setProposalActionLoading(id)
    try {
      await mapApi.moderateProposal(id, 'approve')
      setProposals(prev => prev.map(p => p.id === id ? { ...p, status: 'approved' } : p))
    } catch (e) {
      alert(e.message)
    } finally {
      setProposalActionLoading(null)
    }
  }

  async function handleRejectProposal(id) {
    setProposalActionLoading(id)
    try {
      await mapApi.moderateProposal(id, 'reject')
      setProposals(prev => prev.map(p => p.id === id ? { ...p, status: 'rejected' } : p))
    } catch (e) {
      alert(e.message)
    } finally {
      setProposalActionLoading(null)
    }
  }

  async function handleConfirmFlag(id) {
    setFlagActionLoading(id)
    try {
      await mapApi.moderateFlag(id, 'confirm')
      setFlags(prev => prev.map(f => f.id === id ? { ...f, status: 'upheld' } : f))
    } catch (e) {
      alert(e.message)
    } finally {
      setFlagActionLoading(null)
    }
  }

  async function handleDismissFlag(id) {
    setFlagActionLoading(id)
    try {
      await mapApi.moderateFlag(id, 'dismiss')
      setFlags(prev => prev.map(f => f.id === id ? { ...f, status: 'dismissed' } : f))
    } catch (e) {
      alert(e.message)
    } finally {
      setFlagActionLoading(null)
    }
  }

  async function handleHideReview(id) {
    setReviewActionLoading(id)
    try {
      await mapApi.moderateReview(id, 'hide')
      setReviews(prev => prev.map(r => r.id === id ? { ...r, status: 'hidden' } : r))
    } catch (e) {
      alert(e.message)
    } finally {
      setReviewActionLoading(null)
    }
  }

  async function handleRestoreReview(id) {
    setReviewActionLoading(id)
    try {
      await mapApi.moderateReview(id, 'restore')
      setReviews(prev => prev.map(r => r.id === id ? { ...r, status: 'published' } : r))
    } catch (e) {
      alert(e.message)
    } finally {
      setReviewActionLoading(null)
    }
  }

  function signOut() { auth.logout(); navigate('/login') }

  const navItems = useDashboardNavItems()
  const handleTabChange = useDashboardTabChange(navigate, setActiveTab, 'moderation')
  const permittedTab = usePermittedTab()
  const visibleTab = 'moderation'

  return (
    <main className={`dashboard-shell${sidebarCollapsed ? ' sidebar-collapsed' : ''}`}>
      <DashboardHeader
        subtitle="MODERATION QUEUE"
        syncState={syncState}
        pending={pending}
        profileName={user?.username ?? 'Moderator'}
        roleLabel="Moderator"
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
        subtitle="Moderator"
        ariaLabel="Dashboard sections"
        footer={<div className="sidebar-footer-copy"><small>ACTIVE ROLE</small><strong>Moderator</strong></div>}
      />

      <section className="dashboard-content">
        <div className="panel">
          <div className="panel-title">
            <h2>Moderation Queue</h2>
            <div className="moderation-tabs">
              {TABS.map(tab => (
                <button
                  key={tab.id}
                  className={`moderation-tab ${activeTab === tab.id ? 'active' : ''}`}
                  onClick={() => setActiveTab(tab.id)}
                >
                  {tab.icon} {tab.label}
                </button>
              ))}
            </div>
          </div>

          {activeTab === 'proposals' && (
            <div className="moderation-content">
              {proposalsError && <div className="dashboard-notice" role="alert">{proposalsError}</div>}
              {proposalsLoading ? (
                <div className="moderation-loading">Loading proposals…</div>
              ) : proposals.length === 0 ? (
                <div className="moderation-empty">No pending proposals to moderate.</div>
              ) : (
                <div className="moderation-list">
                  {proposals.map(p => (
                    <ProposalCard
                      key={p.id}
                      proposal={p}
                      onApprove={handleApproveProposal}
                      onReject={handleRejectProposal}
                      loadingId={proposalActionLoading}
                    />
                  ))}
                </div>
              )}
            </div>
          )}

          {activeTab === 'flags' && (
            <div className="moderation-content">
              {flagsError && <div className="dashboard-notice" role="alert">{flagsError}</div>}
              {flagsLoading ? (
                <div className="moderation-loading">Loading flags…</div>
              ) : flags.length === 0 ? (
                <div className="moderation-empty">No open flags to moderate.</div>
              ) : (
                <div className="moderation-list">
                  {flags.map(f => (
                    <FlagCard
                      key={f.id}
                      flag={f}
                      onConfirm={handleConfirmFlag}
                      onDismiss={handleDismissFlag}
                      loadingId={flagActionLoading}
                    />
                  ))}
                </div>
              )}
            </div>
          )}

          {activeTab === 'reviews' && (
            <div className="moderation-content">
              {reviewsError && <div className="dashboard-notice" role="alert">{reviewsError}</div>}
              {reviewsLoading ? (
                <div className="moderation-loading">Loading reviews…</div>
              ) : reviews.length === 0 ? (
                <div className="moderation-empty">No reviews requiring moderation.</div>
              ) : (
                <div className="moderation-list">
                  {reviews.map(r => (
                    <ReviewCard
                      key={r.id}
                      review={r}
                      onHide={handleHideReview}
                      onRestore={handleRestoreReview}
                      loadingId={reviewActionLoading}
                    />
                  ))}
                </div>
              )}
            </div>
          )}
        </div>
      </section>
    </main>
  )
}