import { createRuntime } from "./runtime.mjs";
import { layoutGraph, severityColor, kindLabel, pathNodeSet, connectedNodeSet } from "./graph-layout.js";

const drop = document.getElementById("drop");
const fileInput = document.getElementById("file");
const q = document.getElementById("q");
const policyInput = document.getElementById("policy");
const go = document.getElementById("go");
const exportBtn = document.getElementById("export");
const exportSvgBtn = document.getElementById("exportSvg");
const demoBtn = document.getElementById("demo");
const msg = document.getElementById("msg");
const out = document.getElementById("out");
const filesEl = document.getElementById("files");

const DEMO_POLICY = JSON.stringify({
  rules: [
    {
      id: "no-remote-thread",
      kind: "import",
      change: "added",
      key_prefix: "KERNEL32.dll!CreateRemoteThread",
      severity: "high",
    },
    {
      id: "no-remote-memory",
      kind: "import",
      change: "added",
      key_prefix: "KERNEL32.dll!VirtualAllocEx",
      severity: "high",
    },
  ],
}, null, 2);

let modulePromise = null;
let runtime = null;
let current = [];
let lastResult = null;
let lastImpact = null;
let lastGraphLayout = null;
let activeNodeId = null;
let activePathId = null;

const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const short = (s, n = 16) => s && s.length > n ? s.slice(0, n) + "…" : s;
const hex = (n) => "0x" + Number(n ?? 0).toString(16);

async function loadRuntime() {
  if (!modulePromise) {
    msg.textContent = "loading wasm…";
    modulePromise = fetch("./main.wasm")
      .then((r) => { if (!r.ok) throw new Error("HTTP " + r.status); return r.arrayBuffer(); })
      .then((buf) => new WebAssembly.Module(buf))
      .then((m) => {
        runtime = createRuntime(m);
        msg.textContent = "wasm ready";
        msg.className = "ok";
        return runtime;
      });
  }
  return modulePromise;
}

function renderFiles() {
  filesEl.innerHTML = current.map((f) => `<span class="filechip"><b>${esc(f.name)}</b> · ${f.bytes.length} B</span>`).join("");
  drop.innerHTML = current.length
    ? `<strong>${current.length} 个 artifact 已就绪</strong><br />两个 PE 会自动进入发布证据指挥台`
    : `<strong>拖入两个 PE 构建版本</strong><br />自动恢复函数边界、对齐语义变化、归因新增 API，并生成发布判决与证据路径`;
}

function renderArtifact(a) {
  const x = a.xref_v2;
  const ledger = x?.ledger || {};
  const readClass = a.read_status === "ok" ? "ok" : "bad";
  const parseClass = a.parse_status === "parsed" ? "ok" : a.parse_status === "missing" ? "bad" : "warn";
  let html = `<section class="card">
    <h2>${esc(a.name)} <span class="pill">${esc(a.format)}</span></h2>
    <table><tbody>
      <tr><th>read</th><td class="${readClass}">${esc(a.read_status)}</td></tr>
      <tr><th>parse</th><td class="${parseClass}">${esc(a.parse_status)}</td></tr>
      <tr><th>size</th><td class="num">${a.size} B</td></tr>
      <tr><th>sha256</th><td title="${esc(a.sha256)}">${esc(short(a.sha256, 20))}</td></tr>
      <tr><th>sections</th><td class="num">${a.summary.sections}</td></tr>
      <tr><th>symbols</th><td class="num">${a.summary.symbols}</td></tr>
      <tr><th>imports</th><td class="num">${a.summary.imports}</td></tr>
      <tr><th>exports</th><td class="num">${a.summary.exports}</td></tr>
    </tbody></table>`;
  if (x) {
    html += `<h2>IAT → 调用点证据</h2>
      <table><tbody>
        <tr><th>decoded calls</th><td class="num">${ledger.decoded_calls ?? 0}</td></tr>
        <tr><th>attributed</th><td class="num">${x.sites?.length ?? 0}</td></tr>
        <tr><th>unresolved direct</th><td class="num">${ledger.unresolved_direct ?? 0}</td></tr>
        <tr><th>indirect</th><td class="num">${ledger.indirect_calls ?? 0}</td></tr>
        <tr><th>refused bytes</th><td class="num">${ledger.refused_bytes ?? 0}</td></tr>
        <tr><th>sections scanned</th><td class="num">${ledger.sections_scanned ?? 0}</td></tr>
      </tbody></table>`;
    if (x.by_api?.length) {
      html += `<table><thead><tr><th>API</th><th class="num">sites</th></tr></thead><tbody>`;
      for (const item of x.by_api.slice(0, 15)) html += `<tr><td>${esc(item.api)}</td><td class="num">${item.count}</td></tr>`;
      html += `</tbody></table>`;
    }
  } else {
    html += `<div class="empty">${a.parse_status === "parsed" ? "非 PE：未伪造 xref 空表。" : "输入不可用或未解析：未生成 xref 证据。"}</div>`;
  }
  html += `</section>`;
  return html;
}

