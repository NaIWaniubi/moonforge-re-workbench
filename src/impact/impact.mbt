// impact: explainable release impact. The graph always follows real evidence:
// artifact -> function -> imported API -> capability -> policy violation.

///|
pub(all) struct FunctionDelta {
  change : String
  key : String
  old_function : FunctionFact?
  new_function : FunctionFact?
  added_imports : Array[String]
  removed_imports : Array[String]
  added_direct_calls : Array[String]
  removed_direct_calls : Array[String]
} derive(Debug)

///|
pub(all) struct ImpactNode {
  id : String
  kind : String
  label : String
  severity : String
  detail : String
} derive(Debug)

///|
pub(all) struct ImpactEdge {
  from : String
  to : String
  kind : String
  label : String
} derive(Debug)

///|
pub(all) struct ImpactPath {
  id : String
  severity : String
  title : String
  summary : String
  nodes : Array[String]
} derive(Debug)

///|
pub(all) struct ImpactVerdict {
  status : String
  score : Int32
  confidence : Int32
  summary : String
} derive(Debug)

///|
pub(all) struct ImpactReport {
  old_hash : String
  new_hash : String
  old_coverage : Int32
  new_coverage : Int32
  added_functions : Array[FunctionDelta]
  removed_functions : Array[FunctionDelta]
  changed_functions : Array[FunctionDelta]
  added_imports : Array[String]
  removed_imports : Array[String]
  added_capabilities : Array[CapabilityFact]
  removed_capabilities : Array[CapabilityFact]
  nodes : Array[ImpactNode]
  edges : Array[ImpactEdge]
  paths : Array[ImpactPath]
  verdict : ImpactVerdict
} derive(Debug)

///|
fn no_loc() -> @diff.FactLocation {
  { section: "", rva: 0L, va: 0L, file_offset: 0L, size: 0L, }
}

///|
fn contains_text(text : String, needle : String) -> Bool {
  if needle.length() == 0 {
    return true
  }
  if needle.length() > text.length() {
    return false
  }
  let mut i = 0
  while i + needle.length() <= text.length() {
    let mut j = 0
    let mut same = true
    while j < needle.length() {
      if text[i + j] != needle[j] {
        same = false
        break
      }
      j = j + 1
    }
    if same {
      return true
    }
    i = i + 1
  }
  false
}

///|
fn push_unique(values : Array[String], value : String) -> Unit {
  for existing in values {
    if existing == value {
      return
    }
  }
  values.push(value)
}

///|
fn sorted_unique(values : Array[String]) -> Array[String] {
  let out : Array[String] = []
  for value in values {
    push_unique(out, value)
  }
  out.sort_by(fn(a, b) { a.compare(b) })
  out
}

///|
fn import_keys(data : Bytes) -> Array[String] {
  let pe = match @pe.parse(data) {
    Ok(value) => value
    Err(_) => return []
  }
  let out : Array[String] = []
  for imp in pe.imports {
    out.push(imp.library + "!" + imp.name)
  }
  for imp in pe.delay_imports {
    out.push(imp.library + "!" + imp.name)
  }
  sorted_unique(out)
}

///|
fn xref_apis(data : Bytes) -> Array[String] {
  let report = @peinfo.xref_v2_of(data)
  let out : Array[String] = []
  for pair in report.by_api {
    out.push(pair.0)
  }
  out
}

///|
pub fn set_delta(
  old : Array[String],
  new : Array[String],
) -> (Array[String], Array[String]) {
  let added : Array[String] = []
  let removed : Array[String] = []
  for value in new {
    let mut found = false
    for prior in old {
      if prior == value {
        found = true
        break
      }
    }
    if !found {
      push_unique(added, value)
    }
  }
  for value in old {
    let mut found = false
    for prior in new {
      if prior == value {
        found = true
        break
      }
    }
    if !found {
      push_unique(removed, value)
    }
  }
  added.sort_by(fn(a, b) { a.compare(b) })
  removed.sort_by(fn(a, b) { a.compare(b) })
  (added, removed)
}

