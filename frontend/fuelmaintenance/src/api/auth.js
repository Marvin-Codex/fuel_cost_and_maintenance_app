import { announceFromResponse } from './planGate'
// Auth API client — Django token endpoints through one module.
// Set VITE_USE_MOCK_AUTH=true for a clearly marked offline demo that never
// touches the network; otherwise all calls hit the Django backend.

const API_BASE_URL = import.meta.env.VITE_API_BASE_URL ?? (import.meta.env.DEV ? '' : 'http://localhost:8000')
const USE_MOCK = import.meta.env.VITE_USE_MOCK_AUTH === 'true'

const LOGIN_PATH = '/api/v1/auth/login/'
const REGISTER_PATH = '/api/v1/auth/register/'
const REFRESH_PATH = '/api/v1/auth/refresh/'
const PLANS_PUBLIC_PATH = '/api/v1/auth/plans/public/'
const ORGANIZATIONS_PUBLIC_PATH = '/api/v1/auth/organizations/public/'

const ACCESS_TOKEN_KEY = 'fuelmaintenance.accessToken'
const REFRESH_TOKEN_KEY = 'fuelmaintenance.refreshToken'
const USER_KEY = 'fuelmaintenance.user'
const ACTIVE_WORKSPACE_KEY = 'fuelmaintenance.activeWorkspace'

// "Remember me" off → sessionStorage so the session ends with the tab.
function storage(remember) {
  try {
    return remember ? localStorage : sessionStorage
  } catch {
    return { getItem: () => null, setItem: () => {}, removeItem: () => {} }
  }
}

export function readToken() {
  try {
    // Prefer the storage that actually holds the refresh token for this
    // session, so a stale token in the other storage cannot shadow the
    // active one (e.g. after signing in without "remember me").
    if (sessionStorage.getItem(REFRESH_TOKEN_KEY) && sessionStorage.getItem(ACCESS_TOKEN_KEY)) {
      return sessionStorage.getItem(ACCESS_TOKEN_KEY)
    }
    if (localStorage.getItem(REFRESH_TOKEN_KEY) && localStorage.getItem(ACCESS_TOKEN_KEY)) {
      return localStorage.getItem(ACCESS_TOKEN_KEY)
    }
    return localStorage.getItem(ACCESS_TOKEN_KEY) ?? sessionStorage.getItem(ACCESS_TOKEN_KEY)
  } catch {
    return null
  }
}

function readSession() {
  try {
    for (const store of [sessionStorage, localStorage]) {
      const access = store.getItem(ACCESS_TOKEN_KEY)
      const refresh = store.getItem(REFRESH_TOKEN_KEY)
      if (access && refresh) return { access, refresh, store }
    }
    for (const store of [sessionStorage, localStorage]) {
      const access = store.getItem(ACCESS_TOKEN_KEY)
      if (access) return { access, refresh: store.getItem(REFRESH_TOKEN_KEY), store }
    }
  } catch {
    return null
  }
  return null
}

function clearTokens() {
  try {
    localStorage.removeItem(ACCESS_TOKEN_KEY)
    localStorage.removeItem(REFRESH_TOKEN_KEY)
    sessionStorage.removeItem(ACCESS_TOKEN_KEY)
    sessionStorage.removeItem(REFRESH_TOKEN_KEY)
  } catch {
    // Storage may be unavailable in privacy-restricted browser contexts.
  }
}

function saveTokens(access, refresh, targetStore) {
  clearTokens()
  try {
    targetStore.setItem(ACCESS_TOKEN_KEY, access)
    if (refresh) targetStore.setItem(REFRESH_TOKEN_KEY, refresh)
  } catch {
    throw new Error('Unable to store your sign-in session. Check browser storage settings.')
  }
}

function expireSession() {
  clearTokens()
  if (typeof window !== 'undefined') {
    window.dispatchEvent(new Event('fuelmaintenance:auth-expired'))
  }
}

const NOTICE_KEY = 'fm_notice'

/** A message to show once on the sign-in page (for example why the account was signed out). */
export function takeNotice() {
  try {
    const text = sessionStorage.getItem(NOTICE_KEY)
    sessionStorage.removeItem(NOTICE_KEY)
    return text || ''
  } catch { return '' }
}

/** The server answers 403 + code account_suspended once an account is suspended: sign out and say why. */
async function signOutIfSuspended(response) {
  if (response.status !== 403) return
  let body = null
  try { body = await response.clone().json() } catch { return }
  if (body?.code === 'password_change_required') {
    // A temporary password is in use: nothing works until the person picks their own.
    if (typeof window !== 'undefined' && window.location.pathname !== '/change-password') window.location.assign('/change-password')
    throw new Error(body.detail || 'Choose a new password to continue.')
  }
  if (body?.code !== 'account_suspended') return
  try { sessionStorage.setItem(NOTICE_KEY, body.detail || 'Your account is suspended.') } catch { /* optional */ }
  expireSession()
  if (typeof window !== 'undefined') window.location.assign('/login')
  throw new Error(body.detail || 'Your account is suspended.')
}