function diffRows(items) {
  if (!items?.length) return "";
  return `<table><thead><tr><th>change</th><th>kind</th><th>key</th><th>old</th><th>new</th></tr></thead><tbody>` +
    items.map((d) => `<tr><td class="${d.change === "added" ? "ok" : d.change === "removed" ? "bad" : "warn"}">${esc(d.change)}</td><td>${esc(d.kind)}</td><td>${esc(d.key)}</td><td>${esc(d.old_value)}</td><td>${esc(d.new_value)}</td></tr>`).join("") +
    `</tbody></table>`;
}

function renderLegacy(j) {
  let html = `<div class="grid">${(j.artifacts || []).map(renderArtifact).join("")}</div>`;
  if (j.diff) {
    html += `<section class="card" style="margin-top:14px"><h2>Old / New 发布差分</h2>
      ${diffRows(j.diff.added)}${diffRows(j.diff.removed)}${diffRows(j.diff.changed)}
      ${!j.diff.added?.length && !j.diff.removed?.length && !j.diff.changed?.length ? `<div class="empty">两个 artifact 的归一化事实一致。</div>` : ""}
    </section>`;
  }
  if (j.gate) {
    html += `<section class="card" style="margin-top:14px"><h2>Policy gate · <span class="${j.gate.passed ? "ok" : "bad"}">${j.gate.passed ? "PASS" : "BLOCK"}</span></h2>`;
    if (j.gate.error) html += `<div class="bad">${esc(j.gate.error)}</div>`;
    else if (j.gate.violations?.length) {
      html += `<table><thead><tr><th>rule</th><th>severity</th><th>key</th><th>message</th></tr></thead><tbody>`;
      for (const v of j.gate.violations) html += `<tr><td>${esc(v.rule_id)}</td><td>${esc(v.severity)}</td><td>${esc(v.key)}</td><td>${esc(v.message)}</td></tr>`;
      html += `</tbody></table>`;
    } else html += `<div class="empty">没有匹配的违规项。</div>`;
    html += `</section>`;
  }
  if (j.matches?.length) {
    html += `<section class="card" style="margin-top:14px"><h2>跨文件检索命中</h2><table><tbody>`;
    for (const m of j.matches) html += `<tr><td><span class="pill">${Number(m.score).toFixed(3)}</span></td><td>${esc(m.path)}</td><td>${esc(m.snippet)}</td></tr>`;
    html += `</tbody></table></section>`;
  }
  html += `<details style="margin-top:14px"><summary>Raw canonical JSON</summary><pre>${esc(JSON.stringify(j, null, 2))}</pre></details>`;
  return html;
}