///|
pub fn capability_set_delta(
  old : Array[CapabilityFact],
  new : Array[CapabilityFact],
) -> (Array[CapabilityFact], Array[CapabilityFact]) {
  let added : Array[CapabilityFact] = []
  let removed : Array[CapabilityFact] = []
  for capability in new {
    let mut found = false
    for prior in old {
      if prior.id == capability.id {
        found = true
        break
      }
    }
    let mut already_added = false
    for prior in added {
      if prior.id == capability.id {
        already_added = true
        break
      }
    }
    if !found && !already_added {
      added.push(capability)
    }
  }
  for capability in old {
    let mut found = false
    for prior in new {
      if prior.id == capability.id {
        found = true
        break
      }
    }
    let mut already_removed = false
    for prior in removed {
      if prior.id == capability.id {
        already_removed = true
        break
      }
    }
    if !found && !already_removed {
      removed.push(capability)
    }
  }
  added.sort_by(fn(a, b) { a.id.compare(b.id) })
  removed.sort_by(fn(a, b) { a.id.compare(b.id) })
  (added, removed)
}

///|
fn function_key(function : FunctionFact) -> String {
  "rva:" + function.start_rva.to_string()
}

///|
fn direct_call_keys(function : FunctionFact?) -> Array[String] {
  let out : Array[String] = []
  match function {
    Some(value) =>
      for call in value.direct_calls {
        out.push(call.call_rva.to_string() + "->" + call.target_label)
      }
    None => ()
  }
  out
}

///|
fn make_delta(
  change : String,
  old_function : FunctionFact?,
  new_function : FunctionFact?,
) -> FunctionDelta {
  let mut old_imports : Array[String] = []
  let mut new_imports : Array[String] = []
  match old_function {
    Some(value) => old_imports = value.imports
    None => ()
  }
  match new_function {
    Some(value) => new_imports = value.imports
    None => ()
  }
  let (added, removed) = set_delta(old_imports, new_imports)
  let (added_direct_calls, removed_direct_calls) = set_delta(
    direct_call_keys(old_function),
    direct_call_keys(new_function),
  )
  let key = match new_function {
    Some(value) => function_key(value)
    None =>
      match old_function {
        Some(value) => function_key(value)
        None => ""
      }
  }
  {
    change,
    key,
    old_function,
    new_function,
    added_imports: added,
    removed_imports: removed,
    added_direct_calls,
    removed_direct_calls,
  }
}

///|
/// Match exact semantic identities first, then same-RVA functions. Anything
/// unmatched is an explicit addition/removal; no fuzzy matching is hidden.
pub fn function_deltas(
  old : PeFunctionReport,
  new : PeFunctionReport,
) -> (Array[FunctionDelta], Array[FunctionDelta], Array[FunctionDelta]) {
  let matched : Array[Bool] = []
  for i = 0; i < old.functions.length(); i = i + 1 {
    matched.push(false)
  }
  let added : Array[FunctionDelta] = []
  let changed : Array[FunctionDelta] = []
  for new_fn in new.functions {
    let mut same_rva = -1
    let mut same_semantic = -1
    for i = 0; i < old.functions.length(); i = i + 1 {
      if matched[i] {
        continue
      }
      let old_fn = old.functions[i]
      if old_fn.start_rva == new_fn.start_rva && same_rva < 0 {
        same_rva = i
      }
      if old_fn.semantic_hash == new_fn.semantic_hash && same_semantic < 0 {
        same_semantic = i
      }
    }
    if same_semantic >= 0 {
      matched[same_semantic] = true
      continue
    }
    if same_rva >= 0 {
      matched[same_rva] = true
      changed.push(
        make_delta("changed", Some(old.functions[same_rva]), Some(new_fn)),
      )
    } else {
      added.push(make_delta("added", None, Some(new_fn)))
    }
  }
  let removed : Array[FunctionDelta] = []
  for i = 0; i < old.functions.length(); i = i + 1 {
    if !matched[i] {
      removed.push(make_delta("removed", Some(old.functions[i]), None))
    }
  }
  (added, removed, changed)
}

