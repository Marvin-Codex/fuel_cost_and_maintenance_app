const { chromium } = require('playwright')
const URL = 'http://localhost:5199'
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }
const empty = { count: 0, next: null, previous: null, results: [] }
async function open(user, snap) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 900 } })).newPage()
  const calls = []
  await page.route('**/api/v1/**', async (route) => {
    const u = route.request().url(); calls.push(u)
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: { active_workspace: null, user_id: user.id, ...snap, workspaces: [] } })
    if (u.includes('superadmin')) return route.fulfill({ json: { metrics: {}, workspaces: [], plans: [] } })
    if (u.includes('/place-categories/') || u.includes('/place-specializations/')) return route.fulfill({ json: [] })
    if (u.includes('/places/') || u.includes('/road-reports/') || u.includes('/community-') || u.includes('/place-edits/')) return route.fulfill({ json: empty })
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript((user) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
  }, user)
  await page.goto(URL + '/dashboard'); await page.waitForTimeout(1500)
  return { browser, page, calls }
}
;(async () => {
  // 1. superuser console
  let s = await open({ id: 'a1', username: 'root', is_superuser: true }, { is_superuser: true, is_staff: true })
  let nav = await s.page.innerText('nav.sidebar-nav')
  check(nav.includes('MAP') && nav.includes('MAP REVIEW'), 'superadmin console lists MAP and MAP REVIEW')
  await s.page.click('nav.sidebar-nav button:has-text("MAP REVIEW")'); await s.page.waitForSelector('[role=tablist]')
  check((await s.page.innerText('.super-admin-content')).includes('Places to review'), 'superadmin MAP REVIEW renders the moderation page')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/sa.png' })
  await s.page.click('nav.sidebar-nav button:has-text("MAP"):not(:has-text("REVIEW"))'); await s.page.waitForSelector('.cm-view .cm-map')
  check(true, 'superadmin MAP renders the map')
  await s.page.click('nav.sidebar-nav button:has-text("OVERVIEW")'); await s.page.waitForURL("**/dashboard"); await s.page.waitForTimeout(400)
  check((await s.page.innerText('.super-admin-content')).includes('Platform control center'), 'superadmin overview still works')
  await s.browser.close()

  // 2. staff without any workspace rights
  s = await open({ id: 's1', username: 'staffer' }, { is_superuser: false, is_staff: true })
  nav = await s.page.innerText('nav.sidebar-nav')
  check(nav.includes('MAP') && nav.includes('MAP REVIEW') && !nav.includes('FUEL') && !nav.includes('TELEMETRY') && !nav.includes('OVERVIEW'), 'staff without workspace sees only MAP + MAP REVIEW')
  await s.page.click('nav.sidebar-nav button:has-text("MAP REVIEW")'); await s.page.waitForSelector('[role=tablist]')
  check(true, 'staff can open moderation')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/staff.png' })
  await s.browser.close()

  // 3. regular user without workspace rights
  s = await open({ id: 'u1', username: 'regular' }, { is_superuser: false, is_staff: false })
  const body = await s.page.innerText('body')
  check(body.includes('Dashboard access is unavailable') && !body.includes('MAP REVIEW'), 'regular user without access: denied page, no moderation link')
  check(!s.calls.some((c) => c.includes('community-') || c.includes('place-edits')), 'regular user never calls moderation endpoints')
  await s.browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