function metric(label, value, detail, cls = "") {
  return `<div class="metric ${cls}"><div class="k">${esc(label)}</div><div class="v">${esc(value)}</div><div class="d">${esc(detail)}</div></div>`;
}

function renderGraph(j, layout) {
  const edges = layout.edges.map((edge) => {
    if (edge.missing) return "";
    return `<path class="graph-edge animated" data-from="${esc(edge.from)}" data-to="${esc(edge.to)}" d="${edge.path}" marker-end="url(#arrow)"></path>`;
  }).join("");
  const nodes = layout.nodes.map((node) => {
    const color = severityColor(node.severity);
    const label = short(node.label, 22);
    return `<g class="graph-node" data-id="${esc(node.id)}" transform="translate(${node.x} ${node.y})">
      <rect width="${node.width}" height="${node.height}" rx="10" fill="${color}18" stroke="${color}" stroke-width="1.4"></rect>
      <text class="graph-kind" x="12" y="17">${esc(kindLabel(node.kind))}</text>
      <text class="graph-label" x="12" y="37">${esc(label)}</text>
    </g>`;
  }).join("");
  return `<div class="graph-wrap"><svg id="impactGraph" xmlns="http://www.w3.org/2000/svg" width="${layout.width}" height="${layout.height}" viewBox="0 0 ${layout.width} ${layout.height}">
    <defs>
      <filter id="nodeGlow" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="3" result="b"></feGaussianBlur><feMerge><feMergeNode in="b"></feMergeNode><feMergeNode in="SourceGraphic"></feMergeNode></feMerge></filter>
      <filter id="edgeGlow" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="2" result="b"></feGaussianBlur><feMerge><feMergeNode in="b"></feMergeNode><feMergeNode in="SourceGraphic"></feMergeNode></feMerge></filter>
      <marker id="arrow" markerWidth="8" markerHeight="8" refX="7" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 Z" fill="#67e8f9"></path></marker>
    </defs>
    ${edges}${nodes}
  </svg></div>`;
}

function capabilityCards(capabilities) {
  if (!capabilities?.length) return `<div class="empty">没有新增能力。</div>`;
  return `<div class="cap-grid">${capabilities.map((cap) => `<div class="cap-card ${esc(cap.severity)}">
    <div class="cap-label">${esc(cap.label)}</div>
    <div class="cap-desc">${esc(cap.description)}</div>
    <div class="cap-meta">${esc(cap.severity.toUpperCase())} · weight ${cap.weight} · ${esc(cap.id)}</div>
  </div>`).join("")}</div>`;
}

function functionRows(j) {
  const all = [
    ...(j.functions.added || []).map((d) => ({ ...d, _change: "added" })),
    ...(j.functions.changed || []).map((d) => ({ ...d, _change: "changed" })),
    ...(j.functions.removed || []).map((d) => ({ ...d, _change: "removed" })),
  ];
  if (!all.length) return `<div class="empty">函数语义与边界均未变化。</div>`;
  return `<table><thead><tr><th>change</th><th>function</th><th>size</th><th>instructions</th><th>added APIs</th><th>semantic hash</th></tr></thead><tbody>${all.map((d) => {
    const f = d.new || d.old || {};
    return `<tr>
      <td class="${d._change === "added" ? "ok" : d._change === "removed" ? "bad" : "warn"}">${esc(d._change)}</td>
      <td>${esc(d.key)}</td>
      <td class="num">${f.size ?? "—"}</td>
      <td class="num">${f.instruction_count ?? "—"}</td>
      <td>${esc((d.added_imports || []).join(", ") || "—")}</td>
      <td title="${esc(f.semantic_hash || "")}">${esc(short(f.semantic_hash, 18))}</td>
    </tr>`;
  }).join("")}</tbody></table>`;
}

