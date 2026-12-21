const { chromium } = require('playwright')
const URL = 'http://localhost:5199'
const snap = (staff, uid) => ({ active_workspace: 'ws1', is_superuser: false, is_staff: staff, user_id: uid,
  workspaces: [{ workspace: { id: 'ws1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner' },
    permissions: ['analytics.view', 'vehicles.view', 'fuel.view', 'trips.view', 'maintenance.view'], vehicle_scope: 'all', limits: {}, version: '1' }] })
const PLACE = { id: 'p1', category: 'mechanic', category_name: 'Mechanic', category_icon: '', category_color: '#0C5B55', name: 'Kato Motors', description: 'Engines', latitude: 0.3476, longitude: 32.5825,
  address_text: 'Ntinda', phone: '+256700000001', whatsapp: '', email: '', hours: {}, status: 'pending', verified: false, rating_avg: 0, rating_count: 0, distance_m: 120, my_review: null, submitted_by: 'amina', created_at: '2026-12-19T10:00:00Z', updated_at: '2026-12-19T10:00:00Z' }

async function open({ user, access, delay = 0, seed = {}, tab }) {
  const browser = await chromium.launch(); const page = await (await browser.newContext()).newPage()
  const calls = []
  await page.route('**/api/v1/**', async (route) => {
    const req = route.request(); const u = req.url(); calls.push(req.method() + ' ' + u.replace(URL, ''))
    if (u.includes('/auth/me/access/')) { if (delay) await new Promise((r) => setTimeout(r, delay)); return route.fulfill({ json: access }) }
    if (u.includes('/place-categories/')) return route.fulfill({ json: [{ id: '1', slug: 'mechanic', name: 'Mechanic', icon: '', color: '#0C5B55', sort_order: 0 }] })
    if (/\/places\/p1\/approve\//.test(u)) return route.fulfill({ json: { ...PLACE, status: 'approved' } })
    if (/\/places\/p1\/reviews\//.test(u)) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.includes('/places/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [PLACE] } })
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(([user, seed]) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
    for (const [k, v] of Object.entries(seed)) localStorage.setItem(k, v)
  }, [user, seed])
  await page.goto(URL + '/dashboard')
  return { browser, page, calls }
}
const labels = (page) => page.$$eval('nav.sidebar-nav button', (b) => b.map((x) => x.textContent.trim())).catch(() => [])
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }

;(async () => {
  const staffCache = (uid) => ({ 'fuelmaintenance.accessSnapshot': JSON.stringify({ ...snap(true, uid), user_id: uid, fetched_at: 'x' }) })

  // 1) Window before server answers: another user's staff cache must NOT be used.
  let s = await open({ user: { id: 'u1', username: 'amina' }, access: snap(false, 'u1'), delay: 2500, seed: staffCache('s1') })
  await s.page.waitForTimeout(1500)
  let l = await labels(s.page)
  check(!l.includes('MAP REVIEW'), `foreign staff cache ignored while server is slow (sidebar=${JSON.stringify(l)})`)
  await s.browser.close()

  // 2) Old snapshot with no user_id (pre-upgrade) is ignored too.
  s = await open({ user: { id: 'u1', username: 'amina' }, access: snap(false, 'u1'), delay: 2500, seed: { 'fuelmaintenance.accessSnapshot': JSON.stringify({ ...snap(true, 'u1'), user_id: undefined }) } })
  await s.page.waitForTimeout(1500)
  l = await labels(s.page)
  check(!l.includes('MAP REVIEW'), `legacy cache without user_id ignored (sidebar=${JSON.stringify(l)})`)
  await s.browser.close()

  // 3) Negative control: the SAME user's own staff cache IS used (proves the window is observable).
  s = await open({ user: { id: 's1', username: 'staff' }, access: snap(true, 's1'), delay: 2500, seed: staffCache('s1') })
  await s.page.waitForTimeout(1500)
  l = await labels(s.page)
  check(l.includes('MAP REVIEW'), `own cache is used offline-first (control) (sidebar=${JSON.stringify(l)})`)
  await s.browser.close()

  // 4) Regular user with remembered moderation tab: never calls the pending queue endpoint, never sees it.
  s = await open({ user: { id: 'u1', username: 'amina' }, access: snap(false, 'u1'), seed: { 'fuelmaintenance.activeTab': 'map-moderation' } })
  await s.page.waitForSelector('nav.sidebar-nav'); await s.page.waitForTimeout(1200)
  check(!s.calls.some((c) => c.includes('status=pending')), 'regular user never requests the pending queue')
  check(!(await s.page.content()).includes('Places to review'), 'regular user never sees the moderation page')
  await s.browser.close()

  // 5) Regular user opens the map: chips + places list render, no moderation calls.
  s = await open({ user: { id: 'u1', username: 'amina' }, access: snap(false, 'u1') })
  await s.page.waitForSelector('nav.sidebar-nav')
  await s.page.click('nav.sidebar-nav button:has-text("MAP")')
  await s.page.waitForSelector('.cm-view h2', { timeout: 8000 })
  await s.page.waitForSelector('.cm-list li', { timeout: 8000 })
  const text = await s.page.innerText('.cm-view')
  check(text.includes('Kato Motors') && text.includes('Mechanic'), 'map page lists places and category chips')
  check(!text.includes('amina') && !text.includes('submitted by'), 'submitted_by never rendered on the public map')
  await s.page.click('.cm-list li button'); await s.page.waitForSelector('.cm-details')
  check((await s.page.innerText('.cm-details')).includes('Awaiting review'), 'pending place shows badge, review form hidden')
  check(s.calls.some((c) => c.includes('/places/?') && c.includes('lat=')), 'nearby request sent with lat/lng/radius')
  check(!s.calls.some((c) => c.includes('status=pending') || c.includes('/approve/')), 'no moderation calls from the public map')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/map.png' })
  await s.browser.close()

  // 6) Staff: moderation queue renders and Approve calls the API and removes the row.
  s = await open({ user: { id: 's1', username: 'staff' }, access: snap(true, 's1') })
  await s.page.waitForSelector('nav.sidebar-nav')
  await s.page.click('nav.sidebar-nav button:has-text("MAP REVIEW")')
  await s.page.waitForSelector('.cm-queue li')
  check((await s.page.innerText('.cm-queue')).includes('submitted by amina'), 'staff sees submitter in the queue')
  await s.page.click('button:has-text("Approve")'); await s.page.waitForTimeout(600)
  check(s.calls.some((c) => c.startsWith('POST') && c.includes('/places/p1/approve/')), 'Approve calls the API')
  check((await s.page.locator('.cm-queue li').count()) === 0, 'approved row leaves the queue')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/mod.png' })
  await s.browser.close()

  console.log(fails ? `\n${fails} FAILED` : '\nALL PASS'); process.exit(fails ? 1 : 0)
})()
