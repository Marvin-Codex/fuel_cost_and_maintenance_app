const { chromium } = require('playwright')
const URL = 'http://localhost:5199'
const snap = (staff, uid) => ({ active_workspace: 'ws1', is_superuser: false, is_staff: staff, user_id: uid,
  workspaces: [{ workspace: { id: 'ws1', name: 'Mine', kind: 'personal' }, plan: { name: 'Free' }, role: { key: 'owner' }, permissions: ['analytics.view'], vehicle_scope: 'all', limits: {}, version: '1' }] })
const PLACE = { id: 'p1', category: 'mechanic', category_name: 'Mechanic', category_icon: '', category_color: '#0C5B55', name: 'Kato Motors', description: '', latitude: 0.3476, longitude: 32.5825,
  address_text: '', phone: '', whatsapp: '', email: '', hours: {}, status: 'approved', verified: false, rating_avg: 4, rating_count: 1, distance_m: 100, my_review: null, submitted_by: null, created_at: '2026-12-19T10:00:00Z', updated_at: '2026-12-19T10:00:00Z' }
const REVIEW = { id: 'rv1', rating: 1, text: 'Awful words here', author: 'Bob', is_mine: false, created_at: '2026-12-19T10:00:00Z', updated_at: '2026-12-19T10:00:00Z' }
const FLAG = { id: 'f1', target_type: 'review', target_id: 'rv1', reason: 'offensive', reason_label: 'Offensive', note: 'abusive', status: 'open', reported_by: 'amina', flag_count: 2,
  target: { exists: true, label: '1★ review of Kato Motors', text: 'Awful words here', status: 'published' }, created_at: '2026-12-20T10:00:00Z', resolved_at: null }
let fails = 0
const check = (ok, msg) => { console.log((ok ? 'PASS ' : 'FAIL ') + msg); if (!ok) fails++ }

async function open(user, staff, tabLabel) {
  const browser = await chromium.launch(); const page = await (await browser.newContext({ viewport: { width: 1300, height: 900 } })).newPage()
  const posts = []; const calls = []
  await page.route('**/api/v1/**', async (route) => {
    const req = route.request(); const u = req.url(); const m = req.method(); calls.push(m + ' ' + u)
    if (u.includes('/auth/me/access/')) return route.fulfill({ json: snap(staff, user.id) })
    if (u.includes('/place-categories/')) return route.fulfill({ json: [] })
    if (u.includes('/community-flags/f1/resolve/')) { posts.push(['resolve', req.postDataJSON()]); return route.fulfill({ json: { resolved: 2, action: 'hide' } }) }
    if (u.includes('/community-flags/') && m === 'POST') { posts.push(['flag', req.postDataJSON()]); return route.fulfill({ status: 201, json: { id: 'x', status: 'received' } }) }
    if (u.includes('/community-flags/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [FLAG] } })
    if (u.includes('/community-audit/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [{ id: 'a1', actor_name: 'staff', action: 'place.hide', target_type: 'place', target_id: 'p1', target_label: 'Dodgy Garage', detail: {}, created_at: '2026-12-20T10:00:00Z' }] } })
    if (u.includes('/places/p1/reviews/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: [REVIEW] } })
    if (u.includes('/road-reports/')) return route.fulfill({ json: { count: 0, next: null, previous: null, results: [] } })
    if (u.includes('/places/')) return route.fulfill({ json: { count: 1, next: null, previous: null, results: u.includes('status=pending') ? [] : [PLACE] } })
    return route.fulfill({ json: [] })
  })
  await page.route('**/osm-tiles/**', (r) => r.fulfill({ status: 204 }))
  await page.addInitScript((user) => {
    localStorage.setItem('fuelmaintenance.accessToken', 'a'); localStorage.setItem('fuelmaintenance.refreshToken', 'r')
    localStorage.setItem('fuelmaintenance.user', JSON.stringify(user))
  }, user)
  await page.goto(URL + '/dashboard'); await page.waitForSelector('nav.sidebar-nav')
  await page.click(`nav.sidebar-nav button:has-text("${tabLabel}")`)
  return { browser, page, posts, calls }
}

;(async () => {
  let s = await open({ id: 'u1', username: 'amina' }, false, 'MAP')
  await s.page.waitForSelector('.cm-list li button'); await s.page.click('.cm-list li button'); await s.page.waitForSelector('.cm-details')
  await s.page.waitForSelector('.cm-reviews li')
  check((await s.page.locator('.cm-details button:has-text("Report a problem")').count()) === 1, 'place has "Report a problem"')
  check((await s.page.locator('.cm-details button:has-text("Report review")').count()) === 1, 'other people\'s review has "Report review"')
  await s.page.click('.cm-details button:has-text("Report review")')
  await s.page.selectOption('.cm-reviews select', 'offensive')
  await s.page.click('.cm-reviews button:has-text("Send")'); await s.page.waitForTimeout(500)
  const f = s.posts.find((p) => p[0] === 'flag')
  check(f && f[1].target_type === 'review' && f[1].target_id === 'rv1' && f[1].reason === 'offensive', 'flag POST has target_type/target_id/reason')
  check((await s.page.innerText('.cm-details')).includes('a moderator will take a look'), 'confirmation shown')
  check(!s.calls.some((c) => c.includes('community-flags/?') || c.includes('community-audit')), 'regular user never reads the flag queue or audit log')
  await s.browser.close()

  s = await open({ id: 's1', username: 'staff' }, true, 'MAP REVIEW')
  await s.page.waitForSelector('[role=tablist]')
  await s.page.click('[role=tab]:has-text("Flags")')
  await s.page.waitForSelector('.cm-queue li')
  let t = await s.page.innerText('.cm-view')
  check(t.includes('1★ review of Kato Motors') && t.includes('Offensive') && t.includes('2 flags') && t.includes('Awful words here'), 'staff flag queue shows target, reason, count, text')
  await s.page.screenshot({ path: '/tmp/claude-0/e2e/flags.png' })
  await s.page.click('button:has-text("Hide content")'); await s.page.waitForTimeout(500)
  check(s.posts.some((p) => p[0] === 'resolve' && p[1].action === 'hide'), 'resolve POST sent with action=hide')
  check((await s.page.innerText('.cm-view')).includes('No open flags'), 'queue clears after decision')
  await s.page.click('[role=tab]:has-text("Activity")'); await s.page.waitForSelector('.cm-queue li')
  check((await s.page.innerText('.cm-view')).includes('Hid place'), 'activity log lists moderator actions')
  await s.browser.close()
  console.log(fails ? `${fails} FAILED` : 'ALL PASSED'); process.exit(fails ? 1 : 0)
})()
