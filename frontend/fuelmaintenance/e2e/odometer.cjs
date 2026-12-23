const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', tank_capacity_liters: 80, odometer_km: 10040 }
;(async () => {
  const browser = await chromium.launch()
  const ctx = await browser.newContext({ viewport: { width: 1300, height: 1000 }, geolocation: { latitude: 0.3, longitude: 32.6 }, permissions: ['geolocation'] })
  const page = await ctx.newPage()
  const posted = []
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url()); const m = route.request().method()
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'vehicles.view', 'trips.view', 'trips.add', 'trips.edit'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/vehicles/v1/odometer/')) {
      if (m === 'POST') { posted.push(JSON.parse(route.request().postData()).reading); return route.fulfill({ json: { odometer_km: posted.at(-1), confirmed_km: posted.at(-1), is_estimated: false } }) }
      return route.fulfill({ json: { odometer_km: 10040, confirmed_km: 10000, is_estimated: true, updated_at: null } })
    }
    if (u.pathname.endsWith('/trips/summary/')) { const z = { trip_count: 0, distance_km: 0, duration_seconds: 0, fuel_used_liters: 0 }; return route.fulfill({ json: { today: z, this_month: z } }) }
    if (u.pathname.endsWith('/trips/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.pathname.endsWith('/vehicles/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [VEH] } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
  })
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="TRIPS"]')

  await page.click('button:has-text("START TRIP")')
  await page.waitForSelector('.odo-dialog')
  const text = await page.innerText('.odo-dialog')
  check(/recalibrate/.test(text) && /optional/.test(text) && /oil changes/.test(text), 'friendly explanation shown')
  check(/10,040 km.*estimated/.test(text), 'shows the tracked odometer and that it is an estimate')
  await page.fill('.odo-dialog input[type=number]', '9000')
  await page.click('button:has-text("SAVE READING")')
  check(/lower than the last reading/.test(await page.innerText('.odo-dialog')), 'refuses a reading below the confirmed one')
  await page.fill('.odo-dialog input[type=number]', '10052')
  await page.click('button:has-text("SAVE READING")')
  await page.waitForSelector('.odo-dialog', { state: 'detached' })
  check(posted.length === 1 && posted[0] === 10052, 'reading posted to the vehicle odometer endpoint')
  await page.waitForSelector('text=RECORDING')
  check(true, 'trip started after the prompt')
  await page.evaluate(() => Object.keys(localStorage).filter((k) => /trip/i.test(k) && !/odometerPrompt/.test(k)).forEach((k) => localStorage.removeItem(k)))
  // Skipping never blocks and "don't ask again" sticks.
  await page.reload(); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="TRIPS"]')
  await page.click('button:has-text("START TRIP")')
  await page.waitForSelector('.odo-dialog')
  await page.check('.odo-check input')
  await page.click('button:has-text("SKIP")')
  await page.waitForSelector('text=RECORDING')
  check(posted.length === 1, 'skipping posts nothing and the trip still starts')
  check((await page.evaluate(() => localStorage.getItem('fuelmaintenance.odometerPrompt'))) === 'off', 'dont-ask-again remembered')
  check(!(await page.isChecked('.trips-odo-toggle input')), 'toggle reflects it, so it can be turned back on')
  await browser.close(); console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
