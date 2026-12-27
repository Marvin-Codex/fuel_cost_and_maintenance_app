const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', plate_number: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', tank_capacity_liters: 80 }
const T0 = Date.parse('2026-12-20T08:00:00Z')
const TRIP = { id: 't1', vehicle: 'v1', start_location: 'Ntinda', destination: 'Entebbe', started_at: new Date(T0).toISOString(), ended_at: new Date(T0 + 600000).toISOString(), distance_km: '5.00', duration_seconds: 600, average_speed_kmh: 30 }
const PTS = Array.from({ length: 8 }, (_, i) => ({ latitude: 0.3 + i * 0.002, longitude: 32.6, timestamp: new Date(T0 + i * 60000).toISOString(), speed_kmh: 30 }))
const SHARED = { trip: { start_location: '', destination: '', started_at: TRIP.started_at, ended_at: TRIP.ended_at }, points: PTS, stats: { point_count: 8, distance_km: 1.5, duration_seconds: 420, avg_speed_kmh: 12.9, moving_speed_kmh: 30, max_speed_kmh: 30, moving_seconds: 420, stopped_seconds: 0, started_at: TRIP.started_at, ended_at: PTS[7].timestamp }, trimmed: true, expires_at: '2026-12-30T08:00:00Z' }
;(async () => {
  const browser = await chromium.launch()
  // 1. Public page: no session at all.
  {
    const page = await (await browser.newContext({ viewport: { width: 1200, height: 900 } })).newPage()
    await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
    let sentAuth = false
    await page.route('**/api/v1/shared-trips/**', (r) => {
      sentAuth = !!r.request().headers().authorization
      return r.request().url().includes('/dead/') ? r.fulfill({ status: 404, json: { detail: 'x' } }) : r.fulfill({ json: SHARED })
    })
    page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
    await page.goto(BASE + '/shared/trip/abc123')
    await page.waitForSelector('.tr-stats', { timeout: 8000 })
    check(new URL(page.url()).pathname === '/shared/trip/abc123', 'not redirected to login')
    check((await page.innerText('main')).includes('hidden for privacy'), 'says the ends are hidden')
    check((await page.$$('button[aria-label="Close replay"]')).length === 0, 'no close button on the public page')
    check(!sentAuth, 'no auth header sent')
    await page.click('button[aria-label="Go to end"]')
    check((await page.$$('.tr-row')).length >= 5, 'replay works (points listed)')
    await page.goto(BASE + '/shared/trip/dead/')
    await page.waitForSelector('[role="alert"]')
    check(/no longer available/.test(await page.innerText('[role="alert"]')), 'dead link shows a plain message')
  }
  // 2. Owner flow.
  {
    const page = await (await browser.newContext({ viewport: { width: 1300, height: 1000 } })).newPage()
    const shares = []
    let created = null
    await page.route('**/api/v1/**', async (route) => {
      const u = new URL(route.request().url()); const m = route.request().method()
      if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'vehicles.view', 'trips.view', 'trips.create', 'trips.edit', 'trips.share'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
      if (/\/trips\/t1\/shares\/[0-9a-f-]{36}\/$/.test(u.pathname) && m === 'DELETE') { shares.length = 0; return route.fulfill({ status: 204 }) }
      if (u.pathname.endsWith('/trips/t1/shares/')) {
        if (m === 'POST') {
          created = JSON.parse(route.request().postData())
          const s = { id: '11111111-1111-1111-1111-111111111111', active: true, expires_at: '2026-12-24T08:00:00Z', view_count: 0, url: 'http://localhost:5173/shared/trip/SECRET' }
          shares.push({ ...s, url: undefined }); return route.fulfill({ status: 201, json: s })
        }
        return route.fulfill({ json: shares })
      }
      if (u.pathname.endsWith('/trips/summary/')) { const z = { trip_count: 0, distance_km: 0, duration_seconds: 0, fuel_used_liters: 0 }; return route.fulfill({ json: { today: z, this_month: z } }) }
      if (u.pathname.endsWith('/trips/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [TRIP] } })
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
    await page.click('.trip-history-row')
    await page.click('button:has-text("SHARE")')
    await page.selectOption('.sh-form select', '168')
    await page.uncheck('.sh-form input[type=checkbox] >> nth=0')
    await page.click('button:has-text("CREATE LINK")')
    await page.waitForSelector('.sh-fresh input')
    check((await page.inputValue('.sh-fresh input')).endsWith('/shared/trip/SECRET'), 'link shown after creating')
    check(created.expires_in_hours === 168 && created.trim_ends === false && created.show_places === false, 'options sent to the server')
    check((await page.innerText('.sh-list')).includes('0 views'), 'active link listed without its URL')
    await page.click('button:has-text("REVOKE")')
    await page.waitForFunction(() => !document.querySelector('.sh-list'))
    check(true, 'revoking removes it from the list')
  }
  await browser.close(); console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
