const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const PRO = { id: 2, key: 'personal-pro', name: 'Personal Pro', kind: 'personal', description: '', is_public: true, is_default: false, is_system: true, is_active: true, limits: { vehicles: 5, members: 1, share_links: 10, drivers: 0 }, entitlements: ['costs.view'], price_config: { monthly: 10000, currency: 'UGX' } }
;(async () => {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 1000 } })).newPage()
  let posted = null, patched = null
  await page.route('**/api/v1/**', async (route) => {
    const u = route.request().url(); const m = route.request().method()
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'a1', is_superuser: true, is_staff: true, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.includes('/access/permissions/')) return route.fulfill({ json: [{ code: 'costs.view', group: 'Analytics', label: 'Costs' }] })
    if (u.includes('/access/plans/') && m === 'POST') { posted = JSON.parse(route.request().postData()); return route.fulfill({ status: 201, json: { ...posted, id: 9 } }) }
    if (u.match(/\/access\/plans\/\d+\//) && m === 'PATCH') { patched = JSON.parse(route.request().postData()); return route.fulfill({ json: { ...PRO, ...patched } }) }
    if (u.includes('/access/plans/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [PRO] } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'a1', username: 'root', is_superuser: true, is_staff: true }))
  })
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + '/super-admin/plans'); await page.waitForSelector('text=Personal Pro')
  await page.click('button:has-text("Edit")'); await page.waitForSelector('[role=dialog]')
  check(await page.inputValue('input[aria-label="Active vehicles limit"]') === '5', 'edit form shows the vehicle limit as a number')
  check(await page.inputValue('input[aria-label="Monthly price"]') === '10000', 'edit form shows the monthly price')
  await page.fill('input[aria-label="Monthly price"]', '12000')
  await page.fill('input[aria-label="Live trip links limit"]', '20')
  await page.click('[role=dialog] button:has-text("Save changes")'); await page.waitForTimeout(500)
  check(patched && patched.price_config.monthly === 12000 && patched.limits.share_links === 20 && patched.limits.vehicles === 5, 'PATCH carries structured limits and price: ' + JSON.stringify(patched && [patched.limits, patched.price_config]))
  await page.click('button:has-text("Add plan")')
  await page.waitForSelector('[role=dialog]')
  await page.fill('[role=dialog] input[placeholder="personal-pro"]', 'club')
  await page.fill('[role=dialog] input[placeholder="Personal Pro"]', 'Club')
  await page.check('label:has-text("Unlimited") >> nth=0')
  await page.fill('input[aria-label="Monthly price"]', '5000')
  await page.click('[role=dialog] button:has-text("Create")'); await page.waitForTimeout(500)
  check(posted && posted.limits.vehicles === null && posted.limits.members === 1 && posted.price_config.monthly === 5000 && posted.price_config.currency === 'UGX', 'create sends unlimited vehicles and the price: ' + JSON.stringify(posted && [posted.limits, posted.price_config]))
  await browser.close(); console.log(fails ? 'FAILED' : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})().catch((e) => { console.error(e); process.exit(1) })
