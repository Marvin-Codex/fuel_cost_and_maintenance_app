const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
async function main() {
  const browser = await chromium.launch()
  const page = await (await browser.newContext({ viewport: { width: 1300, height: 900 } })).newPage()
  let me = { id: 'u1', username: 'amina', email: 'a@x.com', first_name: 'Amina', last_name: '', date_joined: '2026-01-05T00:00:00Z' }
  let patched = null; let pwBody = null; let pwOk = false
  let sessionsList = [{ id: 's1', device: 'Chrome on Windows', ip_address: '1.2.3.4', created_at: '2026-12-01T10:00:00Z', last_seen_at: '2026-12-28T10:00:00Z', current: true }, { id: 's2', device: 'Mobile app', ip_address: '5.6.7.8', created_at: '2026-12-02T10:00:00Z', last_seen_at: '2026-12-27T10:00:00Z', current: false }]
  await page.route('**/api/v1/**', async (route) => {
    const p = new URL(route.request().url()).pathname; const m = route.request().method()
    if (p.endsWith('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: 'u1', is_superuser: false, is_staff: false, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { key: 'personal-free', name: 'Personal' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view', 'vehicles.view', 'workspace.manage'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (p.endsWith('/auth/me/') && m === 'GET') return route.fulfill({ json: me })
    if (p.endsWith('/auth/me/') && m === 'PATCH') { patched = JSON.parse(route.request().postData()); me = { ...me, ...patched }; return route.fulfill({ json: me }) }
    if (p.endsWith('/auth/sessions/') && m === 'GET') return route.fulfill({ json: sessionsList })
    if (p.endsWith('/auth/sessions/revoke-others/')) { sessionsList = sessionsList.filter((s) => s.current); return route.fulfill({ json: { signed_out: 1 } }) }
    if (p.endsWith('/auth/password/') && pwOk) { pwBody = JSON.parse(route.request().postData()); sessionsList = sessionsList.filter((s) => s.current); return route.fulfill({ json: { detail: 'ok', access: 'newA', refresh: 'newR' } }) }
    if (p.endsWith('/auth/password/')) { pwBody = JSON.parse(route.request().postData()); return route.fulfill({ status: 400, json: { current_password: ['Your current password is incorrect.'] } }) }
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
  await page.click('.profile-button'); await page.click('.profile-dropdown >> text=Profile')
  await page.waitForSelector('.profile-page')
  check(page.url().endsWith('/profile'), 'Profile link opens /profile')
  await page.waitForFunction(() => document.querySelector('.profile-page input')?.value === 'Amina')
  check(true, 'profile loads existing details')
  const save = page.locator('button:has-text("Save changes")')
  check(await save.isDisabled(), 'save is disabled until something changes')
  await page.fill('.profile-page label:has-text("Last name") input', 'Nakato')
  await save.click(); await page.waitForSelector('text=Profile saved.')
  check(patched && patched.last_name === 'Nakato', 'PATCH sent with the new last name')
  await page.fill('label:has-text("Current password") input', 'bad')
  await page.fill('label:has-text("New password") input', 'brand-new-pass-9')
  await page.fill('label:has-text("Repeat new password") input', 'different-pass-9')
  await page.click('button:has-text("Update password")')
  check(await page.isVisible('text=do not match') && !pwBody, 'mismatched passwords are caught before sending')
  await page.fill('label:has-text("Repeat new password") input', 'brand-new-pass-9')
  await page.click('button:has-text("Update password")'); await page.waitForSelector('text=current password is incorrect')
  check(pwBody && pwBody.current_password === 'bad', 'server error is shown')
  await page.waitForSelector('.session-row:has-text("Mobile app")')
  check(await page.isVisible('.session-row:has-text("This device")'), 'sessions list marks this device')
  await page.click('button:has-text("Sign out all other devices")'); await page.waitForSelector('text=Signed out 1 other device.')
  check(!(await page.isVisible('.session-row:has-text("Mobile app")')), 'other device disappears after sign-out')
  pwOk = true
  await page.fill('label:has-text("Current password") input', 'old-pass-123')
  await page.fill('label:has-text("New password") input', 'brand-new-pass-9')
  await page.fill('label:has-text("Repeat new password") input', 'brand-new-pass-9')
  await page.click('button:has-text("Update password")'); await page.waitForSelector('text=other devices were signed out')
  check(await page.evaluate(() => localStorage.getItem('fuelmaintenance.accessToken')) === 'newA', 'fresh tokens are stored after a password change')
  await page.click('button:has-text("Settings")')
  await page.waitForURL('**/dashboard')
  check(true, 'Settings returns to the dashboard')
  await page.click('.profile-button'); await page.click('.profile-dropdown >> text=Settings')
  await page.waitForSelector('.system-page, [class*="system"]')
  check(/SYSTEM|settings|units|currency/i.test(await page.innerText('body')), 'Settings link opens the System tab')
  await browser.close()
  console.log(fails ? 'FAILED' : 'ALL PASSED'); process.exit(fails ? 1 : 0)
}
main().catch((e) => { console.error(e); process.exit(1) })
