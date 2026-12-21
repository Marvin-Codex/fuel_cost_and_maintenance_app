// Starts Vite on :5199, runs every e2e/*.cjs suite, stops Vite. Needs `npm i -D playwright`
// and `npx playwright install chromium` once. Usage: npm run e2e
const { spawn, spawnSync } = require('child_process')
const fs = require('fs'); const path = require('path')
const vite = spawn('npx', ['vite', '--port', '5199', '--strictPort'], { stdio: 'ignore', shell: true })
const wait = async () => { for (let i = 0; i < 60; i++) { try { await fetch('http://localhost:5199'); return } catch { await new Promise((r) => setTimeout(r, 500)) } } throw new Error('vite did not start') }
;(async () => {
  let failed = []
  try {
    await wait()
    for (const f of fs.readdirSync(__dirname).filter((n) => n.endsWith('.cjs') && n !== 'run.cjs')) {
      const r = spawnSync('node', [path.join(__dirname, f)], { stdio: 'inherit' })
      if (r.status !== 0) failed.push(f)
    }
  } finally { vite.kill(); spawnSync('pkill', ['-f', 'vite --port 5199']) }
  console.log(failed.length ? 'FAILED: ' + failed.join(', ') : 'ALL SUITES PASSED'); process.exit(failed.length ? 1 : 0)
})()
