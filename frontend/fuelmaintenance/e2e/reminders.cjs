const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const VEH = { id: 'v1', name: 'Hilux', license_plate: 'UAA 001A', status: 'active', is_active: true, make: 'Toyota', model: 'Hilux', fuel_type: 'diesel', tank_capacity_liters: 80, odometer_km: 10040 }
const list = (r) => ({ count: r.length, next: null, previous: null, results: r })
;(async () => {
  const browser = await chromium.launch()
  const ctx = await browser.newContext({ viewport: { width: 1300, height: 1000 } })
  const page = await ctx.newPage()
  let reminders = [{ id: 'r1', vehicle: 'v1', service_type: 'Brake Inspection', due_odometer_km: 10500, km_remaining: 460, computed_status: 'upcoming', status: 'open', repeat_every_km: 5000, repeat_every_months: null }]
  let records = []
  let listCalls = 0
  const postedReminder = []; const dismissed = []
  await page.route('**/api/v1/**', async (route) => {
    const u = new URL(route.request().url()); const m = route.request().method()
    if (u.pathname.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'vehicles.view', 'maintenance.view', 'maintenance.add', 'maintenance.edit'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.pathname.endsWith('/maintenance-records/') && m === 'POST') {
      const body = JSON.parse(route.request().postData())
      const rec = { id: 'rec1', ...body }
      records = [rec]; return route.fulfill({ status: 201, json: rec })
    }
    if (u.pathname.endsWith('/maintenance-records/summary/')) return route.fulfill({ json: { this_month_cost: 0, this_year_cost: 0, average_cost: 0 } })
    if (u.pathname.endsWith('/maintenance-records/')) { listCalls++; if (listCalls > 1) await new Promise((r) => setTimeout(r, 4000)); return route.fulfill({ json: list(records) }) }
    if (u.pathname.endsWith('/maintenance-reminders/') && m === 'POST') {
      const body = JSON.parse(route.request().postData()); postedReminder.push(body)
      const created = { id: 'r2', status: 'open', computed_status: 'upcoming', km_remaining: null, ...body }
      reminders = [created, ...reminders]; return route.fulfill({ status: 201, json: created })
    }
    if (u.pathname.endsWith('/maintenance-reminders/r1/dismiss/')) { dismissed.push('r1'); reminders = reminders.filter((x) => x.id !== 'r1'); return route.fulfill({ json: { id: 'r1', status: 'dismissed' } }) }
    if (u.pathname.endsWith('/maintenance-reminders/')) return route.fulfill({ json: list(reminders) })
    if (u.pathname.endsWith('/vehicles/')) return route.fulfill({ json: list([VEH]) })
    return route.fulfill({ json: list([]) })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(() => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify({ id: 'u1', username: 'amina' }))
  })
  page.on('pageerror', (e) => { console.log('PAGEERROR', e.message.slice(0, 200)); fails++ })
  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="SERVICE"]')
  await page.waitForSelector('text=Brake Inspection')
  check(/Repeats every 5,000 km/.test(await page.innerText('.upcoming-list')), 'repeat rule shown on the reminder')

  // Logging a service shows up at once even though the background refresh is slow.
  await page.click('button:has-text("ADD SERVICE")')
  await page.fill('input[name=cost]', '180000')
  await page.fill('input[name=odometer_km]', '10040')
  const t0 = Date.now()
  await page.click('button:has-text("SAVE SERVICE")')
  await page.waitForSelector('.service-history-row')
  check(Date.now() - t0 < 3000, 'new service appears immediately (not after the slow refresh)')

  // Create a repeating reminder.
  await page.click('button:has-text("ADD REMINDER")')
  await page.fill('input[name=service_type]', 'Oil Change')
  await page.fill('input[name=due_odometer_km]', '15000')
  await page.fill('input[name=repeat_every_km]', '5000')
  await page.fill('input[name=repeat_every_months]', '6')
  await page.click('button:has-text("SAVE REMINDER")')
  await page.waitForSelector('text=Reminder for Oil Change added.')
  const b = postedReminder[0] || {}
  check(b.due_odometer_km === 15000 && b.repeat_every_km === 5000 && b.repeat_every_months === 6 && b.service_type === 'Oil Change', 'reminder posted with due reading and repeat rules')
  check(/Oil Change/.test(await page.innerText('.upcoming-list')), 'new reminder listed')

  // A reminder needs a due date or reading.
  await page.click('button:has-text("ADD REMINDER")')
  await page.fill('input[name=service_type]', 'Timing Belt')
  await page.click('button:has-text("SAVE REMINDER")')
  check(/due odometer reading, a due date/.test(await page.innerText('.services-view')), 'refuses a reminder with no due value')
  await page.click('button:has-text("CANCEL")')

  await page.click('.upcoming-row:has-text("Brake Inspection") button:has-text("SKIP")')
  await page.waitForSelector('text=Brake Inspection dismissed.')
  check(dismissed.length === 1, 'skip dismisses the reminder')
  await browser.close(); console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
