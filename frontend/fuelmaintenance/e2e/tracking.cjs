const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = [{ id: 'v1', name: 'Hilux', plate_number: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel' }]
const now = Date.now()
const T1 = { id: 't1', name: 'Hilux tracker', identifier: '356307042441013', protocol: 'gt06', vehicle: 'v1', vehicle_name: 'Hilux', state: 'moving', last_seen_at: new Date(now).toISOString(), last: { latitude: 0.3476, longitude: 32.5825, speed_kmh: 42.4, heading: 90, ignition: true, battery_v: 12.4, odometer_m: 0, observed_at: new Date(now - 60000).toISOString() } }
const T2 = { id: 't2', name: 'Spare', identifier: '999900001111', protocol: '', vehicle: null, vehicle_name: null, state: 'offline', last_seen_at: null, last: null }

async function run(perms, fn) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 900 } })).newPage()
  const seen = { posted: null, historyCalls: 0 }
  let trackers = [T1, T2]
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url()); const m = route.request().method()
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: perms, vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/trackers/fleet/')) return route.fulfill({ json: trackers.filter((t) => t.last) })
    if (u.pathname.endsWith('/trackers/history/')) { seen.historyCalls++; return route.fulfill({ json: { count: 3, total: 3, truncated: false, positions: [{ latitude: 0.34, longitude: 32.57, speed_kmh: 0, observed_at: '2026-12-20T08:00:00Z' }, { latitude: 0.345, longitude: 32.58, speed_kmh: 36, observed_at: '2026-12-20T08:00:02Z' }, { latitude: 0.3476, longitude: 32.5825, speed_kmh: 0, observed_at: '2026-12-20T08:00:04Z' }] } }) }
    if (u.pathname.endsWith('/trackers/') && m === 'POST') { seen.posted = JSON.parse(route.request().postData()); return route.fulfill({ status: 201, json: { tracker: { ...T2, id: 't3', name: seen.posted.name, identifier: seen.posted.identifier }, token: 'tok_' + 'a'.repeat(40) } }) }
    if (u.pathname.endsWith('/trackers/')) return route.fulfill({ json: trackers })
    if (u.pathname.endsWith('/vehicles/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: VEH } })
    if (u.pathname.endsWith('/trips/summary/')) { const z = { trip_count: 0, distance_km: 0, duration_seconds: 0, fuel_used_liters: 0 }; return route.fulfill({ json: { today: z, this_month: z } }) }
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
  })
  page.on('pageerror', (e) => console.log('PAGEERROR', e.message.slice(0, 200)))
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  const labels = await page.$$eval('nav.sidebar-nav button', (b) => b.map((x) => x.getAttribute('title') || x.textContent.trim()))
  await fn(page, seen, labels)
  await browser.close()
}

;(async () => {
  await run(['analytics.view', 'vehicles.view', 'telemetry.manage'], async (page, seen, labels) => {
    check(labels.includes('TRACKING'), 'TRACKING is in the sidebar for a member with analytics.view')
    await page.click('nav.sidebar-nav button[title="TRACKING"]')
    await page.waitForSelector('.tk-item')
    check((await page.$$('.tk-pin')).length === 1, 'one live marker for the tracker that has a position')
    const first = await page.innerText('.tk-item:first-child')
    check(/Hilux/.test(first) && /Moving/.test(first) && /42 km\/h/.test(first), 'list shows vehicle, state and speed: ' + first.replace(/\s+/g, ' ').slice(0, 70))
    check(/Offline/.test(await page.innerText('.tk-item:nth-child(2)')) && /no signal yet/.test(await page.innerText('.tk-item:nth-child(2)')), 'a tracker that never reported reads Offline / no signal yet')
    await page.click('.tk-trail button:has-text("6 h")')
    await page.waitForSelector('.leaflet-overlay-pane path')
    check(seen.historyCalls === 1, 'route trail drawn from history')
    check(/Harsh braking/.test(await page.innerText('.ins-sum')) && /BRAKING\s*1/.test(await page.innerText('.ins-sum')), 'tracker trail shows driving insights')
    await page.click('button:has-text("ADD TRACKER")')
    await page.fill('input[placeholder="Hilux tracker"]', 'New tracker'); await page.fill('input[placeholder="356307042441013"]', '123456789012345')
    await page.selectOption('.tk-form select', 'v1')
    await page.click('.tk-form button[type=submit]')
    await page.waitForSelector('.tk-token')
    check(seen.posted?.identifier === '123456789012345' && seen.posted?.vehicle === 'v1', 'registration sent identifier and vehicle')
    check((await page.innerText('.tk-token code')).startsWith('tok_'), 'the key is shown once after registering')
    await page.click('.tk-token button:has-text("Done")')
    check((await page.$('.tk-token')) === null, 'key card disappears after Done')
  })
  await run(['analytics.view', 'vehicles.view'], async (page, seen, labels) => {
    await page.click('nav.sidebar-nav button[title="TRACKING"]'); await page.waitForSelector('.tk-item')
    check((await page.$('button:has-text("ADD TRACKER")')) === null, 'a viewer without telemetry.manage has no Add button')
    check((await page.$('.tk-manage')) === null, 'and no remove/assign controls')
  })
  await run(['fuel.view'], async (page, seen, labels) => {
    check(!labels.includes('TRACKING'), 'a role without analytics.view does not even see the TRACKING link')
  })
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
