const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', plate_number: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', tank_capacity_liters: 80 }
;(async () => {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 900 } })).newPage()
  const searches = []
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url())
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'vehicles.view', 'trips.view', 'trips.create'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/place-search/')) {
      const q = u.searchParams.get('q'); searches.push(q)
      return route.fulfill({ json: { results: [
        { source: 'community', id: 'p1', primary: 'Shell Ntinda', secondary: 'Ntinda Rd', kind: 'Fuel station', lat: 0.3476, lng: 32.6168 },
        { source: 'osm', id: '9', primary: 'Shelly Beach', secondary: 'Entebbe · Uganda', kind: 'Town', lat: 0.05, lng: 32.46 } ] } })
    }
    if (u.pathname.endsWith('/trips/summary/')) { const z = { trip_count: 0, distance_km: 0, duration_seconds: 0, fuel_used_liters: 0 }; return route.fulfill({ json: { today: z, this_month: z } }) }
    if (u.pathname.endsWith('/vehicles/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [VEH] } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
  })
  page.on('pageerror', (e) => console.log('PAGEERROR', e.message.slice(0, 300)))
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="TRIPS"]')
  await page.click('button:has-text("PLAN TRIP")')
  const input = page.locator('input[placeholder="Type destination…"]')
  await input.waitFor({ timeout: 8000 })
  await input.click(); await input.fill('shel')
  await page.waitForSelector('.loc-search-list li', { timeout: 5000 })
  const rows = await page.$$eval('.loc-search-list li', (l) => l.map((x) => x.innerText.replace(/\s+/g, ' ').trim()))
  check(rows.length === 2 && rows[0].includes('Shell Ntinda') && rows[0].includes('Fuel station'), 'community place listed first with its category: ' + rows[0])
  check(rows[1].includes('Shelly Beach') && rows[1].includes('Entebbe'), 'OSM result listed after: ' + rows[1])
  check(await page.$eval('.loc-search-list li:first-child .loc-search-kind', (e) => e.classList.contains('loc-search-kind--community')), 'community result is visually marked')
  check(searches.every((q) => q.length >= 3) && searches.length >= 1, 'searched through the backend endpoint (' + searches.join(',') + ')')
  await page.click('.loc-search-list li:first-child')
  check((await input.inputValue()) === 'Shell Ntinda', 'choosing a community place fills the field with its name')
  await browser.close(); console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
