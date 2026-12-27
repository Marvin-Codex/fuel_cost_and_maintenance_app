const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', odometer_km: 10040 }
const PLANS = [
  { key: 'personal-free', name: 'Personal', monthly: 0, currency: 'UGX', limits: { vehicles: 1 }, features: [], purchasable: false, is_current: true, description: '' },
  { key: 'personal-pro', name: 'Personal Pro', monthly: 10000, currency: 'UGX', limits: { vehicles: 5 }, features: ['costs.view', 'trips.share'], purchasable: true, is_current: false, description: 'More.' },
]
const BILL = { workspace: { id: 'w1', name: 'Mine' }, plan: PLANS[0], expires_at: null, days_left: null, scheduled_plan: null, limits: { vehicles: { limit: 1, used: 1 } }, pay: { number: '0700123456', name: 'Marvin', currency: 'UGX' }, plans: PLANS, pending: null, requests: [{ id: 'r0', plan: 'personal-pro', plan_name: 'Personal Pro', months: 1, amount: 10000, currency: 'UGX', reference: 'OLD123', status: 'rejected', review_message: 'Amount too low', created_at: '2026-12-01T10:00:00Z', proofs: [] }], history: [] }
async function main() {
  const browser = await chromium.launch()
  const ctx = await browser.newContext({ viewport: { width: 1400, height: 1000 } })
  const page = await ctx.newPage()
  let submitted = null
  let staff = false
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url())
    const p = u.pathname
    if (p.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: staff, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { key: 'personal-free', name: 'Personal' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'fuel.view', 'vehicles.view', 'vehicles.add', 'billing.manage', 'trips.view', 'trips.edit'], vehicle_scope: 'all', limits: { vehicles: { limit: 1, used: 1 } }, version: '1' }] } })
    if (p.endsWith('/billing/requests/') && route.request().method() === 'POST') { submitted = route.request().postData() || ''; return route.fulfill({ status: 201, json: { id: 'r1' } }) }
    if (p.endsWith('/billing/')) return route.fulfill({ json: BILL })
    if (p.endsWith('/billing/admin/payments/')) return route.fulfill({ json: { counts: { pending: 1, approved: 0, rejected: 0 }, results: [{ id: 'r9', workspace: 'Acme', status: 'pending', plan_name: 'Personal Pro', months: 1, amount: 10000, currency: 'UGX', payer_phone: '0771', reference: 'MP999', user: 'amina', user_email: '', current_plan: 'Personal', created_at: '2026-12-02T10:00:00Z', proofs: [], note: '' }] } })
    if (p.endsWith('/dashboard/costs/')) return route.fulfill({ status: 403, json: { code: 'plan_required', detail: 'x', permission: 'costs.view', feature: 'Cost dashboard', required_plan: 'personal-pro', required_plan_name: 'Personal Pro' } })
    if (p.endsWith('/vehicles/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [{ ...VEH, plan_read_only: true }] } })
    if (p.endsWith('/dashboard/analytics/')) return route.fulfill({ json: { filters: {}, vehicles: [], totals: {}, groups: [], fuel_by_type: [], service_by_type: [] } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
    localStorage.setItem('fuelmaintenance.activeTab', 'overview')
  })
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  const nav = await page.innerText('nav.sidebar-nav')
  check(/billing/i.test(nav), 'owner sees Billing in the sidebar')
  check(!/payments/i.test(nav), 'regular user does NOT see Payments in the sidebar')
  check(/read-only/i.test(await page.innerText('body')), 'read-only vehicle banner is shown')
  await page.click('nav.sidebar-nav button[title="BILLING"]')
  await page.waitForSelector('.billing')
  const t = await page.innerText('.billing')
  check(/Amount too low/.test(t), 'rejection message is visible in payment history')
  await page.click('.bill-plan:has-text("Personal Pro") button')
  const form = await page.innerText('.bill-form')
  check(/0700123456/.test(form) && /UGX 10,000/.test(form), 'pay number and amount are shown')
  await page.fill('.bill-form input[inputmode="tel"]', '0771234567')
  await page.fill('.bill-form input[minlength="4"]', 'MP123456')
  await page.fill('.bill-form input[inputmode="decimal"]', '10000')
  await page.setInputFiles('.bill-file input', [
    { name: 'a.png', mimeType: 'image/png', buffer: Buffer.from('iVBORw0KGgo=', 'base64') },
    { name: 'b.png', mimeType: 'image/png', buffer: Buffer.from('iVBORw0KGgo=', 'base64') },
  ])
  check((await page.locator('.bill-thumb').count()) === 2, 'selected screenshots are previewed')
  await page.click('.bill-form button.upgrade-btn')
  await page.waitForTimeout(500)
  check(submitted && /MP123456/.test(submitted) && /personal-pro/.test(submitted), 'payment is submitted as multipart with the reference')
  // plan_required from the API opens the global upgrade dialog
  await page.click('nav.sidebar-nav button[title="ANALYTICS"]')
  await page.click('.an-tabs button:has-text("VEHICLE COSTS")')
  await page.waitForSelector('.upgrade-notice, .upgrade-dialog')
  const un = await page.locator('.upgrade-notice').allInnerTexts(); console.log(JSON.stringify(un)); check(un.some((x) => /Vehicle cost dashboard/.test(x)), 'locked cost dashboard shows an upgrade notice')
  await page.click('.upgrade-notice button')
  await page.waitForSelector('.billing')
  check(true, 'upgrade prompt leads to Billing')
  await browser.close()

  // staff see the payments queue
  const b2 = await chromium.launch()
  const pg = await (await b2.newContext({ viewport: { width: 1400, height: 1000 } })).newPage()
  await pg.route('**/api/v1/**', (route) => {
    const p = new URL(route.request().url()).pathname
    if (p.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 's1', is_superuser: false, is_staff: true, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { key: 'personal-free', name: 'Personal' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'vehicles.view'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (p.endsWith('/billing/admin/payments/')) return route.fulfill({ json: { counts: { pending: 1, approved: 0, rejected: 0 }, results: [{ id: 'r9', workspace: 'Acme', status: 'pending', plan_name: 'Personal Pro', months: 1, amount: 10000, currency: 'UGX', payer_phone: '0771', reference: 'MP999', user: 'amina', user_email: '', current_plan: 'Personal', created_at: '2026-12-02T10:00:00Z', proofs: [], note: '' }] } })
    return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
  })
  await pg.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await pg.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 's1', username: 'staffer', is_staff: true }))
    localStorage.setItem('fuelmaintenance.activeTab', 'payments')
  })
  await pg.goto(BASE + '/dashboard'); await pg.waitForSelector('nav.sidebar-nav')
  await pg.click('nav.sidebar-nav button[title="PAYMENTS"]')
  await pg.waitForSelector('.pay-review')
  check(/Acme/.test(await pg.innerText('.billing')) && /MP999/.test(await pg.innerText('.billing')), 'staff see the pending payment with its reference')
  pg.once('dialog', (d) => d.dismiss())
  await pg.click('.pay-reject')
  check(/reason/i.test(await pg.innerText('.pay-review')), 'rejecting without a message is blocked in the UI')
  await b2.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
}
main()