/** Fetch an authenticated API resource and refresh an expired access token once. */
export async function authenticatedFetch(path, options = {}) {
  if (USE_MOCK) {
    throw new Error(
      'Vehicle data cannot be saved in mock-auth mode. Disable VITE_USE_MOCK_AUTH and sign in to the backend.',
    )
  }

  const send = (token) => {
    const headers = new Headers(options.headers ?? {})
    headers.set('Authorization', `Bearer ${token}`)
    try {
      const workspace = localStorage.getItem(ACTIVE_WORKSPACE_KEY)
      if (workspace && !headers.has('X-Workspace')) headers.set('X-Workspace', workspace)
    } catch {
      // Workspace selection is optional when browser storage is unavailable.
    }
    return fetch(`${API_BASE_URL}${path}`, { ...options, headers }).then(announceFromResponse).then(async (r) => { await signOutIfSuspended(r); return r })
  }

  const session = readSession()
  if (!session?.access) {
    expireSession()
    throw new Error('Sign in again to continue.')
  }

  const response = await send(session.access)
  if (response.status !== 401) return response
  const token = await refresh()
  if (!token) {
    expireSession()
    throw new Error('Your session has expired. Sign in again.')
  }
  return send(token)
}

async function authenticatedGet(path, workspaceId = null) {
  async function doFetch() {
    const token = readToken()
    const headers = {}
    if (token) headers.Authorization = `Bearer ${token}`
    if (workspaceId) headers['X-Workspace'] = String(workspaceId)
    try {
      return await fetch(`${API_BASE_URL}${path}`, { headers })
    } catch {
      throw new Error('Cannot reach the server. Check your connection and try again.')
    }
  }
  let response = await doFetch()
  if (response.status === 401) {
    const refreshed = await refresh()
    if (refreshed) response = await doFetch()
    else {
      logout()
      if (typeof window !== 'undefined') window.location.assign('/login')
      throw new Error('Your session expired. Please sign in again.')
    }
  }
  if (!response.ok) throw new Error('Unable to load account information.')
  return response.json()
}

async function publicGet(path, fallbackMessage) {
  let response
  try {
    response = await fetch(`${API_BASE_URL}${path}`)
  } catch {
    throw new Error('Cannot reach the server. Check your connection and try again.')
  }
  if (!response.ok) throw new Error(fallbackMessage)
  return response.json()
}

/** Return active plans/packages shown on the registration page (no auth). */
export function getPublicPlans() {
  return publicGet(PLANS_PUBLIC_PATH, 'Unable to load packages right now.')
}

/** The current legal version and the list of documents (public). */
export function getLegalIndex() {
  return publicGet('/api/v1/auth/legal/', 'Unable to load the legal documents right now.')
}

/** One legal document as sections (public). */
export function getLegalDocument(slug) {
  return publicGet(`/api/v1/auth/legal/${encodeURIComponent(slug)}/`, 'Unable to load this document right now.')
}

/** Return organizations selectable when joining during registration (no auth). */
export function getPublicOrganizations() {
  return publicGet(ORGANIZATIONS_PUBLIC_PATH, 'Unable to load organizations right now.')
}

/**
 * Create a user account. Pass an options object for organization registration:
 * { accountType: 'organization', organizationId } to join an existing org, or
 * { accountType: 'organization', organizationName, planId } to create one.
 */
