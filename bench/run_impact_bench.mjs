import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createRuntime } from "../web/runtime.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const runs = Number(process.argv[2] || 100);
const limit = Number(process.env.MOONFORGE_IMPACT_P95_MS || 150);
const wasm = new WebAssembly.Module(readFileSync(resolve(root, "web/main.wasm")));
const runtime = createRuntime(wasm);
const baseline = readFileSync(resolve(root, "examples/dbg.exe"));
const candidate = readFileSync(resolve(root, "examples/dbg_v2.exe"));
const policy = readFileSync(resolve(root, "fixtures_breadth/impact-policy.json"), "utf8");
const files = { "baseline.exe": baseline, "candidate.exe": candidate };
const argv = ["moonforge-impact", "baseline.exe", "candidate.exe", "--policy", policy];

for (let i = 0; i < 5; i++) runtime.run(files, argv);
const samples = [];
for (let i = 0; i < runs; i++) {
  const started = performance.now();
  const result = runtime.run(files, argv);
  const elapsed = performance.now() - started;
  const parsed = JSON.parse(result.stdout);
  if (parsed.verdict?.status !== "block") throw new Error("impact benchmark produced wrong verdict");
  samples.push(elapsed);
}
samples.sort((a, b) => a - b);
const p50 = samples[Math.floor(samples.length * 0.5)];
const p95 = samples[Math.floor(samples.length * 0.95)];
const passed = p95 <= limit;
console.log(JSON.stringify({ runs, p50_ms: Number(p50.toFixed(2)), p95_ms: Number(p95.toFixed(2)), p95_limit_ms: limit, passed }));
if (!passed) process.exit(1);
