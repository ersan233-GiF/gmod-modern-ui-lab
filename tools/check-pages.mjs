// shot-hygiene-allow: 960x540 is the fixed GMod DHTML panel design size, not a screen viewport
import { chromium } from "playwright-core";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const shotDir = path.join(root, "bench", "results", "browser");
fs.mkdirSync(shotDir, { recursive: true });

const cases = [
  "blank", "static_small", "static_2000", "static_5000", "static_10000",
  "anim_transform", "anim_opacity", "backdrop_small", "backdrop_static", "backdrop_full",
  "backdrop_anim_noglass", "backdrop_static_noglass", "backdrop_full_noglass", "backdrop_full_static_glass",
  "bg_conic_transform", "bg_conic_paint", "filter_blur_anim",
  "list_full_2000", "list_virtual_2000",
];
const shotCases = new Set(["static_2000", "anim_transform", "backdrop_small", "bg_conic_paint", "list_virtual_2000"]);

const benchUrl = pathToFileURL(path.join(root, "bench", "pages", "index.html")).href;
const browser = await chromium.launch({ channel: "msedge", headless: true });
const context = await browser.newContext({ viewport: { width: 960, height: 540 }, deviceScaleFactor: 1 });
const out = { benchUrl, cases: [], demo: null, consoleErrors: [] };

for (const name of cases) {
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push("pageerror: " + e.message));
  page.on("console", (m) => { if (m.type() === "error") errors.push("console: " + m.text()); });
  await page.goto(benchUrl + "#" + name, { waitUntil: "domcontentloaded" });
  await page.waitForTimeout(name === "static_10000" ? 1600 : 900);
  const info = await page.evaluate(() => {
    const b = window.__bench;
    return {
      nodes: b ? b.nodes() : -1,
      stats: b ? b.stats() : null,
      errors: b ? b.errors.slice(0, 5) : [],
      dpr: window.devicePixelRatio,
      size: [window.innerWidth, window.innerHeight],
    };
  });
  if (shotCases.has(name)) {
    await page.screenshot({ path: path.join(shotDir, "bench-" + name + ".png"), fullPage: true });
  }
  out.cases.push({ name, ...info, pageErrors: errors });
  await page.close();
}

const demoPath = path.join(root, "demo", "ui", "index.html");
if (fs.existsSync(demoPath)) {
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push("pageerror: " + e.message));
  page.on("console", (m) => { if (m.type() === "error") errors.push("console: " + m.text()); });
  await page.goto(pathToFileURL(demoPath).href, { waitUntil: "domcontentloaded" });
  await page.waitForTimeout(1200);
  const info = await page.evaluate(() => {
    const p = window.__perf;
    return {
      nodes: document.getElementsByTagName("*").length,
      perf: p && typeof p === "object" ? { fps: p.fps, nodes: p.nodes, longFrames: p.longFrames } : null,
      title: document.title,
    };
  });
  fs.mkdirSync(path.join(root, "demo", "shots"), { recursive: true });
  await page.screenshot({ path: path.join(root, "demo", "shots", "browser-960x540.png"), fullPage: true });
  out.demo = { ...info, pageErrors: errors, screenshot: "demo/shots/browser-960x540.png" };
  await page.close();
}

await browser.close();
console.log(JSON.stringify(out, null, 1));