function policyRows(j) {
  const nodes = (j.graph.nodes || []).filter((n) => n.kind === "policy");
  if (!nodes.length) return `<div class="empty">没有 policy 违规。</div>`;
  return `<table><thead><tr><th>rule</th><th>severity</th><th>evidence</th></tr></thead><tbody>${nodes.map((n) => `<tr><td>${esc(n.label)}</td><td class="bad">${esc(n.severity)}</td><td>${esc(n.detail)}</td></tr>`).join("")}</tbody></table>`;
}

function pathItems(j) {
  if (!j.paths?.length) return `<div class="empty">没有需要展示的风险路径。</div>`;
  return `<div class="path-list">${j.paths.map((path) => `<button class="path-item" data-path="${esc(path.id)}">
    <div class="top"><span class="title">${esc(path.title)}</span><span class="sev" style="color:${severityColor(path.severity)}">${esc(path.severity)}</span></div>
    <div class="summary">${esc(path.summary)}</div>
  </button>`).join("")}</div>`;
}

function renderCommand(j) {
  const status = j.verdict.status;
  const score = j.verdict.score;
  const confidence = j.verdict.confidence;
  const layout = layoutGraph(j.graph);
  lastGraphLayout = layout;
  const changedCount = (j.functions.changed || []).length;
  const addedCount = (j.functions.added || []).length;
  const apiCount = (j.imports.added || []).length;
  const capCount = (j.capabilities.added || []).length;
  return `<div class="dashboard">
    <section class="verdict-panel ${status}">
      <div class="verdict-ring ${status}" style="--ring:${Math.max(0, Math.min(100, score)) * 3.6}deg">
        <div class="ring-content"><div class="ring-status">${status.toUpperCase()}</div><div class="ring-score">risk score ${score}/100</div></div>
      </div>
      <div class="verdict-copy">
        <h2>Release verdict</h2>
        <p>${esc(j.verdict.summary)}</p>
        <div class="pipeline"><span>PARSE</span><span>FUNCTION BOUNDARY</span><span>SEMANTIC DIFF</span><span>CAPABILITY DELTA</span><span>POLICY</span><span>VERDICT</span></div>
      </div>
      <div class="artifact-pair">
        <div class="artifact-box"><div class="label">Baseline</div><div class="name">${esc(short(j.old_hash, 18))}</div><div class="hash">${esc(j.old_hash)}</div></div>
        <div class="artifact-box"><div class="label">Candidate</div><div class="name">${esc(short(j.new_hash, 18))}</div><div class="hash">${esc(j.new_hash)}</div></div>
      </div>
    </section>

    <section class="metrics">
      ${metric("Changed functions", changedCount, `${addedCount} added · semantic hash aligned`, "warn")}
      ${metric("New APIs", apiCount, (j.imports.added || []).slice(0, 3).join(", ") || "none", "cool")}
      ${metric("New capabilities", capCount, capCount ? "explainable capability delta" : "no capability delta", capCount ? "danger" : "")}
      ${metric("Evidence confidence", `${confidence}%`, `old ${j.coverage.old}% · new ${j.coverage.new}%`, confidence < 70 ? "warn" : "")}
    </section>

    <section class="card">
      <h2>变更影响图 <small>点击节点下钻 · 点击路径聚焦证据链</small></h2>
      ${renderGraph(j, layout)}
    </section>

    <div class="split">
      <section class="card"><h2>风险证据路径</h2>${pathItems(j)}</section>
      <section class="card detail-panel" id="detailPanel"><h2>Evidence inspector</h2><div class="detail-empty">点击左侧路径或图中的节点，查看字节级证据。</div></section>
    </div>

    <section class="card"><h2>Capability delta</h2>${capabilityCards(j.capabilities.added)}</section>
    <section class="card"><h2>Function-level semantic diff</h2>${functionRows(j)}</section>
    <section class="card"><h2>Policy violations</h2>${policyRows(j)}</section>
    <details><summary>Raw canonical JSON</summary><pre>${esc(JSON.stringify(j, null, 2))}</pre></details>
  </div>`;
}

