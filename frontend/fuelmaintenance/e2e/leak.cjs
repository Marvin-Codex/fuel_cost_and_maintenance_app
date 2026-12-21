const { chromium } = require('playwright')
const URL = 'http://localhost:5199'

function snapshot({ staff, su, uid }) {
  return {
    active_workspace: 'ws1', is_superuser: su, is_staff: staff, user_id: uid,
    workspaces: [{ workspace: { id: 'ws1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner' },
      permissions: ['analytics.view', 'vehicles.view', 'fuel.view', 'trips.view', 'maintenance.view'], vehicle_scope: 'all', limits: {}, version: '1' }],
  }
}

async function run(name, { user, snap, seed = {} , expectMod, expectTab }) {
  const browser = await chromium.launch()
  const ctx = await browser.newContext()
  const page = await ctx.newPage()
  const calls = []
  await page.route('**/api/v1/**', (route) => {
    const u = route.request().url()
    calls.push(route.request().method() + ' ' + u.replace(URL, ''))
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: snap })
    if (u.includes('/place-categories/')) return route.fulfill({ json: [{ id: '1', slug: 'mechanic', name: 'Mechanic', icon: '', color: '#0C5B55', sort_order: 0 }] })
    if (u.includes('/places/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript(([user, seed]) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
    for (const [k, v] of Object.entries(seed)) localStorage.setItem(k, v)
  }, [user, seed])
  await page.goto(URL + '/dashboard')
  await page.waitForSelector('nav.sidebar-nav', { timeout: 15000 })
  await page.waitForTimeout(800)
  const labels = await page.$$eval('nav.sidebar-nav button', (b) => b.map((x) => x.textContent.trim()))
  const selected = await page.$eval('nav.sidebar-nav button.selected', (b) => b.textContent.trim()).catch(() => null)
  const html = await page.content()
  const hasMod = labels.some((l) => /MAP REVIEW/.test(l))
  const okMod = hasMod === expectMod
  const okTab = expectTab ? selected === expectTab : true
  const leakedText = /Places to review/.test(html) && !expectMod
  console.log(`${okMod && okTab && !leakedText ? 'PASS' : 'FAIL'}  ${name}\n      sidebar=${JSON.stringify(labels)} selected=${selected}`)
  await browser.close()
  return { page: null, calls, ok: okMod && okTab && !leakedText }
}

;(async () => {
  let all = true
  const r = []
  r.push(await run('regular user: MAP yes, MAP REVIEW no', { user: { id: 'u1', username: 'amina' }, snap: snapshot({ staff: false, su: false, uid: 'u1' }), expectMod: false }))
  r.push(await run('staff user: sees MAP REVIEW', { user: { id: 's1', username: 'staff' }, snap: snapshot({ staff: true, su: false, uid: 's1' }), expectMod: true }))
  r.push(await run('superuser: sees MAP REVIEW', { user: { id: 'x1', username: 'root' }, snap: snapshot({ staff: false, su: true, uid: 'x1' }), expectMod: true }))
  // Previous staff session left tab + cached snapshot behind; a regular user signs in.
  r.push(await run('regular user after staff on same browser: stale cache + stale tab ignored', {
    user: { id: 'u1', username: 'amina' },
    snap: snapshot({ staff: false, su: false, uid: 'u1' }),
    seed: { 'fuelmaintenance.activeTab': 'map-moderation',
      'fuelmaintenance.accessSnapshot': JSON.stringify({ ...snapshot({ staff: true, su: true, uid: 's1' }), user_id: 's1', fetched_at: 'x' }) },
    expectMod: false, expectTab: 'OVERVIEW',
  }))
  // Server slow/unreachable -> only the stale cache exists: must not be trusted for another user.
  all = r.every((x) => x.ok)
  console.log(all ? '\nALL PASS' : '\nSOME FAILED')
  process.exit(all ? 0 : 1)
})()
