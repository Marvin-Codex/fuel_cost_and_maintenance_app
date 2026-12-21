const { chromium } = require('playwright')
const URL = 'http://localhost:5199'
const snap = (staff, uid) => ({ active_workspace: 'ws1', is_superuser: false, is_staff: staff, user_id: uid,
  workspaces: [{ workspace: { id: 'ws1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner' },
    permissions: ['analytics.view', 'vehicles.view'], vehicle_scope: 'all', limits: {}, version: '1' }] })
const REPORT = { id: 'r1', kind: 'accident', kind_label: 'Accident', note: 'Truck overturned', latitude: 0.3476, longitude: 32.5825, status: 'active',
  confirm_count: 1, clear_count: 0, distance_m: 80, my_vote: null, is_mine: false, submitted_by: null, created_at: '2026-12-20T10:00:00Z', expires_at: new Date(Date.now() + 3 * 3600e3).toISOString() }
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }

async function open(user, staff, { dup = false } = {}) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 850 } })).newPage()
  const posts = []
  await page.route('**/api/v1/**', async (route) => {
    const req = route.request(); const u = req.url(); const m = req.method()
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: snap(staff, user.id) })
    if (u.includes('/place-categories/')) return route.fulfill({ json: [] })
    if (u.includes('/road-reports/r1/vote/')) { posts.push(['vote', req.postDataJSON()]); return route.fulfill({ json: { ...REPORT, my_vote: 'confirm', confirm_count: 2 } }) }
    if (u.includes('/road-reports/r1/hide/')) { posts.push(['hide']); return route.fulfill({ json: REPORT }) }
    if (u.includes('/road-reports/') && m === 'POST') {
      posts.push(['create', req.postDataJSON()])
      return dup ? route.fulfill({ status: 400, json: { detail: 'This was already reported here. Confirm the existing report instead.', code: 'duplicate_report' } })
                 : route.fulfill({ status: 201, json: { ...REPORT, id: 'r2' } })
    }
    if (u.includes('/road-reports/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [REPORT] } })
    if (u.includes('/places/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript((user) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
  }, user)
  await page.goto(URL + '/dashboard')
  await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button:has-text("MAP")')
  await page.waitForSelector('.cm-view h2')
  return { browser, page, posts }
}

;(async () => {
  // Regular user
  let s = await open({ id: 'u1', username: 'amina' }, false)
  await s.page.waitForSelector('.leaflet-marker-icon svg', { timeout: 8000 })
  check(await s.page.locator('.leaflet-marker-icon[title="Accident"]').count() === 1, 'report marker rendered on the map')
  const listText = await s.page.innerText('.cm-list')
  check(/Road reports\s*1/.test(listText) && listText.includes('Truck overturned'), 'road report listed under In view')
  await s.page.locator('.cm-list ul[aria-label="Road reports in view"] button').click()
  await s.page.waitForSelector('.cm-details')
  check((await s.page.innerText('.cm-details')).includes('Accident'), 'clicking the listed report opens its details')
  await s.page.click('.cm-details .cm-close')
  await s.page.locator('.leaflet-marker-icon[title="Accident"]').click()
  await s.page.waitForSelector('.cm-details')
  let t = await s.page.innerText('.cm-details')
  check(t.includes('Accident') && t.includes('Truck overturned') && t.includes('1 confirmed'), 'details show kind, note, counts')
  check(/expires in about 3 h/.test(t), 'expiry countdown shown (' + (t.match(/expires[^\n]*/) || [''])[0] + ')')
  check(!t.includes('Hide report'), 'regular user has no Hide button')
  await s.page.click('button:has-text("Still there")')
  await s.page.waitForTimeout(600)
  check(s.posts.some((p) => p[0] === 'vote' && p[1].value === 'confirm'), 'confirm vote POSTed with value=confirm')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/reports.png' })

  // Create flow
  await s.page.click('button:has-text("Report road issue")')
  check((await s.page.innerText('.cm-view')).includes('Tap the map where the problem is'), 'pick-mode hint shown')
  await s.page.locator('.cm-map').click({ position: { x: 300, y: 250 } })
  await s.page.waitForSelector('form.cm-form')
  await s.page.selectOption('form.cm-form select', 'flood')
  await s.page.fill('form.cm-form textarea', '  knee deep  ')
  await s.page.click('button:has-text("Post report")')
  await s.page.waitForTimeout(600)
  const created = s.posts.find((p) => p[0] === 'create')
  check(created && created[1].kind === 'flood' && created[1].note === 'knee deep' && typeof created[1].latitude === 'number', 'create POST has kind, trimmed note, coordinates')
  check((await s.page.innerText('.cm-view')).includes('Report posted'), 'success notice shown')
  await s.browser.close()

  // Duplicate error surfaced
  s = await open({ id: 'u1', username: 'amina' }, false, { dup: true })
  await s.page.click('button:has-text("Report road issue")')
  await s.page.locator('.cm-map').click({ position: { x: 300, y: 250 } })
  await s.page.waitForSelector('form.cm-form')
  await s.page.click('button:has-text("Post report")')
  await s.page.waitForSelector('.cm-error')
  check((await s.page.innerText('.cm-error')).includes('already reported'), 'duplicate error message displayed')
  await s.browser.close()

  // Staff
  s = await open({ id: 's1', username: 'staff' }, true)
  await s.page.waitForSelector('.leaflet-marker-icon[title="Accident"]')
  await s.page.locator('.leaflet-marker-icon[title="Accident"]').click()
  await s.page.waitForSelector('.cm-details')
  check((await s.page.innerText('.cm-details')).includes('Hide report'), 'staff sees Hide button')
  await s.page.click('button:has-text("Hide report")')
  await s.page.waitForTimeout(600)
  check(s.posts.some((p) => p[0] === 'hide'), 'hide POST sent by staff')
  await s.browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
