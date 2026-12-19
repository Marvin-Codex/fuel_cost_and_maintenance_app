import { useAccess } from '../hooks/useAccess'

function Icon({ children, size = 20 }) {
  return <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{children}</svg>
}

/**
 * Returns the shared dashboard navigation items with permission checks from useAccess
 * All pages should use this to ensure a single source of truth for the sidebar
 */
export function useDashboardNavItems() {
  const { access } = useAccess()

  return [
    { id: 'overview', label: 'OVERVIEW', allowed: access.tabs.overview, icon: <Icon><rect x="3" y="3" width="7" height="7" /><rect x="14" y="3" width="7" height="7" /><rect x="3" y="14" width="7" height="7" /><rect x="14" y="14" width="7" height="7" /></Icon> },
    { id: 'map', label: 'MAP', allowed: access.tabs.map, icon: <Icon><path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z" /><circle cx="12" cy="10" r="3" /></Icon> },
    { id: 'telemetry', label: 'TELEMETRY', allowed: access.tabs.telemetry, icon: <Icon><path d="M4 16a8 8 0 1 1 8 4" /><path d="m12 12 4-4" /></Icon> },
    { id: 'fuel', label: 'FUEL', allowed: access.tabs.fuel, icon: <Icon><path d="M6 4v16M18 4v16M6 7h8M6 12h12M6 17h8" /><path d="M18 9l2 2v5" /></Icon> },
    { id: 'services', label: 'SERVICE', allowed: access.tabs.services, icon: <Icon><path d="m14 6 4 4M13 7l4-4 4 4-4 4M4 20l6-6" /></Icon> },
    { id: 'trips', label: 'TRIPS', allowed: access.tabs.trips, icon: <Icon><path d="M6 4v16M18 4v16M6 7c5 0 7 3 12 3M6 17c5 0 7-3 12-3" /></Icon> },
    { id: 'system', label: 'SYSTEM', allowed: access.tabs.system, icon: <Icon><path d="M4 6h16M4 12h16M4 18h16M8 4v4M15 10v4M11 16v4" /></Icon> },
    { id: 'moderation', label: 'MODERATION', allowed: access.tabs.moderation, icon: <Icon><path d="M9 12l2 2 4-4M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z" /><path d="M9 12h6" /></Icon> },
    { id: 'hazards', label: 'HAZARDS', allowed: access.tabs.hazards, icon: <Icon><path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z" /><line x1="12" y1="9" x2="12" y2="13" /><line x1="12" y1="17" x2="12.01" y2="17" /></Icon> },
    { id: 'trust', label: 'TRUST', allowed: access.tabs.trust, icon: <Icon><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" /></Icon> },
  ]
}

/**
 * Returns a function that handles tab changes with navigation
 * For non-dashboard pages, this navigates to the route
 * For dashboard, this sets activeTab for overview/fuel/services/trips/system
 */
export function useDashboardTabChange(navigate, setActiveTab, currentPage = 'dashboard') {
  const { access } = useAccess()

  return (tabId) => {
    if (tabId === 'map') {
      navigate('/map')
    } else if (tabId === 'moderation') {
      navigate('/moderation')
    } else if (tabId === 'hazards') {
      navigate('/hazards')
    } else if (tabId === 'trust') {
      navigate('/trust')
    } else if (currentPage === 'dashboard' && setActiveTab) {
      // On dashboard, these tabs update the activeTab state
      if (access.tabs[tabId]) {
        setActiveTab(tabId)
      }
    } else {
      // On other pages, navigate to dashboard with the tab
      navigate('/dashboard')
    }
  }
}

/**
 * Get the permitted tab based on current access
 */
export function usePermittedTab() {
  const { access } = useAccess()
  return Object.keys(access.tabs).find((tab) => access.tabs[tab]) ?? 'overview'
}

/**
 * Check if a tab is allowed
 */
export function useTabAllowed() {
  const { access } = useAccess()
  return (tabId) => access.tabs[tabId]
}