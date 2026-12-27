// The Telemetry page must open with no vehicle selected (it used to crash: snapshot is null).
const { chromium } = require('playwright')
const BASE = process.env.BASE || 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log(`${ok ? 'PASS' : 'FAIL'}  ${msg}`); if (!ok) fails++ }
;(async () => {
  const browser = await chromium.launch()
  const page = await (await browser.newContext({ viewport: { width: 1400, height: 1000 } })).newPage()
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url())
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'telemetry.manage', 'vehicles.view'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } }) // no vehicles at all
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
  })
  let crashed = false
  page.on('pageerror', (e) => { crashed = true; console.log('PAGEERROR', e.message.slice(0, 200)) })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="TELEMETRY"]')
  await page.waitForSelector('.telemetry-view')
  check(!crashed, 'telemetry opens without a vehicle and does not crash')
  check(/Live telemetry/.test(await page.innerText('.telemetry-view')), 'page heading is shown')
  await browser.close()
  process.exit(fails ? 1 : 0)
})()
