// Analyze bench results against a time-interpolated baseline.
// Usage: node tools/analyze-bench.mjs [run_dir]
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
  runDir = path.join(resultsDir, runs[runs.length - 1]);
}
const data = JSON.parse(fs.readFileSync(path.join(runDir, "results.json"), "utf8"));
const cases = data.cases || [];
const idx = Object.fromEntries(cases.map((c, i) => [c.id, i]));
const b0 = cases.find((c) => c.id === "baseline_start");
const b1 = cases.find((c) => c.id === "baseline_end");
const nCases = cases.length - 1;
function baselineAt(i) {
  const t = i / Math.max(1, nCases);
  return {
    mean: b0.dtSys.mean + (b1.dtSys.mean - b0.dtSys.mean) * t,
    p50: b0.dtSys.p50 + (b1.dtSys.p50 - b0.dtSys.p50) * t,
    p95: b0.dtSys.p95 + (b1.dtSys.p95 - b0.dtSys.p95) * t,
  };
}
const rows = cases.map((c, i) => {
  const base = baselineAt(i);
  const d = c.dtSys || {};
  const js = (c.js && c.js.ready) || {};
  return {
    id: c.id,
    i,
    ok: c.ok,
    frames: c.frames,
    nodes: js.nodes ?? null,
    dpr: js.dpr ?? null,
    animations: js.animations ?? null,
    mean: d.mean * 1000,
    p50: d.p50 * 1000,
    p95: d.p95 * 1000,
    dMean: d.mean * 1000 - base.mean * 1000,
    dP50: d.p50 * 1000 - base.p50 * 1000,
    dP95: d.p95 * 1000 - base.p95 * 1000,
  };
});
const fmt = (v, n = 2) => (v == null ? "-" : Number(v).toFixed(n));
console.log("# bench analysis: " + path.basename(runDir));
console.log("");
if (data.env) console.log("env: map=" + data.env.map + " " + data.env.scrw + "x" + data.env.scrh + " fps_max=" + data.env.fps_max);
console.log("");
console.log("| case | nodes | anims | mean ms | p50 | p95 | dMean vs baseline | dP50 | dP95 |");
console.log("|---|---:|---:|---:|---:|---:|---:|---:|---:|");
for (const r of rows) {
  console.log("| " + [r.id, r.nodes ?? "-", r.animations ?? "-", fmt(r.mean), fmt(r.p50), fmt(r.p95), fmt(r.dMean), fmt(r.dP50), fmt(r.dP95)].join(" | ") + " |");
}
console.log("");
const baseMean = ((b0.dtSys.mean + b1.dtSys.mean) / 2) * 1000;
console.log("baseline_start mean=" + fmt(b0.dtSys.mean * 1000) + " baseline_end mean=" + fmt(b1.dtSys.mean * 1000) + " avg=" + fmt(baseMean) + " ms");
console.log("");
const groups = {
  "static_dom": ["blank", "static_small", "static_2000", "static_5000", "static_10000", "list_full_2000", "list_virtual_2000"],
  "animated": ["anim_transform", "anim_opacity", "bg_conic_transform", "bg_conic_paint"],
  "blur": ["backdrop_static", "backdrop_small", "backdrop_full", "filter_blur_anim"],
  "lifecycle": ["hidden_anim"],
};
for (const [name, ids] of Object.entries(groups)) {
  const rs = rows.filter((r) => ids.includes(r.id));
  if (!rs.length) continue;
  const avg = rs.reduce((s, r) => s + r.dMean, 0) / rs.length;
  console.log("- " + name + ": avg dMean=" + fmt(avg) + " ms; max=" + fmt(Math.max(...rs.map((r) => r.dMean))) + " ms (" + rs.reduce((a, r) => (r.dMean > a.dMean ? r : a)).id + ")");
}