export async function register(username, email, password, options = {}) {
  const body = { username, email, password, accept_terms: options.acceptTerms === true }
  if (options.accountType === 'organization') {
    body.account_type = 'organization'
    if (options.organizationId) body.organization_id = options.organizationId
    if (options.organizationName) body.organization_name = options.organizationName
    if (options.planId) body.plan_id = options.planId
  }

  let response
  try {
    response = await fetch(`${API_BASE_URL}${REGISTER_PATH}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    })
  } catch {
    throw new Error('Cannot reach the server. Check your connection and try again.')
  }

  const data = await response.json().catch(() => ({}))
  if (!response.ok) {
    const message = Object.values(data).flat().find((value) => typeof value === 'string')
    throw new Error(message || 'Registration failed. Please check your details.')
  }
  return data
}

/** Sign in with a username + password; stores tokens and returns the payload. */
export async function login(username, password, { remember = true } = {}) {
  if (USE_MOCK) {
    await new Promise((resolve) => setTimeout(resolve, 500))
    if (username === 'demo' && password === 'demo1234') {
      const data = { access: 'mock-access-token', refresh: 'mock-refresh-token', username, user: { is_superuser: false, username } }
      saveTokens(data.access, data.refresh, storage(remember))
      storage(remember).setItem(USER_KEY, JSON.stringify(data.user))
      return { ...data, mocked: true }
    }
    throw new Error('Mock auth: use demo / demo1234, or unset VITE_USE_MOCK_AUTH for the real backend.')
  }

  let response
  try {
    response = await fetch(`${API_BASE_URL}${LOGIN_PATH}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username, password }),
    })
  } catch {
    throw new Error('Cannot reach the server. Check your connection and try again.')
  }

  if (response.status === 401) throw new Error('Incorrect username or password.')
  if (response.status === 403) {
    let body = null
    try { body = await response.json() } catch { /* not JSON */ }
    if (body?.code === 'account_suspended') throw new Error(body.detail)
  }
  if (!response.ok) throw new Error('Sign in failed. Please try again.')

  const data = await response.json()
  if (data.access) saveTokens(data.access, data.refresh, storage(remember))
  if (data.user) {
    try {
      localStorage.removeItem(USER_KEY)
      sessionStorage.removeItem(USER_KEY)
      storage(remember).setItem(USER_KEY, JSON.stringify(data.user))
    } catch {
      // User metadata is optional; a successful sign-in remains usable.
    }
  }
  // Clear any stale workspace choice from a previous user/session so the
  // next access snapshot establishes the correct default for this user.
  try {
    localStorage.removeItem(ACTIVE_WORKSPACE_KEY)
    sessionStorage.removeItem(ACTIVE_WORKSPACE_KEY)
  } catch {
    /* storage unavailable — nothing to clear */
  }
  return data
}

let refreshPromise = null

