#!/usr/bin/env node
// visual-check.mjs: the "test suite" for visual work.
//
// Opens each route at fixed viewports, fails on console errors, page errors, failed or
// 4xx/5xx requests, saves small 1x screenshots for review, and prints a short digest.
// Use it as the gate of a hand-off:  /antigravity:handoff --tier pro --verify "<this command>"
//
//   node visual-check.mjs --url http://localhost:5173 [--serve "npm run dev"]
//        [--routes "/,/about,/?v=1"] [--viewports desktop,mobile] [--out shots]
//        [--wait 1500] [--full] [--headed] [--min-fps 50] [--timeout 60]
//
// Needs Playwright in the project (or installed globally):
//   npm i -D playwright && npx playwright install chromium
// FPS is informational unless --min-fps is set. Headless Chromium often renders WebGL on
// the CPU, so measure FPS with --headed on a machine with a GPU.
//
// Exit: 0 clean · 1 errors, or FPS below --min-fps · 2 setup problem

import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';

const VIEWPORTS = {
  desktop: { viewport: { width: 1440, height: 900 } },
  laptop: { viewport: { width: 1280, height: 800 } },
  tablet: { viewport: { width: 834, height: 1194 }, isMobile: true, hasTouch: true },
  mobile: { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true },
};

const opts = {
  url: 'http://localhost:5173', serve: '', routes: '/', viewports: 'desktop,mobile',
  out: 'shots', wait: 1500, full: false, headed: false, minFps: 0, timeout: 60,
};
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  const val = () => {
    if (i + 1 >= argv.length) fail(`${a} needs a value`);
    return argv[++i];
  };
  switch (a) {
    case '--url': opts.url = val(); break;
    case '--serve': opts.serve = val(); break;
    case '--routes': opts.routes = val(); break;
    case '--viewports': opts.viewports = val(); break;
    case '--out': opts.out = val(); break;
    case '--wait': opts.wait = Number(val()); break;
    case '--min-fps': opts.minFps = Number(val()); break;
    case '--timeout': opts.timeout = Number(val()); break;
    case '--full': opts.full = true; break;
    case '--headed': opts.headed = true; break;
    case '-h': case '--help':
      console.log('usage: node visual-check.mjs --url <url> [--serve "<cmd>"] [--routes "/,/x"] ' +
        '[--viewports desktop,laptop,tablet,mobile] [--out shots] [--wait ms] [--full] [--headed] ' +
        '[--min-fps n] [--timeout s]');
      process.exit(0);
    default: fail(`unknown option ${a}`);
  }
}

function fail(msg) { console.error(`visual-check: ${msg}`); process.exit(2); }

