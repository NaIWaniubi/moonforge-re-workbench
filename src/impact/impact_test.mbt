///|
fn fact(
  start : Int64,
  semantic : String,
  imports : Array[String],
) -> FunctionFact {
  {
    start_rva: start,
    end_rva: start + 16L,
    section: ".text",
    file_offset: start,
    size: 16L,
    byte_hash: semantic + "-bytes",
    semantic_hash: semantic,
    instruction_count: 4,
    imports,
    boundary_source: "pdata",
  }
}

///|
test "capabilities map APIs to explainable facts" {
  let caps = capabilities_of([
    "CreateRemoteThread", "VirtualAllocEx", "HeapAlloc",
  ])
  assert_eq(caps.length(), 2)
  assert_eq(caps[0].id, "memory-control")
  assert_eq(caps[1].id, "process-injection")
  assert_eq(caps[1].severity, "critical")
}

///|
test "function deltas match semantic identity before RVA" {
  let old : PeFunctionReport = {
    functions: [fact(0x1000L, "same", ["Sleep"]), fact(0x2000L, "old", [])],
    pdata_functions: 2,
    fallback_functions: 0,
    refused_bytes: 0,
    coverage: 95,
  }
  let new : PeFunctionReport = {
    functions: [
      fact(0x1000L, "same", ["Sleep"]),
      fact(0x2000L, "new", ["CreateRemoteThread"]),
      fact(0x3000L, "added", []),
    ],
    pdata_functions: 3,
    fallback_functions: 0,
    refused_bytes: 0,
    coverage: 95,
  }
  let (added, removed, changed) = function_deltas(old, new)
  assert_eq(added.length(), 1)
  assert_eq(removed.length(), 0)
  assert_eq(changed.length(), 1)
  assert_eq(changed[0].added_imports.length(), 1)
  assert_eq(changed[0].added_imports[0], "CreateRemoteThread")
}

///|
test "set delta is sorted and unique" {
  let (added, removed) = set_delta(["b", "a"], ["c", "b", "c"])
  assert_eq(added.length(), 1)
  assert_eq(added[0], "c")
  assert_eq(removed.length(), 1)
  assert_eq(removed[0], "a")
}