/** Exchange the stored refresh token for a new access token. Returns the new access token or null on failure. */
export function refresh() {
  if (refreshPromise) return refreshPromise
  const promise = (async () => {
    let refreshToken = null
    let storageTarget = null
    try {
      if (localStorage.getItem(REFRESH_TOKEN_KEY)) {
        refreshToken = localStorage.getItem(REFRESH_TOKEN_KEY)
        storageTarget = localStorage
      } else if (sessionStorage.getItem(REFRESH_TOKEN_KEY)) {
        refreshToken = sessionStorage.getItem(REFRESH_TOKEN_KEY)
        storageTarget = sessionStorage
      }
    } catch {
      /* storage unavailable — nothing to read */
    }
    if (!refreshToken) return null
    let response
    try {
      response = await fetch(`${API_BASE_URL}${REFRESH_PATH}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh: refreshToken }),
      })
    } catch {
      return null
    }
    if (!response.ok) return null
    const data = await response.json().catch(() => ({}))
    if (data.access) {
      try {
        const target = storageTarget ?? localStorage
        target.setItem(ACCESS_TOKEN_KEY, data.access)
      } catch {
        /* storage unavailable — token not persisted */
      }
    }
    if (data.refresh) {
      try {
        const target = storageTarget ?? localStorage
        target.setItem(REFRESH_TOKEN_KEY, data.refresh)
      } catch {
        /* storage unavailable — token not persisted */
      }
    }
    return data.access ?? null
  })()
  refreshPromise = promise.finally(() => {
    refreshPromise = null
  })
  return refreshPromise
}

export function getStoredUser() {
  try {
    const raw = localStorage.getItem(USER_KEY) ?? sessionStorage.getItem(USER_KEY)
    return raw ? JSON.parse(raw) : null
  } catch {
    return null
  }
}

/** Whether a session token is already stored locally. */
export function hasSession() {
  return Boolean(readSession()?.access)
}

/** Clear the locally stored session. */
export function logout() {
  try {
    localStorage.removeItem(ACCESS_TOKEN_KEY)
    localStorage.removeItem(REFRESH_TOKEN_KEY)
    localStorage.removeItem(USER_KEY)
    localStorage.removeItem(ACTIVE_WORKSPACE_KEY)
    sessionStorage.removeItem(ACCESS_TOKEN_KEY)
    sessionStorage.removeItem(REFRESH_TOKEN_KEY)
    sessionStorage.removeItem(USER_KEY)
    sessionStorage.removeItem(ACTIVE_WORKSPACE_KEY)
    // Cached rights and the last open tab belong to the account that just left.
    localStorage.removeItem('fuelmaintenance.accessSnapshot')
    localStorage.removeItem('fuelmaintenance.activeTab')
  } catch {
    /* storage unavailable — nothing to clear */
  }
}

function firstError(data, fallback) {
  const walk = (value) => {
    if (typeof value === 'string') return value
    if (Array.isArray(value)) return value.map(walk).find(Boolean)
    if (value && typeof value === 'object') return Object.values(value).map(walk).find(Boolean)
    return undefined
  }
  return walk(data) || fallback
}

async function sendJson(method, path, body, fallback) {
  const response = await authenticatedFetch(path, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  })
  const data = await response.json().catch(() => ({}))
  if (!response.ok) throw new Error(firstError(data, fallback))
  return data
}

/** The signed-in user's own account details (also refreshes the locally cached copy). */
export async function fetchProfile() {
  const response = await authenticatedFetch('/api/v1/auth/me/')
  if (!response.ok) throw new Error('Unable to load your profile.')
  const data = await response.json()
  cacheUser(data)
  return data
}

/** Update first name, last name and email. */
export async function updateProfile(fields) {
  const data = await sendJson('PATCH', '/api/v1/auth/me/', fields, 'Unable to save your profile.')
  cacheUser(data)
  return data
}

/** Set (or replace) the signed-in user's profile picture. Resolves to the new picture URL. */
export async function uploadAvatar(file) {
  const body = new FormData()
  body.append('file', file)
  const response = await authenticatedFetch('/api/v1/media/avatar/', { method: 'POST', body })
  const data = await response.json().catch(() => ({}))
  if (!response.ok) throw new Error(firstError(data, 'Unable to upload that picture.'))
  cacheUser({ avatar_url: data.avatar_url })
  window.dispatchEvent(new Event('fm:profile-updated'))
  return data.avatar_url
}

export async function removeAvatar() {
  const response = await authenticatedFetch('/api/v1/media/avatar/', { method: 'DELETE' })
  if (!response.ok) throw new Error('Unable to remove your picture.')
  cacheUser({ avatar_url: null })
  window.dispatchEvent(new Event('fm:profile-updated'))
}

/** The locally cached picture URL of the signed-in user, if any. */
export function cachedAvatarUrl() {
  try {
    for (const store of [sessionStorage, localStorage]) {
      const raw = store.getItem(USER_KEY)
      if (raw) return JSON.parse(raw).avatar_url || null
    }
  } catch { /* optional */ }
  return null
}

/** Change the signed-in user's password. */
export async function changePassword(currentPassword, newPassword) {
  const data = await sendJson(
    'POST',
    '/api/v1/auth/password/',
    { current_password: currentPassword, new_password: newPassword },
    'Unable to change your password.',
  )
  // Every other device was signed out; this one carries on with the fresh tokens.
  const session = readSession()
  if (data.access && session?.store) saveTokens(data.access, data.refresh, session.store)
  return data
}

/** Step 1 of deleting the account: a random text to retype, plus anything that blocks deletion. */
export function startAccountDeletion() {
  return sendJson('POST', '/api/v1/auth/delete-account/challenge/', {}, 'Unable to start account deletion.')
}

/** Step 2: permanently delete the account. Needs the password and the retyped text. */
export async function deleteAccount({ token, typed, password }) {
  const response = await authenticatedFetch('/api/v1/auth/delete-account/', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ token, typed, password }),
  })
  if (!response.ok) {
    const data = await response.json().catch(() => ({}))
    throw new Error(firstError(data, 'Unable to delete your account.'))
  }
  logout()
}

/** Devices currently signed in to this account. */
export function fetchSessions() {
  return sendJson('GET', '/api/v1/auth/sessions/', undefined, 'Unable to load your sessions.')
}

/** Sign one device out. */
export function revokeSession(id) {
  return authenticatedFetch(`/api/v1/auth/sessions/${id}/`, { method: 'DELETE' }).then((response) => {
    if (!response.ok && response.status !== 404) throw new Error('Unable to sign that device out.')
  })
}

/** Sign out every device except this one. */
export function revokeOtherSessions() {
  return sendJson('POST', '/api/v1/auth/sessions/revoke-others/', {}, 'Unable to sign out the other devices.')
}

function cacheUser(user) {
  try {
    for (const store of [sessionStorage, localStorage]) {
      if (store.getItem(USER_KEY)) store.setItem(USER_KEY, JSON.stringify({ ...JSON.parse(store.getItem(USER_KEY)), ...user }))
    }
  } catch {
    /* cached copy is optional */
  }
}

/** Ways to reach sales directly: { email, phone, whatsapp } (blank ones are not offered). */
export function getSalesChannels() {
  return publicGet('/api/v1/billing/contact/', 'Unable to load contact details right now.')
}

/** Sends a sales enquiry (public). Throws an Error whose message says what to fix. */
export async function sendSalesInquiry(fields) {
  let response
  try {
    response = await fetch(`${API_BASE_URL}/api/v1/billing/contact/`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(fields),
    })
  } catch {
    throw new Error('Cannot reach the server. Check your connection and try again.')
  }
  if (response.ok) return response.json()
  const data = await response.json().catch(() => ({}))
  if (response.status === 429) throw new Error('Too many messages from this device. Please try again later.')
  const first = Object.values(data ?? {}).flat(Infinity).find((v) => typeof v === 'string')
  throw new Error(first || 'We could not send your message. Please try again.')
}