// Resolve Playwright from the project first (this file may live in ~/.claude/agy-kit),
// then from wherever this script is.
function loadPlaywright() {
  for (const base of [join(process.cwd(), 'package.json'), import.meta.url]) {
    try { return createRequire(base)('playwright'); } catch { /* try next */ }
  }
  fail('playwright not found. In the project: npm i -D playwright && npx playwright install chromium');
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function reachable(url) {
  try { await fetch(url, { signal: AbortSignal.timeout(2000) }); return true; } catch { return false; }
}

let server = null;
let serverLog = '';
function stopServer() {
  if (!server || server.exitCode !== null) return;
  try {
    if (process.platform === 'win32') spawn('taskkill', ['/pid', String(server.pid), '/T', '/F']);
    else process.kill(-server.pid, 'SIGTERM');
  } catch { /* already gone */ }
}
process.on('exit', stopServer);
process.on('SIGINT', () => process.exit(130));
process.on('SIGTERM', () => process.exit(143));

if (opts.serve) {
  server = spawn(opts.serve, {
    shell: true, stdio: ['ignore', 'pipe', 'pipe'], detached: process.platform !== 'win32',
  });
  const keep = (d) => { serverLog = (serverLog + d).slice(-2000); };
  server.stdout.on('data', keep);
  server.stderr.on('data', keep);
  const deadline = Date.now() + opts.timeout * 1000;
  while (!(await reachable(opts.url))) {
    if (server.exitCode !== null) fail(`--serve exited early (rc ${server.exitCode}):\n${serverLog.slice(-600)}`);
    if (Date.now() > deadline) fail(`${opts.url} not reachable after ${opts.timeout}s of --serve`);
    await sleep(500);
  }
} else if (!(await reachable(opts.url))) {
  fail(`${opts.url} is not reachable. Start the dev server or pass --serve "<cmd>"`);
}

const { chromium } = loadPlaywright();
const routes = opts.routes.split(',').map((r) => r.trim()).filter(Boolean);
const views = opts.viewports.split(',').map((v) => v.trim()).filter(Boolean);
for (const v of views) if (!VIEWPORTS[v]) fail(`unknown viewport ${v} (${Object.keys(VIEWPORTS).join(', ')})`);
mkdirSync(opts.out, { recursive: true });

const slug = (route) => (route.replace(/^\/+/, '').replace(/[^a-zA-Z0-9]+/g, '-').replace(/^-|-$/g, '') || 'home');
const origin = new URL(opts.url).origin;
const browser = await chromium.launch({ headless: !opts.headed });
const results = [];
let bad = 0;

for (const route of routes) {
  for (const v of views) {
    const ctx = await browser.newContext({ ...VIEWPORTS[v], deviceScaleFactor: 1 });
    const page = await ctx.newPage();
    const errors = [];
    page.on('console', (m) => { if (m.type() === 'error') errors.push(`console: ${m.text()}`); });
    page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
    page.on('requestfailed', (r) => {
      const why = r.failure()?.errorText || '';
      if (!why.includes('ERR_ABORTED')) errors.push(`requestfailed: ${r.url()} ${why}`);
    });
    page.on('response', (r) => {
      if (r.status() >= 400 && r.url().startsWith(origin)) errors.push(`http ${r.status()}: ${r.url()}`);
    });
    const url = new URL(route, opts.url).href;
    const shot = join(opts.out, `${slug(route)}-${v}.png`);
    let fps = null;
    let canvases = 0;
    try {
      await page.goto(url, { waitUntil: 'load', timeout: opts.timeout * 1000 });
      await page.waitForTimeout(opts.wait);
      [fps, canvases] = await page.evaluate(() => new Promise((res) => {
        let n = 0;
        const t0 = performance.now();
        const tick = () => {
          n += 1;
          const dt = performance.now() - t0;
          if (dt < 2000) requestAnimationFrame(tick);
          else res([Math.round((n * 1000) / dt), document.querySelectorAll('canvas').length]);
        };
        requestAnimationFrame(tick);
      }));
      await page.screenshot({ path: shot, fullPage: opts.full });
    } catch (e) {
      errors.push(`navigation: ${e.message.split('\n')[0]}`);
    }
    const uniq = [...new Set(errors)];
    const slow = opts.minFps > 0 && fps !== null && fps < opts.minFps;
    if (uniq.length || slow) bad += 1;
    results.push({ route, viewport: v, url, screenshot: relative(process.cwd(), shot), fps, canvases, slow, errors: uniq });
    await ctx.close();
  }
}
await browser.close();

writeFileSync(join(opts.out, 'report.json'), JSON.stringify({ url: opts.url, results }, null, 2) + '\n');
console.log(`visual-check: ${opts.url} · ${routes.length} route(s) × ${views.length} viewport(s)`);
for (const r of results) {
  const ok = !r.errors.length && !r.slow;
  const perf = r.fps === null ? '' : ` · ${r.fps} fps${r.slow ? ` (< ${opts.minFps})` : ''}`;
  const cv = r.canvases ? ` · ${r.canvases} canvas` : '';
  console.log(`  ${ok ? '✓' : '✗'} ${r.route} @ ${r.viewport}${perf}${cv} · ${r.screenshot}`);
  for (const e of r.errors.slice(0, 5)) console.log(`      ${e.slice(0, 200)}`);
  if (r.errors.length > 5) console.log(`      … ${r.errors.length - 5} more in report.json`);
}
console.log(bad ? `FAIL: ${bad} of ${results.length} checks have problems` : 'PASS');
process.exit(bad ? 1 : 0);
