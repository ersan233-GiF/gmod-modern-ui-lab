// Browser screenshots, geometry checks and metrics for the 960x540 DHTML demo.
//
// shot-hygiene-allow: 960x540 is the GMod DHTML panel design size; this demo is a fixed-size
// panel, so the viewport is intentionally the design size instead of the host screen. Screenshots
// use fullPage: true and must be exactly 960x540.
//
// Usage: node demo/shot.mjs
// Output: demo/shots/shell-dark.png, shell-light.png, debug.png, plus a JSON metrics report on stdout.
// Exit code 0 = every check passed, 1 = a check failed.

import { chromium } from 'playwright-core'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const PAGE_URL = pathToFileURL(join(HERE, 'ui', 'index.html')).href
const SHOT_DIR = join(HERE, 'shots')
const VIEW = { width: 960, height: 540 } // GMod panel design size, see allow comment above

// Exact region geometry from ultra-ulx-4x AGENTS.md (left, top, width, height).
const REGIONS = {
  topbar: [5, 5, 950, 30],
  sidebar: [5, 40, 165, 405],
  infobar: [175, 40, 780, 30],
  main: [175, 75, 780, 425],
  usercard: [5, 450, 165, 50],
  statusbar: [5, 505, 950, 30]
}

const problems = []
const consoleErrors = []
const requests = []
const pages = []

function check(ok, message) {
  if (!ok) { problems.push(message) }
}
function near(a, b) { return Math.abs(a - b) <= 0.5 }
function sameBox(actual, expected) {
  return Array.isArray(actual) && actual.length === 4 && expected.every((v, i) => near(actual[i], v))
}
function pngSize(file) {
  const buf = readFileSync(file)
  if (buf.toString('ascii', 1, 4) !== 'PNG') { throw new Error('not a PNG: ' + file) }
  return { width: buf.readUInt32BE(16), height: buf.readUInt32BE(20) }
}

async function openPage(browser, query, label, extra) {
  const options = { viewport: { width: VIEW.width, height: VIEW.height }, deviceScaleFactor: 1 }
  Object.assign(options, extra || {})
  const page = await browser.newPage(options)
  pages.push(page)
  page.on('console', (msg) => {
    if (msg.type() === 'error') { consoleErrors.push(label + ': console error: ' + msg.text()) }
  })
  page.on('pageerror', (err) => { consoleErrors.push(label + ': pageerror: ' + err.message) })
  page.on('request', (req) => { requests.push(req.url()) })
  await page.goto(PAGE_URL + (query || ''))
  await page.waitForFunction(() => window.__uiReady === true)
  await page.waitForTimeout(450)
  return page
}

const result = { viewport: VIEW, screenshots: {}, geometry: {}, metrics: {}, checks: {} }
const browser = await chromium.launch({ channel: 'msedge', headless: true })
mkdirSync(SHOT_DIR, { recursive: true })

