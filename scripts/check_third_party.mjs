import { existsSync, readFileSync, readdirSync } from "node:fs";
import { createHash } from "node:crypto";
import { dirname, extname, join, resolve, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const failures = [];

function check(name, ok, detail = "") {
  console.log(`${ok ? "PASS" : "FAIL"} ${name}${detail ? ": " + detail : ""}`);
  if (!ok) failures.push(name);
}

function read(path) {
  return readFileSync(join(root, path));
}

function sameBytes(a, b) {
  return existsSync(join(root, a)) && existsSync(join(root, b)) && read(a).equals(read(b));
}

for (const path of [
  "LICENSE",
  "NOTICE",
  "THIRD_PARTY_NOTICES.md",
  "PROPOSAL.md",
  "web/LICENSE-APACHE-2.0.txt",
  "web/NOTICE",
  "web/THIRD_PARTY_NOTICES.md",
  "web/main.wasm",
]) {
  check(`required file ${path}`, existsSync(join(root, path)));
}

const license = existsSync(join(root, "LICENSE")) ? read("LICENSE").toString("utf8") : "";
check("complete Apache-2.0 text", license.includes("Apache License") && license.includes("Version 2.0") && license.includes("TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION"));

const notice = existsSync(join(root, "NOTICE")) ? read("NOTICE").toString("utf8") : "";
check("MoonPlist attribution retained", notice.includes("MoonPlist") && notice.includes("Copyright 2026 Han-Wentao"));

const thirdParty = existsSync(join(root, "THIRD_PARTY_NOTICES.md")) ? read("THIRD_PARTY_NOTICES.md").toString("utf8") : "";
check("moonplist version and source recorded", thirdParty.includes("Han-Wentao/moonplist") && thirdParty.includes("0.1.1"));
const wasmHash = existsSync(join(root, "web/main.wasm")) ? createHash("sha256").update(read("web/main.wasm")).digest("hex") : "";
if (process.argv.includes("--strict-hash")) {
  check("browser wasm hash recorded", wasmHash.length === 64 && thirdParty.includes(wasmHash), wasmHash);
}

check("browser license copy matches root", sameBytes("LICENSE", "web/LICENSE-APACHE-2.0.txt"));
check("browser NOTICE copy matches root", sameBytes("NOTICE", "web/NOTICE"));
check("browser third-party map matches root", sameBytes("THIRD_PARTY_NOTICES.md", "web/THIRD_PARTY_NOTICES.md"));
check("Notepad binary removed", !existsSync(join(root, "examples/notepad.exe")));

const allowedExecutables = new Set([
  "examples/dbg.exe",
  "examples/dbg_v2.exe",
  "web/demo/dbg.exe",
  "web/demo/dbg_v2.exe",
]);
const unexpectedExecutables = [];
function walk(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if ([".git", ".tower", "_build", "node_modules", ".mooncakes"].includes(entry.name)) continue;
    const path = join(dir, entry.name);
    if (entry.isDirectory()) {
      walk(path);
    } else if (entry.isFile() && [".exe", ".dll"].includes(extname(entry.name).toLowerCase())) {
      const rel = relative(root, path).replaceAll("\\", "/");
      if (!allowedExecutables.has(rel)) unexpectedExecutables.push(rel);
    }
  }
}
if (existsSync(root)) walk(root);
check("no unexpected executable distributions", unexpectedExecutables.length === 0, unexpectedExecutables.join(", "));

const proposal = existsSync(join(root, "PROPOSAL.md")) ? read("PROPOSAL.md").toString("utf8") : "";
const proposalBody = proposal.replace(/^<!--[\s\S]*?-->\s*/, "");
check("Markdown proposal present", proposalBody.startsWith("#") && proposalBody.includes("GitHub"));

if (failures.length > 0) {
  console.error(`\nthird-party compliance FAIL (${failures.length})`);
  process.exit(1);
}
console.log("\nthird-party compliance PASS");
