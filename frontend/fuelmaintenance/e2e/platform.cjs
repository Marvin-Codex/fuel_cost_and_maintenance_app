const { chromium } = require('playwright')
const BASE = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const empty = { count: 0, next: null, previous: null, results: [] }
async function open(user) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 900 } })).newPage()
  await page.route('**/api/v1/**', async (route) => {
    const u = route.request().url()
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: { active_workspace: 'w1', user_id: user.id, is_superuser: !!user.is_superuser, is_staff: !!user.is_staff, workspaces: [{ workspace: { id: 'w1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner', name: 'Owner' }, permissions: ['analytics.view'], vehicle_scope: 'all', limits: {}, version: '1' }] } })
    if (u.includes('/place-categories/') || u.includes('/place-specializations/')) return route.fulfill({ json: [] })
    if (u.includes('/places/') || u.includes('/road-reports/') || u.includes('/community-') || u.includes('/place-edits/')) return route.fulfill({ json: empty })
    if (u.includes('superadmin') && !u.includes('workspaces')) return route.fulfill({ json: { metrics: {}, workspaces: [], plans: [] } })
    return route.fulfill({ json: empty })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript((user) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
  }, user)
  return { browser, page }
}
const navLabels = (page) => page.$$eval('nav.sidebar-nav button', (b) => b.map((x) => x.textContent.trim()))
const footer = (page) => page.$eval('.sidebar-footer-copy', (e) => e.innerText.replace(/\s+/g, ' ').trim())
;(async () => {
  const { browser, page } = await open({ id: 'a1', username: 'root', is_superuser: true, is_staff: true })
  const seen = {}
  for (const path of ['/dashboard', '/super-admin/workspaces', '/super-admin/users', '/super-admin/map', '/super-admin/map-review', '/super-admin/vehicle-presets', '/super-admin/ml']) {
    await page.goto(BASE + path); await page.waitForSelector('nav.sidebar-nav'); await page.waitForTimeout(500)
    seen[path] = { nav: await navLabels(page), foot: await footer(page) }
  }
  const ref = JSON.stringify(seen['/dashboard'].nav)
  check(Object.values(seen).every((v) => JSON.stringify(v.nav) === ref), 'identical sidebar on /dashboard and every /super-admin page')
  check(seen['/dashboard'].nav.includes('MAP') && seen['/dashboard'].nav.includes('MAP REVIEW'), 'MAP and MAP REVIEW present everywhere: ' + ref)
  check(Object.values(seen).every((v) => /ACCESS LEVEL\s*SUPER ADMIN/i.test(v.foot)), 'ACCESS LEVEL reads SUPER ADMIN on every page (' + seen['/dashboard'].foot + ')')

  await page.goto(BASE + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click('nav.sidebar-nav button[title="MAP REVIEW"]'); await page.waitForURL('**/super-admin/map-review'); await page.waitForSelector('[role=tablist]')
  check(true, 'dashboard -> MAP REVIEW lands on /super-admin/map-review and renders moderation')
  check(await page.$eval('nav.sidebar-nav button[title="MAP REVIEW"]', (b) => /active|selected/.test(b.className) || b.getAttribute('aria-current') === 'page'), 'MAP REVIEW is highlighted as active')
  await page.click('nav.sidebar-nav button[title="MAP"]'); await page.waitForURL('**/super-admin/map'); await page.waitForSelector('.cm-map')
  check(true, 'MAP renders at /super-admin/map')
  await page.click('nav.sidebar-nav button[title="ML DATA"]'); await page.waitForURL('**/super-admin/ml'); await page.waitForSelector('text=Check estimate accuracy')
  const mlText = await page.innerText('main'); check(/check estimate accuracy/i.test(mlText) && /download trip dataset/i.test(mlText), 'ML DATA page offers the accuracy check and the CSV download')
  await page.click('nav.sidebar-nav button[title="USERS"]'); await page.waitForURL('**/super-admin/users')
  await page.click('nav.sidebar-nav button[title="OVERVIEW"]'); await page.waitForURL('**/dashboard')
  await page.waitForSelector('.super-admin-content:has-text("Platform control center")', { timeout: 5000 }).catch(() => {})
  check((await page.innerText('.super-admin-content')).includes('Platform control center'), 'OVERVIEW from a management page returns to the real overview (/dashboard)')
  await page.goto(BASE + '/super-admin/workspaces'); await page.waitForSelector('.super-admin-back-link')
  await page.click('.super-admin-back-link'); await page.waitForURL('**/dashboard')
  check(true, '"Platform overview" back link goes to /dashboard')
  await page.screenshot({ path: '/tmp/claude-0/e2e/platform.png' })
  await browser.close()

  const s = await open({ id: 's1', username: 'staffer', is_staff: true })
  await s.page.goto(BASE + '/super-admin/ml'); await s.page.waitForTimeout(1200)
  check(new URL(s.page.url()).pathname === '/dashboard', 'non-superuser is redirected away from /super-admin/ml')
  await s.page.goto(BASE + '/super-admin/map'); await s.page.waitForTimeout(1200)
  check(new URL(s.page.url()).pathname === '/dashboard', 'non-superuser is redirected away from /super-admin/map')
  await s.browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
