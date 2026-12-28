const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const KINDS = [['accident', 'Accident'], ['pothole', 'Pothole / bad road']].map(([value, label]) => ({ value, label }))
const stats = (period) => ({
  period, days: 30, since: '2026-11-28T00:00:00Z', total: period === 'week' ? 1 : 3, repeat_areas: period === 'week' ? 0 : 1,
  by_kind: { accident: 2, pothole: 1 }, by_status: { active: 2, resolved: 1 }, daily: [{ day: '2026-12-20', count: 2 }, { day: '2026-12-26', count: 1 }],
  hotspots: [{ latitude: 0.3476, longitude: 32.5825, count: 3, repeat: true, by_kind: { accident: 2, pothole: 1 }, first_at: '2026-12-01T10:00:00Z', last_at: '2026-12-27T10:00:00Z', live_now: 1, near: 'Shell Kampala Rd' }],
  points: [{ id: 'a', kind: 'accident', status: 'active', note: 'Two cars', latitude: 0.3476, longitude: 32.5825, created_at: '2026-12-27T10:00:00Z', confirm_count: 2, clear_count: 0, live: true }, { id: 'b', kind: 'pothole', status: 'resolved', note: '', latitude: 0.3479, longitude: 32.5828, created_at: '2026-12-20T10:00:00Z', confirm_count: 0, clear_count: 3, live: false }],
  truncated: false, kinds: KINDS,
})
async function run(user, path) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 1000 } })).newPage()
  const calls = []
  await page.route('**/api/v1/**', async (route) => {
    const u = route.request().url()
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u', is_superuser: !!user.is_superuser, is_staff: true, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.includes('/incident-stats/')) { calls.push(new URL(u).searchParams.toString()); return route.fulfill({ json: stats(new URL(u).searchParams.get('period')) }) }
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript((u) => { localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r'); localStorage.setItem('fuelmaintenance.user', JSON.stringify(u)) }, user)
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + path)
  return { browser, page, calls }
}
;(async () => {
  let { browser, page, calls } = await run({ id: 'a', username: 'root', is_superuser: true, is_staff: true }, '/super-admin/incidents')
  await page.waitForSelector('text=Incident history'); await page.waitForSelector('.inc-row')
  check(await page.isVisible('.inc-map .leaflet-container'), 'superadmin page shows the map')
  check((await page.innerText('.inc-row')).includes('Near Shell Kampala Rd'), 'hotspot lists the area and counts')
  check(await page.$$eval('.leaflet-interactive', (n) => n.length) >= 2, 'reports are drawn on the map')
  await page.click('button:has-text("Past week")'); await page.waitForFunction(() => document.querySelector('.inc-big')?.textContent === '1')
  check(calls.some((c) => c.includes('period=week')), 'changing the period queries the server')
  await page.click('.inc-chip:has-text("Accident")'); await page.waitForTimeout(300)
  check(calls.some((c) => c.includes('kind=accident')), 'kind filter is sent')
  check((await page.$$eval('nav.sidebar-nav button', (b) => b.map((x) => x.textContent.trim()))).includes('INCIDENTS'), 'INCIDENTS is in the superadmin sidebar')
  await browser.close()
  ;({ browser, page, calls } = await run({ id: 's', username: 'mod', is_superuser: false, is_staff: true }, '/dashboard'))
  await page.waitForSelector('nav.sidebar-nav'); await page.click('nav.sidebar-nav button[title="INCIDENTS"]')
  await page.waitForSelector('.inc-row')
  check(true, 'staff reach the incidents page from their sidebar')
  await browser.close()
  console.log(fails ? 'FAILED' : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})().catch((e) => { console.error(e); process.exit(1) })
