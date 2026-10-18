// Summarize a benchmark run directory into a markdown table plus deltas vs baseline.
// Usage: node tools/summarize-results.mjs [run_dir]
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
let runDir = process.argv[2];
if (runDir && !path.isAbsolute(runDir)) {
  const asCwd = path.resolve(runDir);
  const asResults = path.join(root, "bench", "results", runDir);
  runDir = fs.existsSync(path.join(asCwd, "results.json")) ? asCwd : asResults;
}
if (!runDir) {
  const resultsDir = path.join(root, "bench", "results");
  const runs = fs.readdirSync(resultsDir).filter((d) => d.startsWith("run_")).sort();
  if (!runs.length) { console.error("no run_* directories"); process.exit(1); }
  runDir = path.join(resultsDir, runs[runs.length - 1]);
}
const file = path.join(runDir, "results.json");
if (!fs.existsSync(file)) { console.error("missing " + file); process.exit(1); }
const data = JSON.parse(fs.readFileSync(file, "utf8"));
const cases = data.cases || [];
const byId = Object.fromEntries(cases.map((c) => [c.id, c]));
const base = byId.baseline_start?.dtSys?.mean ?? byId.baseline_end?.dtSys?.mean;
const fmt = (v, d = 3) => (v == null ? "-" : Number(v).toFixed(d));

const lines = [];
lines.push("run: " + path.basename(runDir));
if (data.env) lines.push("env: map=" + data.env.map + " " + data.env.scrw + "x" + data.env.scrh + " fps_max=" + data.env.fps_max);
lines.push("");
lines.push("| case | ok | frames | mean ms | p50 | p95 | p99 | max | fps | vs baseline ms |");
lines.push("|---|---|---|---:|---:|---:|---:|---:|---:|---:|");
for (const c of cases) {
  const d = c.dtSys || {};
  const delta = base != null && d.mean != null ? (d.mean - base) * 1000 : null;
  lines.push("| " + [c.id, c.ok ? "yes" : "no:" + (c.reason || "?"), c.frames, fmt(d.mean && d.mean * 1000), fmt(d.p50 && d.p50 * 1000), fmt(d.p95 && d.p95 * 1000), fmt(d.p99 && d.p99 * 1000), fmt(d.max && d.max * 1000), fmt(d.fps, 1), fmt(delta)].join(" | ") + " |");
}
lines.push("");
if (base != null) lines.push("baseline mean: " + fmt(base * 1000) + " ms (" + fmt(1 / base, 1) + " fps)");
const jsErrors = (data.js_console || []).filter((m) => /error/i.test(m));
if (jsErrors.length) {
  lines.push("");
  lines.push("JS console findings:");
  for (const e of jsErrors.slice(0, 20)) lines.push("- " + e);
}
console.log(lines.join("\n"));