///|
fn diff_item(
  change : String,
  kind : String,
  key : String,
  old_value : String,
  new_value : String,
) -> @diff.DiffItem {
  {
    change,
    kind,
    key,
    old_value,
    new_value,
    old_location: if change == "added" {
      None
    } else {
      Some(no_loc())
    },
    new_location: if change == "removed" {
      None
    } else {
      Some(no_loc())
    },
  }
}

///|
fn policy_report(
  old_data : Bytes,
  new_data : Bytes,
  added_functions : Array[FunctionDelta],
  removed_functions : Array[FunctionDelta],
  changed_functions : Array[FunctionDelta],
  policy : @policy.Policy?,
) -> @policy.GateResult {
  let parsed = match policy {
    Some(value) => value
    None => return { violations: [], passed: true, }
  }
  let added : Array[@diff.DiffItem] = []
  let removed : Array[@diff.DiffItem] = []
  let changed : Array[@diff.DiffItem] = []
  let (new_imports, old_imports) = set_delta(
    import_keys(old_data),
    import_keys(new_data),
  )
  for key in new_imports {
    added.push(diff_item("added", "import", key, "", key))
  }
  for key in old_imports {
    removed.push(diff_item("removed", "import", key, key, ""))
  }
  for delta in added_functions {
    match delta.new_function {
      Some(value) =>
        added.push(
          diff_item("added", "function", delta.key, "", value.semantic_hash),
        )
      None => ()
    }
  }
  for delta in removed_functions {
    match delta.old_function {
      Some(value) =>
        removed.push(
          diff_item("removed", "function", delta.key, value.semantic_hash, ""),
        )
      None => ()
    }
  }
  for delta in changed_functions {
    let old_value = match delta.old_function {
      Some(value) => value.semantic_hash
      None => ""
    }
    let new_value = match delta.new_function {
      Some(value) => value.semantic_hash
      None => ""
    }
    changed.push(
      diff_item("changed", "function", delta.key, old_value, new_value),
    )
  }
  @policy.evaluate({ added, removed, changed, }, parsed)
}

///|
fn severity_weight(severity : String) -> Int32 {
  if severity == "critical" || severity == "error" {
    25
  } else if severity == "high" || severity == "warning" {
    15
  } else if severity == "medium" {
    8
  } else {
    3
  }
}

///|
fn is_blocking_severity(severity : String) -> Bool {
  severity == "critical" || severity == "high" || severity == "error"
}

///|
fn function_node_id(delta : FunctionDelta) -> String {
  match delta.new_function {
    Some(value) => "fn:" + value.start_rva.to_string()
    None =>
      match delta.old_function {
        Some(value) => "fn:" + value.start_rva.to_string()
        None => "fn:unknown"
      }
  }
}

///|
fn api_node_id(api : String) -> String {
  "api:" + api
}

///|
fn capability_node_id(capability : CapabilityFact) -> String {
  "cap:" + capability.id
}

///|
fn policy_node_id(violation : @policy.Violation) -> String {
  "policy:" + violation.rule_id + ":" + violation.key
}

///|
fn node_index(nodes : Array[ImpactNode], id : String) -> Int32 {
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      return i
    }
  }
  -1
}

///|
fn add_node(
  nodes : Array[ImpactNode],
  id : String,
  kind : String,
  label : String,
  severity : String,
  detail : String,
) -> Unit {
  if node_index(nodes, id) >= 0 {
    return
  }
  nodes.push({ id, kind, label, severity, detail, })
}

///|
fn add_edge(
  edges : Array[ImpactEdge],
  from : String,
  to : String,
  kind : String,
  label : String,
) -> Unit {
  for edge in edges {
    if edge.from == from && edge.to == to && edge.kind == kind {
      return
    }
  }
  edges.push({ from, to, kind, label, })
}

