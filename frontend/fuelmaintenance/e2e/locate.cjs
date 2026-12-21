const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
const snap = { active_workspace: 'ws1', is_superuser: false, is_staff: false, user_id: 'u1',
  workspaces: [{ workspace: { id: 'ws1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner' }, permissions: ['analytics.view'], vehicle_scope: 'all', limits: {}, version: '1' }] }
const mk = (id, name, lat, lng) => ({ id, category: 'mechanic', category_name: 'Mechanic', category_icon: '', category_color: '#0C5B55', name, description: '', latitude: lat, longitude: lng,
  address_text: '', phone: '', whatsapp: '', email: '', hours: {}, status: 'approved', verified: false, rating_avg: 0, rating_count: 0, distance_m: 0, my_review: null, submitted_by: null, created_at: '2026-12-19T10:00:00Z', updated_at: '2026-12-19T10:00:00Z' })
const USER = { lat: 0.4000, lng: 32.6000 }
// three close to the user, one ~40 km away (off screen), one just inside
const PLACES = [mk('a', 'Near A', 0.4010, 32.6010), mk('b', 'Near B', 0.3950, 32.5960), mk('c', 'Near C', 0.4030, 32.6040), mk('far', 'Far Away', 0.7500, 32.9000)]
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }

async function open(granted) {
  const browser = await chromium.launch()
  const ctx = await browser.newContext({ viewport: { width: 1300, height: 900 }, ...(granted ? { geolocation: { latitude: USER.lat, longitude: USER.lng }, permissions: ['geolocation'] } : {}) })
  const page = await ctx.newPage(); const queries = []
  await page.route('**/api/v1/**', async (route) => {
    const u = route.request().url()
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: snap })
    if (u.includes('/place-categories/') || u.includes('/place-specializations/')) return route.fulfill({ json: [] })
    if (u.includes('/road-reports/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.includes('/places/')) { queries.push(new URL(u).searchParams); return route.fulfill({ json: { count: 4, next: null, previous: null, results: PLACES } }) }
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => { localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r'); localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' })) })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav'); await page.click('nav.sidebar-nav button:has-text("MAP")')
  return { browser, page, queries }
}
;(async () => {
  let s = await open(true)
  await s.page.waitForSelector('.cm-me', { timeout: 8000 })
  check(true, 'blue "you are here" pin rendered')
  await s.page.waitForSelector('.cm-list li'); await s.page.waitForTimeout(800)
  const first = s.queries[0]
  check(s.queries.length >= 1 && Math.abs(Number(first.get('lat')) - USER.lat) < 0.01 && Math.abs(Number(first.get('lng')) - USER.lng) < 0.01, `first fetch is centred on the user (lat=${first.get('lat')}, lng=${first.get('lng')})`)
  check(!s.queries.some((q) => Math.abs(Number(q.get('lat')) - 0.3476) < 0.001 && Math.abs(Number(q.get('lng')) - 32.5825) < 0.001), 'never fetched Kampala first')
  const names = await s.page.$$eval('.cm-list li strong', (e) => e.map((x) => x.textContent))
  check(names.length === 3 && !names.includes('Far Away'), `In view lists the 3 on-screen places, not the off-screen one (${names.join(', ')})`)
  check((await s.page.innerText('.cm-list h3')).includes('3'), 'In view counter matches the list')
  check((await s.page.innerText('.cm-list')).match(/\d+ m/) && !(await s.page.innerText('.cm-list')).includes('.') && names[0] === 'Near A' || names[0] === 'Near B', 'nearest to the user first (' + names[0] + ')')
  const markers = await s.page.locator('.leaflet-marker-icon[title^="Near"]').count()
  check(markers === 3, `3 on-screen place markers on the map (${markers})`)
  check(Number(first.get('limit')) === 200, 'fetch asks for up to 200 places')
  // Fetch radius must be larger than the visible half-diagonal
  const vis = await s.page.evaluate(() => { const el = document.querySelector('.cm-map'); return { w: el.clientWidth, h: el.clientHeight } })
  const halfDiagM = Math.hypot(vis.w, vis.h) / 2 * (156543.03 * Math.cos(0.4 * Math.PI / 180) / 2 ** 15)
  check(Number(first.get('radius')) > halfDiagM * 1.2, `fetch radius ${first.get('radius')} m is padded beyond the visible ${Math.round(halfDiagM)} m`)
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/locate.png' })
  await s.browser.close()

  s = await open(false)
  await s.page.waitForSelector('.cm-list li', { timeout: 10000 })
  check((await s.page.locator('.cm-me').count()) === 0, 'no pin when location is unavailable')
  check((await s.page.innerText('.cm-view')).includes('Showing Kampala'), 'explains the Kampala fallback')
  check(Math.abs(Number(s.queries[0].get('lat')) - 0.3476) < 0.01, 'falls back to Kampala')
  await s.browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
