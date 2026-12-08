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
    direct_calls: [],
    boundary_source: "pdata",
  }
}

///|
fn fact_direct(
  start : Int64,
  semantic : String,
  label : String,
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
    imports: [],
    direct_calls: [
      {
        call_rva: start + 5L,
        target_rva: start + 0x1000L,
        target_label: label,
      },
    ],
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
test "function deltas surface direct call target changes" {
  let old : PeFunctionReport = {
    functions: [fact_direct(0x1000L, "old", "rel:4091")],
    pdata_functions: 1,
    fallback_functions: 0,
    refused_bytes: 0,
    coverage: 95,
  }
  let new : PeFunctionReport = {
    functions: [fact_direct(0x1000L, "new", "rel:8191")],
    pdata_functions: 1,
    fallback_functions: 0,
    refused_bytes: 0,
    coverage: 95,
  }
  let (added, removed, changed) = function_deltas(old, new)
  assert_eq(added.length(), 0)
  assert_eq(removed.length(), 0)
  assert_eq(changed.length(), 1)
  assert_eq(changed[0].added_direct_calls[0], "4101->rel:8191")
  assert_eq(changed[0].removed_direct_calls[0], "4101->rel:4091")
}

///|
test "set delta is sorted and unique" {
  let (added, removed) = set_delta(["b", "a"], ["c", "b", "c"])
  assert_eq(added.length(), 1)
  assert_eq(added[0], "c")
  assert_eq(removed.length(), 1)
  assert_eq(removed[0], "a")
}

///|
test "capability delta compares capability sets instead of added APIs" {
  let old = capabilities_of(["VirtualAllocEx", "WriteProcessMemory"])
  let new = capabilities_of(["WriteProcessMemory"])
  let (added, removed) = capability_set_delta(old, new)
  assert_eq(added.length(), 0)
  assert_eq(removed.length(), 0)

  let spawned = capabilities_of(["WriteProcessMemory", "CreateProcessW"])
  let (added, removed) = capability_set_delta(new, spawned)
  assert_eq(added.length(), 1)
  assert_eq(added[0].id, "process-spawn")
  assert_eq(removed.length(), 0)

  let injection = capabilities_of(["VirtualAllocEx"])
  let (added, removed) = capability_set_delta([], [injection[0], injection[0]])
  assert_eq(added.length(), 1)
  assert_eq(added[0].id, "process-injection")
  assert_eq(removed.length(), 0)
  let (added, removed) = capability_set_delta([injection[0], injection[0]], [])
  assert_eq(added.length(), 0)
  assert_eq(removed.length(), 1)
  assert_eq(removed[0].id, "process-injection")
}

///|
fn call_bytes(target : Int64, call_rva : Int64) -> Bytes {
  let rel = (target - (call_rva + 5L)).to_int()
  Bytes::from_array([
    (0xE8).to_byte(),
    (rel & 0xFF).to_byte(),
    ((rel >> 8) & 0xFF).to_byte(),
    ((rel >> 16) & 0xFF).to_byte(),
    ((rel >> 24) & 0xFF).to_byte(),
  ])
}

///|
test "direct call target changes semantic identity" {
  let code_a = call_bytes(0x2000L, 0x1000L)
  let code_b = call_bytes(0x3000L, 0x1000L)
  let a = semantic_facts(code_a, 0x1000L, [])
  let b = semantic_facts(code_b, 0x1000L, [])
  assert_true(a.0 != b.0)
  assert_eq(a.3[0].target_label, "rel:4096")
  assert_eq(b.3[0].target_label, "rel:8192")
}

///|
test "moved direct call keeps identity when relative displacement is unchanged" {
  let old_code = call_bytes(0x2000L, 0x1000L)
  let new_code = call_bytes(0x5000L, 0x4000L)
  let old = semantic_facts(old_code, 0x1000L, [])
  let new = semantic_facts(new_code, 0x4000L, [])
  assert_eq(old.0, new.0)
  assert_eq(old.3[0].target_label, "rel:4096")
  assert_eq(new.3[0].target_label, "rel:4096")
}

///|
test "direct call layout shifts are conservative changes" {
  let old_code = call_bytes(0x2000L, 0x1000L)
  let new_code = call_bytes(0x2800L, 0x1000L)
  let old = semantic_facts(old_code, 0x1000L, [])
  let new = semantic_facts(new_code, 0x1000L, [])
  assert_true(old.0 != new.0)
  assert_eq(old.3[0].target_label, "rel:4096")
  assert_eq(new.3[0].target_label, "rel:6144")
}

///|
test "duplicate semantic hashes are matched one-to-one" {
  let old : PeFunctionReport = {
    functions: [fact(0x1000L, "same", []), fact(0x2000L, "same", [])],
    pdata_functions: 2,
    fallback_functions: 0,
    refused_bytes: 0,
    coverage: 95,
  }
  let new : PeFunctionReport = {
    functions: [fact(0x1000L, "same", [])],
    pdata_functions: 1,
    fallback_functions: 0,
    refused_bytes: 0,
    coverage: 95,
  }
  let (added, removed, changed) = function_deltas(old, new)
  assert_eq(added.length(), 0)
  assert_eq(removed.length(), 1)
  assert_eq(changed.length(), 0)
}