///|
fn function_for_api(
  added : Array[FunctionDelta],
  changed : Array[FunctionDelta],
  api : String,
) -> FunctionDelta? {
  for delta in added {
    for name in delta.added_imports {
      if name == api {
        return Some(delta)
      }
    }
  }
  for delta in changed {
    for name in delta.added_imports {
      if name == api {
        return Some(delta)
      }
    }
  }
  None
}

///|
/// Build the complete impact report. `policy` is optional; without it the
/// graph still explains capability deltas and the verdict can be `review`.
pub fn analyze(
  old_data : Bytes,
  new_data : Bytes,
  policy : @policy.Policy?,
) -> ImpactReport {
  let old_functions = functions_of(old_data)
  let new_functions = functions_of(new_data)
  let (added_functions, removed_functions, changed_functions) = function_deltas(
    old_functions, new_functions,
  )
  let (added_apis, removed_apis) = set_delta(
    xref_apis(old_data),
    xref_apis(new_data),
  )
  let (added_capabilities, removed_capabilities) = capability_set_delta(
    capabilities_of(xref_apis(old_data)),
    capabilities_of(xref_apis(new_data)),
  )
  let gate = policy_report(
    old_data, new_data, added_functions, removed_functions, changed_functions, policy,
  )
  let nodes : Array[ImpactNode] = []
  let edges : Array[ImpactEdge] = []
  add_node(
    nodes, "artifact:old", "artifact", "Baseline", "info", "Trusted baseline artifact",
  )
  add_node(
    nodes, "artifact:new", "artifact", "Candidate", "info", "Release candidate",
  )
  add_edge(edges, "artifact:old", "artifact:new", "release", "compared with")
  for delta in added_functions {
    let id = function_node_id(delta)
    match delta.new_function {
      Some(value) =>
        add_node(
          nodes,
          id,
          "function",
          "FN " + value.start_rva.to_string(),
          "medium",
          value.semantic_hash,
        )
      None => ()
    }
    add_edge(edges, "artifact:new", id, "contains", "adds function")
  }
  for delta in changed_functions {
    let id = function_node_id(delta)
    match delta.new_function {
      Some(value) =>
        add_node(
          nodes,
          id,
          "function",
          "FN " + value.start_rva.to_string(),
          "high",
          value.semantic_hash,
        )
      None => ()
    }
    add_edge(edges, "artifact:new", id, "contains", "changes function")
  }
  for api in added_apis {
    let id = api_node_id(api)
    add_node(nodes, id, "api", api, "high", "Newly reached imported API")
    match function_for_api(added_functions, changed_functions, api) {
      Some(delta) =>
        add_edge(edges, function_node_id(delta), id, "calls", "invokes")
      None => add_edge(edges, "artifact:new", id, "contains", "new import")
    }
  }
  for capability in added_capabilities {
    let id = capability_node_id(capability)
    add_node(
      nodes,
      id,
      "capability",
      capability.label,
      capability.severity,
      capability.description,
    )
    for api in added_apis {
      match capability_id(api) {
        Some(found) =>
          if found == capability.id {
            add_edge(edges, api_node_id(api), id, "unlocks", "introduces")
          }
        None => ()
      }
    }
  }
  for violation in gate.violations {
    let id = policy_node_id(violation)
    add_node(
      nodes,
      id,
      "policy",
      violation.rule_id,
      violation.severity,
      violation.message,
    )
    for api in added_apis {
      if contains_text(violation.key, api) {
        add_edge(edges, api_node_id(api), id, "violates", "triggers")
      }
    }
  }
  let paths : Array[ImpactPath] = []
  let covered_capabilities : Array[String] = []
  let mut path_index = 0
  for violation in gate.violations {
    let mut chosen_api = ""
    for api in added_apis {
      if contains_text(violation.key, api) {
        chosen_api = api
        break
      }
    }
    let path_nodes : Array[String] = ["artifact:new"]
    if chosen_api != "" {
      match function_for_api(added_functions, changed_functions, chosen_api) {
        Some(delta) => path_nodes.push(function_node_id(delta))
        None => ()
      }
      path_nodes.push(api_node_id(chosen_api))
      match capability_id(chosen_api) {
        Some(capability_id) =>
          for capability in added_capabilities {
            if capability.id == capability_id {
              path_nodes.push(capability_node_id(capability))
              push_unique(covered_capabilities, capability.id)
              break
            }
          }
        None => ()
      }
    }
    path_nodes.push(policy_node_id(violation))
    paths.push({
      id: "path-" + path_index.to_string(),
      severity: violation.severity,
      title: violation.rule_id + " triggered",
      summary: violation.message +
      (if chosen_api == "" { "." } else { " Evidence: " + chosen_api + "." }),
      nodes: path_nodes,
    })
    path_index = path_index + 1
  }
  for capability in added_capabilities {
    let mut covered = false
    for id in covered_capabilities {
      if id == capability.id {
        covered = true
        break
      }
    }
    if covered {
      continue
    }
    let mut chosen_api = ""
    for api in added_apis {
      match capability_id(api) {
        Some(found) =>
          if found == capability.id && chosen_api == "" {
            chosen_api = api
          }
        None => ()
      }
    }
    if chosen_api == "" {
      continue
    }
    let path_nodes : Array[String] = ["artifact:new"]
    match function_for_api(added_functions, changed_functions, chosen_api) {
      Some(delta) => path_nodes.push(function_node_id(delta))
      None => ()
    }
    path_nodes.push(api_node_id(chosen_api))
    path_nodes.push(capability_node_id(capability))
    paths.push({
      id: "path-" + path_index.to_string(),
      severity: capability.severity,
      title: capability.label + " introduced",
      summary: capability.description + " Evidence: " + chosen_api + ".",
      nodes: path_nodes,
    })
    path_index = path_index + 1
  }
  let mut score = 0
  for capability in added_capabilities {
    score = score + capability.weight
  }
  for violation in gate.violations {
    score = score + severity_weight(violation.severity)
  }
  score = score + changed_functions.length() * 2 + added_functions.length() * 3
  if score > 100 {
    score = 100
  }
  let confidence = if old_functions.coverage < new_functions.coverage {
    old_functions.coverage
  } else {
    new_functions.coverage
  }
  let mut blocking = false
  for capability in added_capabilities {
    if is_blocking_severity(capability.severity) {
      blocking = true
    }
  }
  for violation in gate.violations {
    if is_blocking_severity(violation.severity) {
      blocking = true
    }
  }
  let status = if blocking {
    "block"
  } else if score > 0 || confidence < 70 {
    "review"
  } else {
    "pass"
  }
  let summary = if status == "block" {
    "Release blocked: new high-impact capability or policy violation has byte-level evidence."
  } else if status == "review" {
    "Human review required: changes or coverage gaps prevent a clean pass."
  } else {
    "No blocking capability delta or policy violation was found."
  }
  let old_hash = match @core.record_of_bytes("old", old_data).sha256 {
    Some(value) => value
    None => ""
  }
  let new_hash = match @core.record_of_bytes("new", new_data).sha256 {
    Some(value) => value
    None => ""
  }
  {
    old_hash,
    new_hash,
    old_coverage: old_functions.coverage,
    new_coverage: new_functions.coverage,
    added_functions,
    removed_functions,
    changed_functions,
    added_imports: added_apis,
    removed_imports: removed_apis,
    added_capabilities,
    removed_capabilities,
    nodes,
    edges,
    paths,
    verdict: { status, score, confidence, summary, },
  }
}