function renderDetailNode(node) {
  const panel = document.getElementById("detailPanel");
  if (!panel) return;
  panel.innerHTML = `<h2>Evidence inspector</h2>
    <div class="detail-kind" style="color:${severityColor(node.severity)}">${esc(kindLabel(node.kind))} · ${esc(node.severity)}</div>
    <div class="detail-title">${esc(node.label)}</div>
    <div class="detail-text">${esc(node.detail)}</div>
    <div class="kv"><div class="k">node id</div><div class="v">${esc(node.id)}</div><div class="k">kind</div><div class="v">${esc(node.kind)}</div></div>`;
}

function renderDetailPath(path) {
  const panel = document.getElementById("detailPanel");
  if (!panel) return;
  const labels = path.nodes.map((id) => lastImpact?.graph.nodes.find((n) => n.id === id)?.label || id);
  panel.innerHTML = `<h2>Evidence inspector</h2>
    <div class="detail-kind" style="color:${severityColor(path.severity)}">${esc(path.severity)} · EVIDENCE PATH</div>
    <div class="detail-title">${esc(path.title)}</div>
    <div class="detail-text">${esc(path.summary)}</div>
    <div class="kv">${labels.map((label, i) => `<div class="k">step ${i + 1}</div><div class="v">${esc(label)}</div>`).join("")}</div>`;
}

function applyGraphHighlight() {
  if (!lastImpact || !lastGraphLayout) return;
  let focus = null;
  if (activePathId) {
    const path = lastImpact.paths.find((p) => p.id === activePathId);
    if (path) focus = pathNodeSet(path);
  }
  if (activeNodeId) focus = connectedNodeSet(lastImpact.graph, activeNodeId);
  for (const el of out.querySelectorAll(".graph-node")) {
    const id = el.dataset.id;
    el.classList.toggle("active", id === activeNodeId || (activePathId && focus?.has(id)));
    el.classList.toggle("dim", Boolean(focus && !focus.has(id)));
  }
  for (const el of out.querySelectorAll(".graph-edge")) {
    const active = focus && focus.has(el.dataset.from) && focus.has(el.dataset.to);
    el.classList.toggle("active", Boolean(active));
    el.classList.toggle("dim", Boolean(focus && !active));
    el.classList.toggle("animated", !focus);
  }
  for (const el of out.querySelectorAll(".path-item")) {
    el.classList.toggle("active", el.dataset.path === activePathId);
  }
}

function selectNode(id) {
  activeNodeId = id;
  activePathId = null;
  const node = lastImpact?.graph.nodes.find((n) => n.id === id);
  if (node) renderDetailNode(node);
  applyGraphHighlight();
}

function selectPath(id) {
  activePathId = id;
  activeNodeId = null;
  const path = lastImpact?.paths.find((p) => p.id === id);
  if (path) renderDetailPath(path);
  applyGraphHighlight();
}

function render(result) {
  activeNodeId = null;
  activePathId = null;
  lastImpact = result.impact || null;
  lastResult = result;
  out.innerHTML = lastImpact ? renderCommand(lastImpact) : renderLegacy(result);
}

