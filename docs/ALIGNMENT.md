# Function alignment and capability delta boundaries

MoonForge separates three questions that must not be conflated:

1. **API delta** — which imported APIs are newly reached or no longer reached.
2. **Function delta** — which functions were added, removed, or changed.
3. **Capability delta** — which capability classes are present in the candidate but absent from the baseline, or vice versa.

An added API is not automatically an added capability.

## Function identity

`FunctionFact.semantic_hash` is computed from normalized instruction tokens. The normalization rules are:

- imported calls use `call:import:<API name>`, so IAT address changes do not create false changes;
- direct calls use `call:direct:rel:<target-rva - call-rva>`, which is invariant to image rebasing and preserves the actual static transfer target;
- indirect calls remain `call:indirect` because their target is not statically known;
- other instructions keep mnemonic and normalized operand shape.

The relative displacement is deliberately conservative. If a layout change moves the target by a different amount than the caller, the function is reported as changed even when the logical callee may be the same. MoonForge does not invent a stable function identity it cannot prove.

## Alignment algorithm

`function_deltas` performs deterministic one-to-one matching:

1. exact semantic identity among unmatched baseline functions;
2. same-RVA fallback among unmatched baseline functions;
3. anything unmatched is an explicit addition or removal.

There is no fuzzy matching. Duplicate semantic hashes are not allowed to consume the same baseline function more than once. A same-RVA fallback is reported as `changed`, not as proof of semantic equivalence.

### Direct-call target change

If a function keeps the same RVA and instruction shape but changes a non-import direct call from target A to target B, the relative displacement changes and the function is reported as `changed`. The JSON delta includes `added_direct_calls` and `removed_direct_calls` entries in the form `<call-rva>->rel:<displacement>`.

### Moved but unchanged function

If a function and its direct target move by the same displacement, the relative call displacement is unchanged. The semantic hash therefore remains stable and the function is aligned as unchanged.

### Layout-sensitive direct call

If the target moves by a different displacement than the caller, the relative displacement changes and MoonForge reports a conservative `changed` result. This boundary is explicit and testable; it prevents silent false negatives at the cost of possible layout-only false positives.

## Capability delta

Capability delta is computed as a set difference over capability IDs:

```text
old_capabilities = capabilities_of(baseline_reached_apis)
new_capabilities = capabilities_of(candidate_reached_apis)
added_capabilities   = new_capabilities - old_capabilities
removed_capabilities = old_capabilities - new_capabilities
```

Examples:

| Baseline reached APIs | Candidate reached APIs | API delta | Capability delta |
|---|---|---|---|
| `VirtualAllocEx` | `VirtualAllocEx`, `CreateRemoteThread` | `CreateRemoteThread` added | none; `process-injection` already existed |
| `VirtualAllocEx`, `WriteProcessMemory` | `WriteProcessMemory` | `VirtualAllocEx` removed | none; `process-injection` still exists |
| `HeapAlloc` | `HeapAlloc`, `CreateProcessW` | `CreateProcessW` added | `process-spawn` added |

Policy rules still evaluate API and function deltas directly. A policy may block a newly reached API even when its capability class already existed; that is a policy decision, not a capability-set change.

## Non-goals

- Semantic hashes are not a general proof of semantic equivalence for arbitrary compiler output.
- Indirect-call target changes are not inferred.
- Linear disassembly can be confused by interleaved data; refused bytes remain visible.
- Capability rules are a small explainable classifier, not an exhaustive malware taxonomy.