///|
fn optional_function_json(value : FunctionFact?) -> Json {
  match value {
    Some(fact) => fact.to_json()
    None => Json::null()
  }
}

///|
fn delta_json(delta : FunctionDelta) -> Json {
  let added : Array[Json] = []
  let removed : Array[Json] = []
  let added_direct : Array[Json] = []
  let removed_direct : Array[Json] = []
  for api in delta.added_imports {
    added.push(Json::string(api))
  }
  for api in delta.removed_imports {
    removed.push(Json::string(api))
  }
  for call in delta.added_direct_calls {
    added_direct.push(Json::string(call))
  }
  for call in delta.removed_direct_calls {
    removed_direct.push(Json::string(call))
  }
  Json::object({
    "change": Json::string(delta.change),
    "key": Json::string(delta.key),
    "old": optional_function_json(delta.old_function),
    "new": optional_function_json(delta.new_function),
    "added_imports": Json::array(added),
    "removed_imports": Json::array(removed),
    "added_direct_calls": Json::array(added_direct),
    "removed_direct_calls": Json::array(removed_direct),
  })
}

///|
fn string_array_json(values : Array[String]) -> Json {
  let out : Array[Json] = []
  for value in values {
    out.push(Json::string(value))
  }
  Json::array(out)
}

///|
fn node_json(node : ImpactNode) -> Json {
  Json::object({
    "id": Json::string(node.id),
    "kind": Json::string(node.kind),
    "label": Json::string(node.label),
    "severity": Json::string(node.severity),
    "detail": Json::string(node.detail),
  })
}

