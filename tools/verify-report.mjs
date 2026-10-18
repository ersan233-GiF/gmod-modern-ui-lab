// Cross-check the report's main performance table against the raw results.
import fs from "node:fs";
import path from "node:path";

const root = process.cwd();
const reportPath = path.join(root, "gmod-modern-ui-lab", "report", "GMod现代前端研究报告.md");
const runDir = path.join(root, "gmod-modern-ui-lab", "bench", "results", "run_20261018_011527");
const report = fs.readFileSync(reportPath, "utf8");
const data = JSON.parse(fs.readFileSync(path.join(runDir, "results.json"), "utf8"));

const rows = [...report.matchAll(/^\| ([a-z_0-9]+) \| ([0-9-]+) \| ([0-9-]+) \| ([0-9.]+) \| ([0-9.]+) \| ([0-9.]+) \| ([+-]?[0-9.]+) \| ([+-]?[0-9.]+) \| ([+-]?[0-9.]+) \|$/gm)]
  .map((m) => ({ id: m[1], mean: +m[4], p50: +m[5], p95: +m[6], dMean: +m[7], dP50: +m[8], dP95: +m[9] }));
const cases = data.cases;
const b0 = cases.find((c) => c.id === "baseline_start");
const b1 = cases.find((c) => c.id === "baseline_end");
const n = cases.length - 1;
const baseAt = (i) => {
  const t = i / n;
  return {
    mean: b0.dtSys.mean + (b1.dtSys.mean - b0.dtSys.mean) * t,
    p50: b0.dtSys.p50 + (b1.dtSys.p50 - b0.dtSys.p50) * t,
    p95: b0.dtSys.p95 + (b1.dtSys.p95 - b0.dtSys.p95) * t,
  };
};
const problems = [];
if (!report.includes("run_20261018_011527")) problems.push("report does not name the primary run");
for (const row of rows) {
  const i = cases.findIndex((c) => c.id === row.id);
  if (i < 0) { problems.push("report row not in results: " + row.id); continue; }
  const c = cases[i].dtSys;
  const base = baseAt(i);
  const close = (a, b, tol) => Math.abs(a - b) <= tol;
  if (!close(row.mean, +(c.mean * 1000).toFixed(2), 0.02)) problems.push(row.id + " mean mismatch: report " + row.mean + " raw " + (c.mean * 1000).toFixed(3));
  if (!close(row.p50, +(c.p50 * 1000).toFixed(2), 0.02)) problems.push(row.id + " p50 mismatch");
  if (!close(row.p95, +(c.p95 * 1000).toFixed(2), 0.02)) problems.push(row.id + " p95 mismatch");
  if (!close(row.dMean, +((c.mean - base.mean) * 1000).toFixed(2), 0.02)) problems.push(row.id + " dMean mismatch: report " + row.dMean + " calc " + ((c.mean - base.mean) * 1000).toFixed(2));
}
console.log("report rows checked: " + rows.length);
console.log(problems.length ? "FAIL\n" + problems.join("\n") : "PASS: report table matches results.json");
process.exit(problems.length ? 1 : 0);
