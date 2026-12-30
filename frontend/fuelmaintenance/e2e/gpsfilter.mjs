import assert from 'node:assert/strict'
import { createGpsNoiseFilter as mk, Verdict as V } from '../src/utils/gpsNoiseFilter.js'
const fx = (latitude, longitude, sec, accuracy = 8, speed = null) => ({ latitude, longitude, time: sec * 1000, accuracy, speed })
let f = mk()
assert.equal(f.add(fx(0.36, 32.59, 0, 30)), V.WARMING_UP)
assert.equal(f.add(fx(0.35, 32.58, 3, 8, 0)), V.WARMING_UP)
assert.equal(f.add(fx(0.35001, 32.58001, 6, 8, 0)), V.ACCEPT)
assert.equal(f.add(fx(0.35003, 32.58002, 9, 8, 0)), V.DRIFT)
f = mk(); assert.equal(f.add(fx(0.35, 32.58, 0, 300)), V.POOR_ACCURACY)
f = mk(); f.add(fx(0.35, 32.58, 0, 8, 10)); f.add(fx(0.35003, 32.58003, 3, 8, 10))
assert.equal(f.add(fx(0.3503, 32.5803, 6, 8, 10)), V.ACCEPT)
assert.equal(f.add(fx(0.37, 32.6, 9, 8, 10)), V.JUMP)
assert.equal(f.add(fx(0.3506, 32.5806, 12, 8, 10)), V.ACCEPT)
f = mk(); f.add(fx(0.35, 32.58, 0)); f.add(fx(0.35001, 32.58001, 3))
assert.equal(f.add(fx(0.37, 32.6, 6)), V.JUMP); assert.equal(f.add(fx(0.37001, 32.60001, 9)), V.JUMP)
assert.equal(f.add(fx(0.37002, 32.60002, 12)), V.ACCEPT)
f = mk(); let lat = 0.35; f.add(fx(lat, 32.58, 0, 8, 12)); let n = 0
for (let i = 1; i <= 10; i++) { lat += 0.00032; if (f.add(fx(lat, 32.58, i * 3, 8, 12)) === V.ACCEPT) n++ }
assert.equal(n, 10); console.log('ok')
