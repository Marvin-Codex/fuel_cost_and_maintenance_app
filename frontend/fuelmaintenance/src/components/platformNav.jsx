/* One definition of the platform (super admin) console navigation, shared by the overview
   at /dashboard and by every /super-admin/* page, so the two can never drift apart again. */

function Icon({ children, size = 20 }) {
  return <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{children}</svg>
}

export const PLATFORM_ROLE_LABEL = 'Super Admin'

// Where each nav id lives. The overview is the platform home at /dashboard.
const ROUTES = {
  'sa-overview': '/dashboard',
  'sa-workspaces': '/super-admin/workspaces',
  'sa-plans': '/super-admin/plans',
  'sa-users': '/super-admin/users',
  'sa-memberships': '/super-admin/memberships',
  'sa-roles': '/super-admin/roles',
  'sa-map': '/super-admin/map',
  'sa-map-moderation': '/super-admin/map-review',
  'sa-vehicle-presets': '/super-admin/vehicle-presets',
  'sa-ml': '/super-admin/ml',
  'sa-payments': '/super-admin/payments',
  'sa-inquiries': '/super-admin/inquiries',
  'sa-incidents': '/super-admin/incidents',
  'sa-announcements': '/super-admin/announcements',
  'sa-inbox': '/super-admin/inbox',
}

export const platformRoute = (id) => ROUTES[id] ?? '/dashboard'

// /super-admin/:resource -> nav id (the two map pages have routes that differ from their ids).
export function platformNavIdForResource(resource) {
  if (resource === 'map') return 'sa-map'
  if (resource === 'map-review') return 'sa-map-moderation'
  return `sa-${resource ?? 'workspaces'}`
}

// Superusers are moderators by definition, so the community pages are always listed here.
export const platformNavItems = [
  { id: 'sa-overview', label: 'OVERVIEW', icon: <Icon><rect x="3" y="3" width="7" height="7" /><rect x="14" y="3" width="7" height="7" /><rect x="3" y="14" width="7" height="7" /><rect x="14" y="14" width="7" height="7" /></Icon> },
  { id: 'sa-workspaces', label: 'WORKSPACES', icon: <Icon><path d="M3 21h18M6 21V3h12v18M9 7h.01M15 7h.01M9 11h.01M15 11h.01M9 15h.01M15 15h.01" /></Icon> },
  { id: 'sa-plans', label: 'PLANS', icon: <Icon><rect x="2" y="5" width="20" height="14" rx="2" /><path d="M2 10h20" /></Icon> },
  { id: 'sa-users', label: 'USERS', icon: <Icon><circle cx="9" cy="8" r="3" /><path d="M3 20c.5-3.4 2.5-5 6-5s5.5 1.6 6 5M16 5c2.5.5 3.5 2 3.5 4M17 15c2.5.5 3.5 2 4 5" /></Icon> },
  { id: 'sa-memberships', label: 'MEMBERSHIPS', icon: <Icon><path d="M4 5h16v14H4zM8 9h8M8 13h5" /></Icon> },
  { id: 'sa-roles', label: 'ROLES', icon: <Icon><path d="M12 3l7 4v5c0 4-3 7-7 9-4-2-7-5-7-9V7z" /></Icon> },
  { id: 'sa-map', label: 'MAP', icon: <Icon><path d="M12 21s7-6.2 7-12a7 7 0 1 0-14 0c0 5.8 7 12 7 12z" /><circle cx="12" cy="9" r="2.5" /></Icon> },
  { id: 'sa-map-moderation', label: 'MAP REVIEW', icon: <Icon><path d="M12 3l7 4v5c0 4-3 7-7 9-4-2-7-5-7-9V7z" /><path d="m9 12 2 2 4-4" /></Icon> },
  { id: 'sa-vehicle-presets', label: 'VEHICLE PRESETS', icon: <Icon><path d="M3 16v-3l2-5h14l2 5v3M5 16v2M19 16v2M6 13h12" /><circle cx="6" cy="16" r="1.5" /><circle cx="18" cy="16" r="1.5" /></Icon> },
  { id: 'sa-incidents', label: 'INCIDENTS', icon: <Icon><path d="M12 3 2 20h20L12 3z" /><path d="M12 10v4M12 17h.01" /></Icon> },
  { id: 'sa-payments', label: 'PAYMENTS', icon: <Icon><rect x="2" y="5" width="20" height="14" rx="2" /><path d="M2 10h20M6 15h4" /></Icon> },
  { id: 'sa-inquiries', label: 'SALES ENQUIRIES', icon: <Icon><path d="M4 5h16v11H8l-4 4z" /><path d="M8 9h8M8 12h5" /></Icon> },
  { id: 'sa-inbox', label: 'INBOX', icon: <Icon><path d="M4 13V6a1 1 0 0 1 1-1h14a1 1 0 0 1 1 1v7" /><path d="M4 13h4l1 3h6l1-3h4v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1z" /></Icon> },
  { id: 'sa-announcements', label: 'ANNOUNCEMENTS', icon: <Icon><path d="M3 11v2a1 1 0 0 0 1 1h3l6 4V6L7 10H4a1 1 0 0 0-1 1z" /><path d="M16 9a4 4 0 0 1 0 6" /></Icon> },
  { id: 'sa-ml', label: 'ML DATA', icon: <Icon><path d="M4 19V9M10 19V5M16 19v-7M22 19H2" /></Icon> },
]
