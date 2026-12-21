const { chromium } = require('playwright')
const URL = 'http://localhost:5199'
const snap = (staff, uid) => ({ active_workspace: 'ws1', is_superuser: false, is_staff: staff, user_id: uid,
  workspaces: [{ workspace: { id: 'ws1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner' }, permissions: ['analytics.view'], vehicle_scope: 'all', limits: {}, version: '1' }] })
const base = { category_icon: '', description: 'Open 24h', latitude: 0.3476, longitude: 32.5825, address_text: 'Ntinda', phone: '+256700000001', whatsapp: '', email: '', hours: {}, status: 'approved', verified: false, rating_avg: 0, rating_count: 0, distance_m: 100, my_review: null, submitted_by: null, created_at: '2026-12-19T10:00:00Z', updated_at: '2026-12-19T10:00:00Z' }
const STATION = { ...base, id: 's1', category: 'fuel_station', category_name: 'Fuel station', category_color: '#C2410C', name: 'Shell Ntinda', specializations: [],
  fuel_prices: [{ fuel_type: 'petrol', price_ugx: 5275, reports: 4, updated_at: new Date(Date.now() - 2 * 3600e3).toISOString() }] }
const GARAGE = { ...base, id: 'g1', category: 'mechanic', category_name: 'Mechanic', category_color: '#0C5B55', name: 'Kato Motors', specializations: ['engine'], fuel_prices: [], latitude: 0.3480 }
const SPECS = [{ slug: 'engine', name: 'Engine & overhaul' }, { slug: 'brakes', name: 'Brakes' }]
const EDIT = { id: 'e1', place: 'g1', place_name: 'Kato Motors', proposed_by_name: 'amina', changes: { phone: '+256700111222', specializations: ['engine', 'brakes'] }, current: { phone: '+256700000001', specializations: ['engine'] }, note: 'new number', status: 'pending', created_at: '2026-12-20T10:00:00Z', reviewed_at: null }
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }

async function open(user, staff, tab) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 950 } })).newPage()
  const posts = []; const calls = []
  await page.route('**/api/v1/**', async (route) => {
    const req = route.request(); const u = req.url(); const m = req.method(); calls.push(m + ' ' + u)
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: snap(staff, user.id) })
    if (u.includes('/place-categories/')) return route.fulfill({ json: [{ id: '1', slug: 'mechanic', name: 'Mechanic', icon: '', color: '#0C5B55', sort_order: 0 }] })
    if (u.includes('/place-specializations/')) return route.fulfill({ json: SPECS })
    if (u.includes('/places/s1/fuel-prices/')) { posts.push(['price', req.postDataJSON()]); return route.fulfill({ status: 201, json: { fuel_prices: [] } }) }
    if (u.includes('/places/g1/edits/')) { posts.push(['edit', req.postDataJSON()]); return route.fulfill({ status: 201, json: { id: 'e1', status: 'pending' } }) }
    if (u.includes('/place-edits/e1/accept/')) { posts.push(['accept']); return route.fulfill({ json: EDIT }) }
    if (u.includes('/place-edits/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [EDIT] } })
    if (u.includes('/community-')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.includes('/places/g1/reviews/') || u.includes('/places/s1/reviews/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.includes('/road-reports/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.includes('/places/')) { posts.push(['places-query', u]); return route.fulfill({ json: { count: 2, next: null, previous: null, results: [STATION, GARAGE] } }) }
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript((user) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
  }, user)
  await page.goto(URL + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click(`nav.sidebar-nav button:has-text("${tab}")`)
  return { browser, page, posts, calls }
}
;(async () => {
  let s = await open({ id: 'u1', username: 'amina' }, false, 'MAP')
  await s.page.waitForSelector('.cm-list li')
  await s.page.click('.cm-list li:has-text("Shell Ntinda") button'); await s.page.waitForSelector('.cm-prices')
  let t = await s.page.innerText('.cm-prices')
  check(t.includes('Petrol') && t.includes('5,275') && t.includes('4 reports') && t.includes('2 h ago'), 'station shows median price, report count and age')
  await s.page.click('.cm-prices button:has-text("Report today")')
  await s.page.selectOption('.cm-prices select', 'diesel'); await s.page.fill('.cm-prices input', '4800')
  await s.page.click('.cm-prices button:has-text("Send")'); await s.page.waitForTimeout(500)
  const pr = s.posts.find((p) => p[0] === 'price')
  check(pr && pr[1].fuel_type === 'diesel' && pr[1].price_ugx === 4800, 'price POST has fuel_type and numeric price_ugx')
  await s.page.click('.cm-details .cm-close')
  await s.page.click('.cm-list li:has-text("Kato Motors") button'); await s.page.waitForSelector('.cm-details')
  check((await s.page.innerText('.cm-details')).includes('Engine & overhaul'), 'garage shows specialty names')
  check((await s.page.locator('.cm-prices').count()) === 0, 'garage has no fuel price block')
  await s.page.click('button:has-text("Suggest an edit")')
  await s.page.fill('form[aria-label="Suggest an edit"] label:has-text("Phone") input', '+256700111222')
  await s.page.check('form[aria-label="Suggest an edit"] .cm-specs label:has-text("Brakes") input')
  await s.page.click('button:has-text("Send suggestion")'); await s.page.waitForTimeout(500)
  const ed = s.posts.find((p) => p[0] === 'edit')
  check(ed && ed[1].phone === '+256700111222' && ed[1].specializations.join() === 'engine,brakes' && !('name' in ed[1]), 'edit POST contains only changed fields')
  check((await s.page.innerText('.cm-details')).includes('A moderator will review'), 'edit confirmation shown')
  await s.page.click('.cm-details .cm-close')
  await s.page.click('.cm-chips button:has-text("Mechanic")'); await s.page.waitForSelector('.cm-spec-filter')
  await s.page.click('.cm-spec-filter button:has-text("Brakes")'); await s.page.waitForTimeout(1500)
  check(s.posts.some((p) => p[0] === 'places-query' && p[1].includes('specialization=brakes')), 'specialty filter sent as ?specialization=')
  check(!s.calls.some((c) => c.includes('/place-edits/')), 'regular user never reads the edit queue')
  await s.browser.close()

  s = await open({ id: 's1', username: 'staff' }, true, 'MAP REVIEW')
  await s.page.waitForSelector('[role=tablist]'); await s.page.click('[role=tab]:has-text("Edits")'); await s.page.waitForSelector('.cm-diff')
  t = await s.page.innerText('.cm-view')
  check(t.includes('Kato Motors') && t.includes('+256700000001') && t.includes('+256700111222') && t.includes('engine, brakes'), 'staff sees old vs new diff')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/edits.png' })
  await s.page.click('button:has-text("Accept")'); await s.page.waitForTimeout(500)
  check(s.posts.some((p) => p[0] === 'accept') && (await s.page.innerText('.cm-view')).includes('No pending suggestions'), 'accept sends POST and clears the row')
  await s.browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