async function analyze() {
  if (!current.length) { msg.textContent = "先拖入至少一个文件"; msg.className = "bad"; return; }
  await loadRuntime();
  const files = Object.fromEntries(current.map((f) => [f.name, f.bytes]));
  const argv = ["moonforge-web-v2", ...current.map((f) => f.name)];
  if (q.value.trim()) argv.push("--query", q.value.trim());
  if (policyInput.value.trim()) argv.push("--policy", policyInput.value.trim());
  let base;
  try {
    base = JSON.parse(runtime.run(files, argv).stdout);
  } catch (e) {
    msg.textContent = "wasm 执行失败：" + (e?.message || String(e));
    msg.className = "bad";
    return;
  }
  if (base.error) {
    msg.textContent = base.error;
    msg.className = "bad";
    return;
  }
  let impact = null;
  if (current.length === 2 && base.artifacts?.every((a) => a.format === "pe" && a.parse_status === "parsed")) {
    const impactArgv = ["moonforge-impact", current[0].name, current[1].name];
    if (policyInput.value.trim()) impactArgv.push("--policy", policyInput.value.trim());
    try {
      impact = JSON.parse(runtime.run(files, impactArgv).stdout);
      if (impact.error) throw new Error(impact.error);
    } catch (e) {
      msg.textContent = "影响图分析失败：" + (e?.message || String(e));
      msg.className = "bad";
      return;
    }
  }
  render({ ...base, impact });
  msg.textContent = impact
    ? `ok · ${impact.verdict.status.toUpperCase()} · risk ${impact.verdict.score}/100 · ${impact.graph.nodes.length} evidence nodes`
    : `ok · ${current.length} artifact(s)`;
  msg.className = impact?.verdict.status === "block" ? "bad" : "ok";
}

async function accept(fileList) {
  const incoming = [...fileList];
  for (const file of incoming) {
    const bytes = new Uint8Array(await file.arrayBuffer());
    current = current.filter((f) => f.name !== file.name);
    current.push({ name: file.name, bytes });
  }
  renderFiles();
  await analyze();
}

async function loadDemo() {
  const defs = [
    ["demo/dbg.exe", "baseline.exe"],
    ["demo/dbg_v2.exe", "candidate.exe"],
  ];
  const loaded = await Promise.all(defs.map(async ([url, name]) => {
    const r = await fetch(url);
    if (!r.ok) throw new Error(url + " HTTP " + r.status);
    return { name, bytes: new Uint8Array(await r.arrayBuffer()) };
  }));
  current = loaded;
  policyInput.value = DEMO_POLICY;
  q.value = "";
  renderFiles();
  await analyze();
}

function download(name, content, type) {
  const blob = new Blob([content], { type });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

drop.addEventListener("click", () => fileInput.click());
fileInput.addEventListener("change", () => fileInput.files.length && accept(fileInput.files));
for (const t of ["dragenter", "dragover"]) drop.addEventListener(t, (e) => { e.preventDefault(); drop.classList.add("over"); });
for (const t of ["dragleave", "drop"]) drop.addEventListener(t, () => drop.classList.remove("over"));
drop.addEventListener("drop", (e) => { e.preventDefault(); if (e.dataTransfer.files.length) accept(e.dataTransfer.files); });
go.addEventListener("click", analyze);
q.addEventListener("keydown", (e) => { if (e.key === "Enter") analyze(); });
demoBtn.addEventListener("click", () => loadDemo().catch((e) => { msg.textContent = "demo 加载失败：" + e.message; msg.className = "bad"; }));
exportBtn.addEventListener("click", () => {
  if (!lastResult) { msg.textContent = "还没有可导出的结果"; msg.className = "bad"; return; }
  download("moonforge-report.json", JSON.stringify(lastResult, null, 2), "application/json");
});
exportSvgBtn.addEventListener("click", () => {
  const svg = document.getElementById("impactGraph");
  if (!svg) { msg.textContent = "还没有可导出的影响图"; msg.className = "bad"; return; }
  const clone = svg.cloneNode(true);
  clone.setAttribute("xmlns", "http://www.w3.org/2000/svg");
  download("moonforge-impact.svg", new XMLSerializer().serializeToString(clone), "image/svg+xml");
});
out.addEventListener("click", (e) => {
  const node = e.target.closest(".graph-node");
  if (node) { selectNode(node.dataset.id); return; }
  const path = e.target.closest(".path-item");
  if (path) selectPath(path.dataset.path);
});
loadRuntime().catch(() => { msg.textContent = "wasm 加载失败：请用 http:// 打开本页"; msg.className = "bad"; });