try {
  // ---------------------------------------------------------------
  // Dark: toast + tooltip visible in the shot
  // ---------------------------------------------------------------
  const dark = await openPage(browser, '', 'dark')
  await dark.click('#btn-primary')
  await dark.hover('#btn-columns')
  await dark.waitForTimeout(320)
  const toastOpacity = await dark.locator('.toast').first().evaluate((el) => getComputedStyle(el).opacity)
  check(toastOpacity === '1', 'toast did not finish its slide-in, opacity=' + toastOpacity)
  await dark.screenshot({ path: join(SHOT_DIR, 'shell-dark.png'), fullPage: true })

  // Region geometry
  result.geometry = await dark.evaluate((ids) => {
    const out = {}
    for (const id of ids) {
      const r = document.getElementById(id).getBoundingClientRect()
      out[id] = [r.left, r.top, r.width, r.height]
    }
    return out
  }, Object.keys(REGIONS))
  for (const id of Object.keys(REGIONS)) {
    check(sameBox(result.geometry[id], REGIONS[id]),
      'region ' + id + ' is ' + JSON.stringify(result.geometry[id]) + ', expected ' + JSON.stringify(REGIONS[id]))
  }
  result.checks.documentOverflow = await dark.evaluate(() => ({
    scrollWidth: document.documentElement.scrollWidth,
    scrollHeight: document.documentElement.scrollHeight,
    innerWidth: window.innerWidth,
    innerHeight: window.innerHeight
  }))
  check(result.checks.documentOverflow.scrollWidth === VIEW.width && result.checks.documentOverflow.scrollHeight === VIEW.height,
    'document overflows the 960x540 design size: ' + JSON.stringify(result.checks.documentOverflow))

  result.metrics.dark = await dark.evaluate(() => ({ perf: window.__perf, ui: window.__ui.metrics() }))

  // Empty state
  await dark.fill('#table-search', 'zzz-no-match')
  await dark.waitForTimeout(160)
  const emptyVisible = await dark.locator('#empty').isVisible()
  const emptyRendered = await dark.locator('.vrow').count()
  check(emptyVisible, 'empty state did not appear for a zero-result filter')
  check(emptyRendered === 0, 'virtual table rendered rows while the empty state was visible')
  result.checks.emptyState = { visible: emptyVisible, renderedRows: emptyRendered }
  await dark.fill('#table-search', '')
  await dark.waitForTimeout(140)

  // Pagination + virtualization
  const before = await dark.evaluate(() => Math.round(window.__ui.state.page))
  await dark.click('#next-page')
  await dark.waitForTimeout(160)
  const afterPage = await dark.evaluate(() => ({
    page: Math.round(window.__ui.state.page),
    pageRows: window.__ui.metrics().pageRows,
    rendered: document.querySelectorAll('.vrow').length
  }))
  check(afterPage.page === 2, 'next-page did not advance to page 2, state=' + afterPage.page)
  check(afterPage.rendered > 0 && afterPage.rendered < afterPage.pageRows,
    'virtualization did not reduce rendered rows: ' + afterPage.rendered + ' of ' + afterPage.pageRows)
  result.checks.pagination = { pageBefore: before, after: afterPage }

  // Sidebar module switch
  await dark.click('.nav-item[data-module="weapons"]')
  await dark.waitForTimeout(150)
  result.checks.nav = await dark.evaluate(() => ({
    active: document.querySelector('.nav-item.active').getAttribute('data-module'),
    title: document.getElementById('page-title').textContent,
    module: window.__ui.state.module
  }))
  check(result.checks.nav.active === 'weapons' && result.checks.nav.title === '武器管理',
    'sidebar navigation did not switch module: ' + JSON.stringify(result.checks.nav))
  await dark.click('.nav-item[data-module="items"]')
  await dark.waitForTimeout(150)

  // Switch control
  await dark.click('.toolbar .switch-row')
  await dark.waitForTimeout(140)
  const switchOn = await dark.evaluate(() => window.__ui.state.onlyDisabled)
  await dark.click('.toolbar .switch-row')
  await dark.waitForTimeout(120)
  check(switchOn === true, 'only-disabled switch did not update state')
  result.checks.switch = { onlyDisabled: switchOn }

  // ---------------------------------------------------------------
  // Light theme + tooltip
  // ---------------------------------------------------------------
  const light = await openPage(browser, '', 'light')
  await light.click('#theme-toggle')
  await light.waitForTimeout(220)
  result.checks.theme = await light.evaluate(() => ({
    theme: document.documentElement.getAttribute('data-theme'),
    bodyBg: getComputedStyle(document.body).backgroundColor,
    panelBg: getComputedStyle(document.getElementById('main')).backgroundColor
  }))
  check(result.checks.theme.theme === 'light', 'theme toggle did not switch to light')
  await light.hover('#btn-danger')
  await light.waitForTimeout(240)
  await light.screenshot({ path: join(SHOT_DIR, 'shell-light.png'), fullPage: true })
  result.metrics.light = await light.evaluate(() => ({ perf: window.__perf, ui: window.__ui.metrics() }))

  // ---------------------------------------------------------------
  // Debug: ?debug=1, animated background on, frosted card open
  // ---------------------------------------------------------------
  const debug = await openPage(browser, '?debug=1', 'debug')
  const hudVisible = await debug.evaluate(() => !document.getElementById('debug-hud').hidden)
  check(hudVisible, 'debug HUD did not appear with ?debug=1')
  await debug.click('#settings-btn')
  await debug.waitForTimeout(160)
  await debug.click('#settings-popover .switch-row')
  await debug.waitForTimeout(160)
  const dynBg = await debug.evaluate(() => ({
    bodyClass: document.body.classList.contains('dyn-bg'),
    checked: document.getElementById('dyn-bg-toggle').checked
  }))
  check(dynBg.bodyClass === true && dynBg.checked === true, 'animated background switch did not enable body.dyn-bg')
  await debug.evaluate(() => window.__ui.closePops())
  await debug.click('#server-btn')
  await debug.waitForTimeout(280)
  const glassBox = await debug.locator('#server-popover').boundingBox()
  check(!!glassBox && Math.round(glassBox.width) === 236 && Math.round(glassBox.height) === 150,
    'frosted card is not 236x150: ' + JSON.stringify(glassBox))
  const glassFilter = await debug.locator('#server-popover').evaluate((el) => getComputedStyle(el).backdropFilter)
  check(/blur\(14px\)/.test(glassFilter), 'frosted card backdrop-filter missing: ' + glassFilter)
  await debug.mouse.move(480, 300)
  await debug.waitForTimeout(1300)
  await debug.screenshot({ path: join(SHOT_DIR, 'debug.png'), fullPage: true })
  result.metrics.debug = await debug.evaluate(() => ({
    perf: window.__perf,
    ui: window.__ui.metrics(),
    hud: {
      fps: document.getElementById('dh-fps').textContent,
      nodes: document.getElementById('dh-nodes').textContent,
      animations: document.getElementById('dh-anim').textContent
    }
  }))
  result.checks.debug = { hudVisible, dynBg, glassBox, glassFilter }

  // ---------------------------------------------------------------
  // prefers-reduced-motion collapses animation duration
  // ---------------------------------------------------------------
  const reduced = await openPage(browser, '', 'reduced', { reducedMotion: 'reduce' })
  result.checks.reducedMotion = await reduced.evaluate(() => {
    const cs = getComputedStyle(document.getElementById('topbar'))
    return { animationName: cs.animationName, animationDuration: cs.animationDuration, transitionDuration: cs.transitionDuration }
  })
  check(parseFloat(result.checks.reducedMotion.animationDuration) < 0.05,
    'prefers-reduced-motion did not collapse animation duration: ' + JSON.stringify(result.checks.reducedMotion))

  // ---------------------------------------------------------------
  // Screenshot files must be exactly 960x540
  // ---------------------------------------------------------------
  for (const name of ['shell-dark', 'shell-light', 'debug']) {
    const file = join(SHOT_DIR, name + '.png')
    const size = pngSize(file)
    check(size.width === VIEW.width && size.height === VIEW.height,
      name + '.png is ' + size.width + 'x' + size.height + ', expected 960x540')
    result.screenshots[name] = { file, width: size.width, height: size.height }
  }

  // ---------------------------------------------------------------
  // Zero console errors and zero external requests
  // ---------------------------------------------------------------
  check(consoleErrors.length === 0, 'console errors: ' + consoleErrors.join(' | '))
  result.consoleErrors = consoleErrors.slice()
  const external = requests.filter((u) => !u.startsWith('file://'))
  check(external.length === 0, 'external requests found: ' + external.join(', '))
  result.requests = { total: requests.length, external }
} finally {
  for (const page of pages) {
    try { await page.close() } catch (err) { /* page already closed */ }
  }
  await browser.close()
}

writeFileSync(join(SHOT_DIR, 'metrics.json'), JSON.stringify(result, null, 2))
console.log(JSON.stringify(result, null, 2))
if (problems.length) {
  console.error('PROBLEMS (' + problems.length + '):')
  for (const p of problems) { console.error(' - ' + p) }
  process.exitCode = 1
} else {
  console.log('OK: screenshots, geometry, interactions and console checks passed')
}
