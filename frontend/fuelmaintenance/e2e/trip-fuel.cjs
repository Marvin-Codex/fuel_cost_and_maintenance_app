const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', tank_capacity_liters: 80, odometer_km: 10040 }
const OLD = { id: 'f0', vehicle: 'v1', purchased_at: new Date().toISOString(), quantity_liters: '20.000', total_cost: '90000.00', trip: null }
;(async () => {
  const browser = await chromium.launch()
  const ctx = await browser.newContext({ viewport: { width: 1300, height: 1000 } })
  const page = await ctx.newPage()
  const created = []; const patched = []; let started = false
  const trip = { id: 't1', vehicle: 'v1', start_location: 'Kampala', destination: 'Entebbe', started_at: new Date().toISOString(), ended_at: null, start_odometer_km: 10040 }
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url()); const m = route.request().method()
    const list = (r) => route.fulfill({ json: { count: r.length, next: null, previous: null, results: r } })
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['vehicles.view', 'trips.view', 'trips.add', 'trips.edit', 'fuel.view', 'fuel.add'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/odometer/')) return route.fulfill({ json: { odometer_km: 10040, confirmed_km: 10000, is_estimated: true } })
    if (u.pathname.endsWith('/fuel-prices/current/')) return route.fulfill({ json: { diesel: { price_per_litre: '4500' } } })
    if (u.pathname.endsWith('/fuel-status/')) return route.fulfill({ json: { attached: [], attachable: [], estimate: { fuel_used_liters: 3.5, fuel_cost: 15750, tank_now_liters: 41, basis: 'default' } } })
    if (u.pathname.endsWith('/fuel-records/') && m === 'POST') { const b = JSON.parse(route.request().postData()); created.push(b); return route.fulfill({ status: 201, json: { id: 'f' + created.length, ...b } }) }
    if (/\/fuel-records\/f\w+\/$/.test(u.pathname) && m === 'PATCH') { patched.push([u.pathname, JSON.parse(route.request().postData())]); return route.fulfill({ json: {} }) }
    if (u.pathname.endsWith('/fuel-records/')) return list(u.searchParams.get('unattached') ? [OLD] : [])
    if (u.pathname.endsWith('/trips/summary/')) { const z = { trip_count: 0, distance_km: 0, duration_seconds: 0, fuel_used_liters: 0 }; return route.fulfill({ json: { today: z, this_month: z } }) }
    if (u.pathname.endsWith('/trips/start/') || (u.pathname.endsWith('/trips/') && m === 'POST')) { started = true; return route.fulfill({ status: 201, json: trip }) }
    if (u.pathname.endsWith('/trips/')) return list(started ? [trip] : [])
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

  await page.fill('input[placeholder="e.g. Kampala"]', 'Kampala')
  await page.click('button:has-text("START ODOMETER TRIP")')
  await page.waitForSelector('#refill-title')
  check(/Before you set off/.test(await page.innerText('#refill-title')), 'refill prompt shown before starting')
  await page.click('button:has-text("ATTACH EXISTING")')
  check(await page.locator('.odo-dialog button:has-text("90,000")').count() === 1, 'unattached refill offered')
  await page.click('button:has-text("LOG A REFILL")')
  check((await page.inputValue('input[aria-label="Price per unit"]')) === '4500', 'price prefilled from the fuel type price')
  await page.fill('input[aria-label="Fuel added"]', '30')
  await page.click('button:has-text("SAVE REFILL")')
  await page.waitForSelector('#refill-title', { state: 'detached' })
  check(created.length === 1 && created[0].quantity_liters === 30 && created[0].fuel_type === 'diesel' && created[0].unit_price === 4500, 'refill logged with litres, price and vehicle fuel type')
  await page.waitForSelector('text=Trip in progress')
  await page.waitForTimeout(300)
  check(patched.some(([p, b]) => p.includes('/f1/') && b.trip === 't1'), 'refill attached to the trip once it exists')
  check(/FUEL USED/.test(await page.innerText('[data-testid=trip-fuel-estimate]')), 'live estimate shown during the trip')
  await page.click('button:has-text("LOG FUEL")')
  check(/Log fuel for this trip/.test(await page.innerText('#refill-title')), 'can log more fuel during the trip')
  await page.fill('input[aria-label="Fuel added"]', '10')
  await page.click('button:has-text("SAVE REFILL")')
  await page.waitForSelector('#refill-title', { state: 'detached' })
  check(created.length === 2 && created[1].trip === 't1', 'mid-trip refill is created on the trip')
  await browser.close(); console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