///|
fn edge_json(edge : ImpactEdge) -> Json {
  Json::object({
    "from": Json::string(edge.from),
    "to": Json::string(edge.to),
    "kind": Json::string(edge.kind),
    "label": Json::string(edge.label),
  })
}

///|
fn path_json(path : ImpactPath) -> Json {
  Json::object({
    "id": Json::string(path.id),
    "severity": Json::string(path.severity),
    "title": Json::string(path.title),
    "summary": Json::string(path.summary),
    "nodes": string_array_json(path.nodes),
  })
}

///|
pub fn ImpactReport::to_json(self : ImpactReport) -> String {
  let added_functions : Array[Json] = []
  let removed_functions : Array[Json] = []
  let changed_functions : Array[Json] = []
  let added_capabilities : Array[Json] = []
  let removed_capabilities : Array[Json] = []
  let nodes : Array[Json] = []
  let edges : Array[Json] = []
  let paths : Array[Json] = []
  for delta in self.added_functions {
    added_functions.push(delta_json(delta))
  }
  for delta in self.removed_functions {
    removed_functions.push(delta_json(delta))
  }
  for delta in self.changed_functions {
    changed_functions.push(delta_json(delta))
  }
  for capability in self.added_capabilities {
    added_capabilities.push(capability.to_json())
  }
  for capability in self.removed_capabilities {
    removed_capabilities.push(capability.to_json())
  }
  for node in self.nodes {
    nodes.push(node_json(node))
  }
  for edge in self.edges {
    edges.push(edge_json(edge))
  }
  for path in self.paths {
    paths.push(path_json(path))
  }
  Json::object({
    "protocol": Json::string("moonforge-impact-v1"),
    "old_hash": Json::string(self.old_hash),
    "new_hash": Json::string(self.new_hash),
    "coverage": Json::object({
      "old": Json::number(self.old_coverage.to_double()),
      "new": Json::number(self.new_coverage.to_double()),
    }),
    "functions": Json::object({
      "added": Json::array(added_functions),
      "removed": Json::array(removed_functions),
      "changed": Json::array(changed_functions),
    }),
    "imports": Json::object({
      "added": string_array_json(self.added_imports),
      "removed": string_array_json(self.removed_imports),
    }),
    "capabilities": Json::object({
      "added": Json::array(added_capabilities),
      "removed": Json::array(removed_capabilities),
    }),
    "graph": Json::object({
      "nodes": Json::array(nodes),
      "edges": Json::array(edges),
    }),
    "paths": Json::array(paths),
    "verdict": Json::object({
      "status": Json::string(self.verdict.status),
      "score": Json::number(self.verdict.score.to_double()),
      "confidence": Json::number(self.verdict.confidence.to_double()),
      "summary": Json::string(self.verdict.summary),
    }),
  }).stringify()
}
