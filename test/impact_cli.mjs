import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const baseline = resolve(root, "examples/dbg.exe");
const candidate = resolve(root, "examples/dbg_v2.exe");
const policy = resolve(root, "fixtures_breadth/impact-policy.json");

let failures = 0;
function check(name, ok, detail = "") {
  console.log(`${ok ? "PASS" : "FAIL"} ${name}${detail ? ": " + detail : ""}`);
  if (!ok) failures++;
}

function run(oldPath, newPath, policyPath) {
  const args = ["run", "cmd/impact", "--", oldPath, newPath];
  if (policyPath) args.push("--policy", policyPath);
  const result = spawnSync("moon", args, { cwd: root, encoding: "utf8" });
  return { ...result, json: result.stdout ? JSON.parse(result.stdout) : null };
}

const blocked = run(baseline, candidate, policy);
check("impact CLI exits 1 on block", blocked.status === 1, String(blocked.status));
check("impact CLI emits impact protocol", blocked.json?.protocol === "moonforge-impact-v1", blocked.json?.protocol);
check("impact CLI explains score", blocked.json?.verdict?.score === 80, String(blocked.json?.verdict?.score));
check("impact CLI finds process injection", blocked.json?.capabilities?.added?.some((cap) => cap.id === "process-injection"));
check("impact CLI reaches policy node", blocked.json?.graph?.nodes?.some((node) => node.kind === "policy"));

const passed = run(baseline, baseline, null);
check("impact CLI exits 0 on pass", passed.status === 0, String(passed.status));
check("impact CLI identical baseline passes", passed.json?.verdict?.status === "pass", passed.json?.verdict?.status);

const invalid = run(baseline, candidate, resolve(root, "fixtures_breadth/impact-policy-invalid.json"));
check("impact CLI invalid policy exits 2", invalid.status === 2, String(invalid.status));
check("impact CLI invalid policy is JSON error", typeof invalid.json?.error === "string", invalid.json?.error);

if (failures) process.exit(1);
console.log("impact CLI PASS");
