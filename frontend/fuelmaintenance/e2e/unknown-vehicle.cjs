const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, fuel_type: 'diesel', odometer_km: 10040 }
async function run(scope) {
  const browser = await chromium.launch()
  const ctx = await browser.newContext({ viewport: { width: 1300, height: 1000 } })
  const page = await ctx.newPage()
  const posted = []; const queries = []
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url()); const m = route.request().method()
    const list = (r) => route.fulfill({ json: { count: r.length, next: null, previous: null, results: r } })
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['vehicles.view', 'trips.view', 'trips.add', 'trips.edit'], vehicle_scope: scope, limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/trips/summary/')) { queries.push(u.search); const z = { trip_count: 0, distance_km: 0, duration_seconds: 0, fuel_used_liters: 0 }; return route.fulfill({ json: { today: z, this_month: z } }) }
    if (u.pathname.endsWith('/trips/start/') || (u.pathname.endsWith('/trips/') && m === 'POST')) { posted.push(JSON.parse(route.request().postData())); return route.fulfill({ status: 201, json: { id: 't1', ...posted.at(-1), vehicle: null, ended_at: null } }) }
    if (u.pathname.endsWith('/trips/')) return list([])
    if (u.pathname.endsWith('/vehicles/')) return list([VEH])
    return list([])
  })
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
    localStorage.setItem('fuelmaintenance.odometerPrompt', 'off')
  })
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="TRIPS"]')
  await page.waitForSelector('.trips-heading')
  return { browser, page, posted, queries }
}
;(async () => {
  let { browser, page, posted, queries } = await run('all')
  check(await page.locator('.trip-vehicle-bar').count() === 1, 'unrestricted user can pick "unknown vehicle"')
  await page.click('button:has-text("Other / unknown vehicle")')
  check(await page.locator('[data-testid=unknown-vehicle-note]').count() === 1, 'explains nothing is attached to stored vehicles')
  await page.fill('input[placeholder="e.g. Kampala"]', 'Kampala')
  await page.click('button:has-text("START ODOMETER TRIP")')
  await page.waitForTimeout(400)
  check(posted.length === 1 && !('vehicle' in posted[0]), 'trip is sent without any vehicle')
  check(queries.some((q) => q.includes('vehicle=none')), 'history is loaded for unknown-vehicle trips')
  await browser.close()
  ;({ browser, page } = await run('assigned'))
  check(await page.locator('.trip-vehicle-bar').count() === 0, 'assigned-only users do not get the unknown-vehicle option')
  await browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
