const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEHS = [
  { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', odometer_km: 10040 },
  { id: 'v2', name: 'Premio', license_plate: 'UBB 002B', status: 'active', is_active: true, make: 'Toyota', model: 'Premio', fuel_type: 'petrol', odometer_km: 500 },
]
const M = { label: 'Total', total_expense: 398000, fuel_cost: 298000, maintenance_cost: 100000, fuel_liters: 60, fuel_fill_ups: 3, avg_fuel_price: 4967, maintenance_count: 1, avg_service_cost: 100000, trip_count: 1, distance_km: 60, avg_trip_km: 60, longest_trip_km: 60, duration_seconds: 3600, avg_trip_seconds: 3600, avg_speed_kmh: 60, max_speed_kmh: 90, trip_fuel_liters: 6, avg_consumption_l100: 10, cost_per_km: 6633, fuel_cost_per_km: 4966, overspeed_events: 2, hard_braking_events: 1, idling_seconds: 120 }
const MV = (o) => ({ id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', fuel_type: 'diesel', fuel_cost: 150000, maintenance_cost: 50000, total_cost: 200000, distance_km: 100, distance_basis: 'trips', trip_count: 2, avg_trip_km: 50, cost_per_km: 2000, fuel_cost_per_km: 1500, cost_per_trip: 100000, avg_monthly_cost: 100000, comparable: true, rank: 2, monthly: [{ month: '2026-03', fuel_cost: 150000, maintenance_cost: 0, total_cost: 150000 }, { month: '2026-04', fuel_cost: 0, maintenance_cost: 50000, total_cost: 50000 }], ...o })
async function main() {
  const browser = await chromium.launch()
  const page = await (await browser.newContext({ viewport: { width: 1400, height: 1000 } })).newPage()
  const costQ = []
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url())
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'fuel.view', 'vehicles.view', 'costs.view', 'fuel.alerts'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/dashboard/costs/')) {
      costQ.push(Object.fromEntries(u.searchParams))
      return route.fulfill({ json: { filters: {}, min_compare_km: 50, vehicles: [MV({ id: 'v2', name: 'Vitz', rank: 1, cost_per_km: 500, total_cost: 50000, fuel_cost: 50000, maintenance_cost: 0, cost_per_trip: 25000 }), MV({}), MV({ id: 'v3', name: 'Spare', rank: null, comparable: false, cost_per_km: null, distance_km: 2 })], comparison: { cheapest_id: 'v2', cheapest_name: 'Vitz', cheapest_cost_per_km: 500, dearest_id: 'v1', dearest_name: 'Hilux', dearest_cost_per_km: 2000, saving_per_100km: 150000 } } })
    }
    if (u.pathname.endsWith('/dashboard/fuel-anomalies/')) return route.fulfill({ json: { days: 90, count: 1, anomalies: [{ record_id: 'r1', vehicle_id: 'v1', vehicle: 'Hilux', date: '2026-04-02', liters: 25, total_cost: 125000, severity: 'high', code: 'consumption_high', message: '25.0 L/100km over the last 100 km, 3.1x its usual 8.0.' }] } })
    if (u.pathname.endsWith('/dashboard/analytics/')) return route.fulfill({ json: { filters: {}, vehicles: [], totals: M, groups: [], fuel_by_type: [], service_by_type: [] } })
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
  await page.click('nav.sidebar-nav button[title="ANALYTICS"]')
  await page.click('.an-tabs button:has-text("VEHICLE COSTS")')
  await page.waitForSelector('.cd-winner')
  const win = await page.innerText('.cd-winner')
  check(/Vitz/.test(win) && /UGX 500\/km/.test(win) && /Hilux costs UGX 2,000\/km/.test(win), 'cheapest vehicle and the gap to the dearest are shown')
  const bars = await page.innerText('.an-panel:has(h3:has-text("Cost per"))')
  check(/#1 Vitz/.test(bars) && /#2 Hilux/.test(bars) && /not enough data/.test(bars), 'vehicles ranked by cost per km; short-distance one is not ranked')
  check((await page.locator('.cd-card').count()) === 3 && /UGX 100,000 · 2 trips/.test(await page.innerText('.cd-card >> nth=1')), 'per-vehicle cards show cost per trip and month')
  check((await page.locator('.cd-month').count()) >= 2, 'monthly bars render')
  check(/Unusual fuel use/.test(await page.innerText('.an-alerts')) && /3\.1x/.test(await page.innerText('.an-alerts')), 'fuel anomaly alert is listed')
  await page.click('.an-vehicles button:has-text("Premio")'); await page.waitForTimeout(300)
  check(costQ.at(-1).vehicle === 'v2', 'vehicle chips filter the cost view')
  check((await page.locator('button:has-text("EXPORT PDF")').count()) === 0, 'summary exports are hidden on the costs tab')
  await browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
}
main()
