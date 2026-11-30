// Deterministic layered layout for the MoonForge impact graph.
// Kept separate from DOM code so the geometry can be tested in Node.

const LAYERS = ["artifact", "function", "api", "capability", "policy"];
const NODE_WIDTH = 172;
const NODE_HEIGHT = 54;

export function severityColor(severity) {
  switch (severity) {
    case "critical": return "#ff5c7a";
    case "high": return "#ff9f43";
    case "medium": return "#f7d154";
    case "low": return "#6ea8fe";
    default: return "#7dd3fc";
  }
}

export function kindLabel(kind) {
  return ({
    artifact: "ARTIFACT",
    function: "FUNCTION",
    api: "API",
    capability: "CAPABILITY",
    policy: "POLICY",
  })[kind] || kind.toUpperCase();
}

export function layoutGraph(graph) {
  const sourceNodes = Array.isArray(graph?.nodes) ? graph.nodes : [];
  const sourceEdges = Array.isArray(graph?.edges) ? graph.edges : [];
  const groups = new Map(LAYERS.map((kind) => [kind, []]));
  for (const node of sourceNodes) {
    const kind = LAYERS.includes(node.kind) ? node.kind : "api";
    groups.get(kind).push(node);
  }
  for (const list of groups.values()) {
    list.sort((a, b) => a.id.localeCompare(b.id));
  }
  const maxRows = Math.max(1, ...[...groups.values()].map((list) => list.length));
  const width = 1180;
  const height = Math.max(360, maxRows * 92 + 90);
  const positioned = [];
  const byId = new Map();
  for (let layer = 0; layer < LAYERS.length; layer++) {
    const list = groups.get(LAYERS[layer]);
    const x = 54 + layer * 250;
    const startY = (height - list.length * 92) / 2 + 18;
    for (let i = 0; i < list.length; i++) {
      const node = { ...list[i], x, y: startY + i * 92, width: NODE_WIDTH, height: NODE_HEIGHT, layer };
      positioned.push(node);
      byId.set(node.id, node);
    }
  }
  const edges = sourceEdges.map((edge) => {
    const from = byId.get(edge.from);
    const to = byId.get(edge.to);
    if (!from || !to) return { ...edge, path: "", missing: true };
    const x1 = from.x + from.width;
    const y1 = from.y + from.height / 2;
    const x2 = to.x;
    const y2 = to.y + to.height / 2;
    const bend = Math.max(48, Math.abs(x2 - x1) * 0.45);
    const path = `M ${x1} ${y1} C ${x1 + bend} ${y1}, ${x2 - bend} ${y2}, ${x2} ${y2}`;
    return { ...edge, path, missing: false };
  });
  return { width, height, nodes: positioned, edges };
}

export function pathNodeSet(path) {
  return new Set(Array.isArray(path?.nodes) ? path.nodes : []);
}

export function connectedNodeSet(graph, nodeId) {
  const found = new Set([nodeId]);
  for (const edge of graph?.edges || []) {
    if (edge.from === nodeId) found.add(edge.to);
    if (edge.to === nodeId) found.add(edge.from);
  }
  return found;
}
