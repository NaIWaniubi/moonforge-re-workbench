import { layoutGraph, pathNodeSet, connectedNodeSet } from "../web/graph-layout.js";

let failures = 0;
function check(name, ok, detail = "") {
  console.log(`${ok ? "PASS" : "FAIL"} ${name}${detail ? ": " + detail : ""}`);
  if (!ok) failures++;
}

const graph = {
  nodes: [
    { id: "artifact:new", kind: "artifact", label: "Candidate", severity: "info" },
    { id: "fn:4224", kind: "function", label: "FN 4224", severity: "high" },
    { id: "api:CreateRemoteThread", kind: "api", label: "CreateRemoteThread", severity: "high" },
    { id: "cap:process-injection", kind: "capability", label: "Process injection", severity: "critical" },
    { id: "policy:no-remote-thread", kind: "policy", label: "no-remote-thread", severity: "high" },
  ],
  edges: [
    { from: "artifact:new", to: "fn:4224", kind: "contains", label: "changes" },
    { from: "fn:4224", to: "api:CreateRemoteThread", kind: "calls", label: "invokes" },
    { from: "api:CreateRemoteThread", to: "cap:process-injection", kind: "unlocks", label: "introduces" },
    { from: "api:CreateRemoteThread", to: "policy:no-remote-thread", kind: "violates", label: "triggers" },
  ],
};

const first = layoutGraph(graph);
const second = layoutGraph(graph);
check("all nodes positioned", first.nodes.length === graph.nodes.length, String(first.nodes.length));
check("all edges resolved", first.edges.every((edge) => !edge.missing && edge.path.startsWith("M ")), String(first.edges.length));
check("layout is deterministic", JSON.stringify(first) === JSON.stringify(second));
check("layers increase left to right", first.nodes.every((node, i, arr) => i === 0 || arr[i - 1].layer <= node.layer));
check("coordinates are finite", first.nodes.every((node) => [node.x, node.y, node.width, node.height].every(Number.isFinite)));
check("path focus set is exact", pathNodeSet({ nodes: ["a", "b"] }).size === 2);
check("connected focus includes neighbors", connectedNodeSet(graph, "api:CreateRemoteThread").size === 4);

if (failures) process.exit(1);
console.log("graph layout PASS");
