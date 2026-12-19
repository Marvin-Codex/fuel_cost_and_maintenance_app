import { Suspense, lazy, useEffect, useState } from 'react'
import { Navigate, Route, Routes, useLocation, useNavigate } from 'react-router-dom'
import { hasSession, getStoredUser } from './api/auth'
import Landing from './pages/Landing'
import { SkeletonCard } from './components/ui/Feedback'

// Route-level code splitting: heavy/authenticated pages load on demand so the
// public landing shell stays small on slow mobile connections.
const Login = lazy(() => import('./pages/Login'))
const Register = lazy(() => import('./pages/Register'))
const Dashboard = lazy(() => import('./pages/Dashboard'))
const CommunityMap = lazy(() => import('./pages/CommunityMap'))
const SuperAdminManage = lazy(() => import('./pages/SuperAdminManage'))
const ModerationQueue = lazy(() => import('./pages/ModerationQueue'))
const HazardReports = lazy(() => import('./pages/HazardReports'))
const UserTrust = lazy(() => import('./pages/UserTrust'))

/** Placeholder shown while a lazy route chunk downloads. */
function RouteFallback() {
  return (
    <div className="fm-route-fallback" aria-busy="true" aria-live="polite">
      <span className="sr-only">Loading…</span>
      <div className="fm-route-fallback-grid">
        <SkeletonCard />
        <SkeletonCard />
        <SkeletonCard />
      </div>
    </div>
  )
}

/** Public marketing pages that do not require authentication. */
const PUBLIC_PATHS = ['/', '/login', '/register']

function UseAuthRedirect() {
  const navigate = useNavigate()
  const location = useLocation()

  useEffect(() => {
    // Never redirect users already on a public page.
    if (PUBLIC_PATHS.includes(location.pathname)) return
    if (!hasSession()) {
      // Store the intended destination so we can redirect after login
      const intended = location.pathname + (location.search ? location.search : '')
      // Save intended destination to sessionStorage so it persists across refresh
      try { sessionStorage.setItem('intended_destination', intended) } catch {}
      navigate('/login', { replace: true })
    }
  }, [navigate, location.pathname, location.search])

  return true
}

/** Protected route that checks authentication before rendering. */
function PrivateRoute({ element, ...rest }) {
  const [isAuthenticated, setIsAuthenticated] = useState(null)
  const location = useLocation()

  useEffect(() => {
    setIsAuthenticated(hasSession())
  }, [])

  if (isAuthenticated === null) return null // showing nothing while checking

  if (!isAuthenticated) {
    // Store the intended destination so we can redirect after login
    try { sessionStorage.setItem('intended_destination', location.pathname + location.search) } catch {}
    return <Navigate to="/login" replace />
  }

  return element
}

/** Check if user has a specific permission from cached access snapshot. */
function hasPermissionFromSnapshot(permissionCode) {
  try {
    const snapshot = JSON.parse(localStorage.getItem('fuelmaintenance.accessSnapshot') || '{}')
    const workspaces = snapshot.workspaces || []
    const activeWorkspaceId = localStorage.getItem('fuelmaintenance.activeWorkspace')

    // Find the active workspace entry
    const activeEntry = activeWorkspaceId
      ? workspaces.find(w => w.workspace?.id === activeWorkspaceId)
      : workspaces.find(w => w.workspace?.kind === 'personal') || workspaces[0]

    if (!activeEntry) return false

    const permissions = new Set(activeEntry.permissions || [])
    return permissions.has(permissionCode)
  } catch {
    return false
  }
}

/** Check if user is superuser from cached access snapshot. */
function isSuperuserFromSnapshot() {
  try {
    const snapshot = JSON.parse(localStorage.getItem('fuelmaintenance.accessSnapshot') || '{}')
    if (snapshot.is_superuser) return true
    // Fallback to stored user data (for legacy sessions)
    const storedUser = getStoredUser()
    return Boolean(storedUser?.is_superuser)
  } catch {
    return false
  }
}

/** Check if user is staff from cached access snapshot. */
function isStaffFromSnapshot() {
  try {
    const snapshot = JSON.parse(localStorage.getItem('fuelmaintenance.accessSnapshot') || '{}')
    if (snapshot.is_staff) return true
    // Fallback to stored user data (for legacy sessions)
    const storedUser = getStoredUser()
    return Boolean(storedUser?.is_staff)
  } catch {
    return false
  }
}

/** Moderation route - requires workspace moderation permissions (places.proposal.moderate or places.flag.moderate). */
function ModerationRoute({ element, ...rest }) {
  const [isAuthorized, setIsAuthorized] = useState(null)
  const location = useLocation()

  useEffect(() => {
    const isSuperuser = isSuperuserFromSnapshot()
    const isStaff = isStaffFromSnapshot()
    // Also allow if user has workspace moderation permissions
    const hasModerationPerm = hasPermissionFromSnapshot('places.proposal.moderate') || hasPermissionFromSnapshot('places.flag.moderate')
    setIsAuthorized(hasSession() && (isSuperuser || isStaff || hasModerationPerm))
  }, [])

  if (isAuthorized === null) return null

  if (!isAuthorized) {
    return <Navigate to="/dashboard" replace />
  }

  return element
}

/** Report route - requires workspace places.report.view permission. */
function ReportRoute({ element, ...rest }) {
  const [isAuthorized, setIsAuthorized] = useState(null)
  const location = useLocation()

  useEffect(() => {
    const isSuperuser = isSuperuserFromSnapshot()
    const isStaff = isStaffFromSnapshot()
    // Also allow if user has workspace report view permission
    const hasReportViewPerm = hasPermissionFromSnapshot('places.report.view')
    setIsAuthorized(hasSession() && (isSuperuser || isStaff || hasReportViewPerm))
  }, [])

  if (isAuthorized === null) return null

  if (!isAuthorized) {
    return <Navigate to="/dashboard" replace />
  }

  return element
}

/** Super admin route that checks both authentication and superuser status. */
function SuperAdminRoute({ element, ...rest }) {
  const [isSuperuser, setIsSuperuser] = useState(null)

  useEffect(() => {
    setIsSuperuser(Boolean(getStoredUser()?.is_superuser))
  }, [])

  if (isSuperuser === null) return null // showing nothing while checking

  if (!isSuperuser) {
    return <Navigate to="/dashboard" replace />
  }

  return element
}

/** Public marketing pages and authenticated application routes. */
export default function App() {
  return (
    <Suspense fallback={<RouteFallback />}>

      {/* Intended destination handler - check auth on mount and redirect if needed */}
      <UseAuthRedirect />

      <Routes>
        <Route path="/" element={<Landing />} />
        <Route path="/login" element={<Login />} />
        <Route path="/register" element={<Register />} />

        {/* Protected dashboard route - redirects to login if no session */}
        <Route path="/dashboard" element={<PrivateRoute element={<Dashboard />} />} />

        {/* Community Map route */}
        <Route path="/map" element={<PrivateRoute element={<CommunityMap />} />} />

              {/* Moderation queue - for trusted/expert users with moderation permissions */}
        <Route path="/moderation" element={<ModerationRoute element={<ModerationQueue />} />} />

              {/* Hazard Reports - requires places.report.view permission */}
              <Route path="/hazards" element={<ReportRoute element={<HazardReports />} />} />

        {/* Super admin route - only for platform superusers */}
        <Route path="/super-admin/:resource?" element={<SuperAdminRoute element={<SuperAdminManage />} />} />

              {/* User Trust page - requires places.report.view permission */}
              <Route path="/trust" element={<ReportRoute element={<UserTrust />} />} />

        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Suspense>
  )
}

