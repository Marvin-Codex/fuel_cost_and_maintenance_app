const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEHS = [
  { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', odometer_km: 10040 },
  { id: 'v2', name: 'Premio', license_plate: 'UBB 002B', status: 'active', is_active: true, make: 'Toyota', model: 'Premio', fuel_type: 'petrol', odometer_km: 500 },
]
const M = { label: 'Total', total_expense: 398000, fuel_cost: 298000, maintenance_cost: 100000, fuel_liters: 60, fuel_fill_ups: 3, avg_fuel_price: 4967, maintenance_count: 1, avg_service_cost: 100000, trip_count: 1, distance_km: 60, avg_trip_km: 60, longest_trip_km: 60, duration_seconds: 3600, avg_trip_seconds: 3600, avg_speed_kmh: 60, max_speed_kmh: 90, trip_fuel_liters: 6, avg_consumption_l100: 10, cost_per_km: 6633, fuel_cost_per_km: 4966, overspeed_events: 2, hard_braking_events: 1, idling_seconds: 120 }
async function run(perms, { expectTab }) {
  const browser = await chromium.launch()
  const page = await (await browser.newContext({ viewport: { width: 1400, height: 1000 } })).newPage()
  const queries = []
  const pdfQueries = []
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url())
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: perms, vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/dashboard/analytics/pdf/')) { pdfQueries.push(Object.fromEntries(u.searchParams)); return route.fulfill({ status: 200, contentType: 'application/pdf', body: '%PDF-1.4 test' }) }
    if (u.pathname.endsWith('/dashboard/analytics/')) {
      queries.push(Object.fromEntries(u.searchParams))
      return route.fulfill({ json: { filters: {}, vehicles: [], totals: M, groups: [{ ...M, label: '2026-02' }, { ...M, label: '2026-01', total_expense: 10 }], fuel_by_type: [{ ...M, label: 'diesel' }], service_by_type: [{ ...M, label: 'Oil Change' }] } })
    }
    if (u.pathname.endsWith('/vehicles/')) return route.fulfill({ json: { count: 2, next: null, previous: null, results: VEHS } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
  })
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  const has = (await page.locator('nav.sidebar-nav button[title="ANALYTICS"]').count()) > 0
  check(has === expectTab, `ANALYTICS tab ${expectTab ? 'shown' : 'hidden'} for ${perms.includes('analytics.view') ? 'analytics.view' : 'no analytics permission'}`)
  if (expectTab) {
    await page.click('nav.sidebar-nav button[title="ANALYTICS"]')
    await page.waitForSelector('.an-kpis')
    const text = await page.innerText('.an-kpis')
    check(/UGX 398,000/.test(text) && /UGX 298,000/.test(text) && /60\.0 km/.test(text) && /1h 00m/.test(text) && /60\.0 km\/h/.test(text), 'KPIs show spend, distance, travel time, speed')
    check(queries.at(-1).group_by === 'month' && !!queries.at(-1).from, 'defaults: grouped by month, last 30 days')
    await page.selectOption('.an-filters select >> nth=1', 'vehicle')
    await page.waitForFunction(() => true); await page.waitForTimeout(300)
    check(queries.at(-1).group_by === 'vehicle', 'changing Group by re-queries')
    await page.click('.an-vehicles button:has-text("Premio")')
    await page.waitForTimeout(300)
    check(queries.at(-1).vehicle === 'v2', 'vehicle chip filters by id')
    await page.click('.an-chips button:has-text("All time")')
    await page.waitForTimeout(300)
    check(!queries.at(-1).from && !queries.at(-1).to, 'All time clears the dates')
    await page.click('.an-table th button:has-text("Total spend")')
    await page.waitForTimeout(300)
    check(queries.at(-1).sort === 'total_expense' && queries.at(-1).order === 'desc', 'header click sorts by that column, biggest first')
    check((await page.locator('.an-table tbody tr').count()) === 2 && /Oil Change/.test(await page.innerText('.an-split')), 'table rows and breakdowns render')
    if (perms.includes('analytics.export')) {
      const [download] = await Promise.all([page.waitForEvent('download'), page.click('button:has-text("EXPORT PDF")')])
      check(download.suggestedFilename() === 'analytics-report.pdf' && pdfQueries.length === 1 && pdfQueries[0].sort === 'total_expense' && pdfQueries[0].units === 'metric', 'PDF export downloads with the active filters and units')
    }
    check((await page.locator('button:has-text("EXPORT CSV")').count()) === (perms.includes('analytics.export') ? 1 : 0), 'CSV export only with analytics.export')
  }
  await browser.close()
}
;(async () => {
  await run(['analytics.view', 'analytics.export', 'vehicles.view'], { expectTab: true })
  await run(['vehicles.view', 'fuel.view'], { expectTab: false })
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
