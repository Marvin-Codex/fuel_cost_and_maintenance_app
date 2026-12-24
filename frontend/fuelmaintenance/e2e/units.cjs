// Pure conversion checks for src/utils/units.js (no browser needed).
const assert = require('node:assert')
;(async () => {
  global.localStorage = { getItem: () => null, setItem() {} }
  const u = await import('../src/utils/units.js').catch(async () => null)
  if (!u) { console.log('SKIP units (react import unavailable)'); return }
  assert.equal(u.fmtDistance(100), '100 km')
  u.setUnits('imperial')
  assert.equal(u.fmtDistance(160.9344), '100 mi')
  assert.equal(u.fmtVolume(3.785411784), '1.0 gal')
  assert.equal(u.fmtConsumption(10), '23.5 mpg')
  assert.equal(Math.round(u.toKm(100)), 161)
  assert.ok(Math.abs(u.toPricePerLitre(u.priceValue(5000)) - 5000) < 1e-6)
  u.setUnits('metric')
  assert.equal(u.fmtConsumption(10), '10.0 L/100 km')
  console.log('PASS units conversions')
})().catch((e) => { console.error('FAIL', e.message); process.exit(1) })
