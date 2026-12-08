// pe_functions: recover function boundaries from PE32/PE32+ metadata and
// compute deterministic byte/semantic identities. `.pdata` is authoritative
// when present; the entry point is an explicitly labelled fallback otherwise.

///|
pub(all) struct DirectCallFact {
  call_rva : Int64
  target_rva : Int64
  target_label : String
} derive(Eq, Debug)

///|
pub(all) struct FunctionFact {
  start_rva : Int64
  end_rva : Int64
  section : String
  file_offset : Int64
  size : Int64
  byte_hash : String
  semantic_hash : String
  instruction_count : Int32
  imports : Array[String]
  direct_calls : Array[DirectCallFact]
  boundary_source : String
} derive(Eq, Debug)

///|
pub(all) struct PeFunctionReport {
  functions : Array[FunctionFact]
  pdata_functions : Int32
  fallback_functions : Int32
  refused_bytes : Int32
  coverage : Int32
} derive(Debug)

///|
struct RawFunction {
  start : Int64
  end : Int64
  source : String
} derive(Debug)

///|
fn u16(data : Bytes, at : Int32) -> Int32 {
  if at < 0 || at + 1 >= data.length() {
    return -1
  }
  data[at].to_int() | (data[at + 1].to_int() << 8)
}

///|
fn u32(data : Bytes, at : Int32) -> Int64 {
  if at < 0 || at + 3 >= data.length() {
    return -1L
  }
  data[at].to_int().to_int64() |
  (data[at + 1].to_int().to_int64() << 8) |
  (data[at + 2].to_int().to_int64() << 16) |
  (data[at + 3].to_int().to_int64() << 24)
}

///|
struct SectionView {
  vaddr : Int64
  offset : Int64
  size : Int64
  name : String
  flags : String
} derive(Debug)

///|
fn section_views(pe : @pe.Pe) -> Array[SectionView] {
  let out : Array[SectionView] = []
  for sec in pe.sections {
    out.push({
      vaddr: sec.vaddr,
      offset: sec.offset,
      size: sec.size,
      name: sec.name,
      flags: sec.flags,
    })
  }
  out
}

///|
fn rva_to_off(sections : Array[SectionView], rva : Int64) -> Int64 {
  for sec in sections {
    if rva >= sec.vaddr && rva < sec.vaddr + sec.size {
      return sec.offset + (rva - sec.vaddr)
    }
  }
  -1L
}

///|
fn section_of(sections : Array[SectionView], rva : Int64) -> SectionView? {
  for sec in sections {
    if rva >= sec.vaddr && rva < sec.vaddr + sec.size {
      return Some(sec)
    }
  }
  None
}

///|
fn bytes_slice(data : Bytes, offset : Int64, size : Int64) -> Bytes? {
  if offset < 0L || size < 0L {
    return None
  }
  let start = offset.to_int()
  let len = size.to_int()
  if start < 0 || len < 0 || start + len > data.length() {
    return None
  }
  Some(Bytes::makei(len, fn(i) { data[start + i] }))
}

///|
fn hex_of(bytes : FixedArray[Byte]) -> String {
  let out : Array[Char] = []
  for i = 0; i < bytes.length(); i = i + 1 {
    let b = bytes[i].to_int() & 0xFF
    out.push(hex_nibble(b >> 4))
    out.push(hex_nibble(b & 0xF))
  }
  String::from_array(out)
}

///|
fn hex_nibble(value : Int32) -> Char {
  if value < 10 {
    (48 + value).unsafe_to_char()
  } else {
    (97 + value - 10).unsafe_to_char()
  }
}

///|
fn ascii_bytes(text : String) -> Bytes {
  let out : Array[Byte] = []
  for c in text {
    out.push(c.to_int().to_byte())
  }
  Bytes::from_array(out)
}

///|
fn sha_ascii(text : String) -> String {
  hex_of(@crypto.sha256(ascii_bytes(text)))
}

///|
fn slot_api(slots : Array[(Int64, String)], rva : Int64) -> String? {
  let mut lo = 0
  let mut hi = slots.length() - 1
  while lo <= hi {
    let mid = (lo + hi) / 2
    let slot = slots[mid]
    if slot.0 == rva {
      return Some(slot.1)
    } else if slot.0 < rva {
      lo = mid + 1
    } else {
      hi = mid - 1
    }
  }
  None
}

///|
fn normalize_operand(text : String) -> String {
  if text.length() == 0 {
    return ""
  }
  if text.has_prefix("0x") {
    return "imm"
  }
  if index_of(text, "rip") >= 0 {
    return "rip"
  }
  text
}

///|
fn index_of(text : String, needle : String) -> Int32 {
  if needle.length() == 0 {
    return 0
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
      return i
    }
    i = i + 1
  }
  -1
}

///|
pub fn semantic_facts(
  code : Bytes,
  start_rva : Int64,
  slots : Array[(Int64, String)],
) -> (String, Int32, Array[String], Array[DirectCallFact], Int32) {
  let insns = @disasm.disassemble(code, start_rva, code.length() + 1)
  let tokens : Array[String] = []
  let imports : Array[String] = []
  let direct_calls : Array[DirectCallFact] = []
  let mut refused = 0
  for ins in insns {
    if ins.mnemonic == ".byte" {
      refused = refused + ins.len
      tokens.push("refuse:" + ins.len.to_string())
      continue
    }
    if ins.mnemonic == "call" {
      let end = ins.addr + ins.len.to_int64()
      match @xref.call_target(ins.op_str, end) {
        Some(target) =>
          match slot_api(slots, target) {
            Some(api) => {
              tokens.push("call:import:" + api)
              let mut seen = false
              for name in imports {
                if name == api {
                  seen = true
                  break
                }
              }
              if !seen {
                imports.push(api)
              }
            }
            None => {
              let label = "rel:" + (target - ins.addr).to_string()
              tokens.push("call:direct:" + label)
              direct_calls.push({
                call_rva: ins.addr,
                target_rva: target,
                target_label: label,
              })
            }
          }
        None => tokens.push("call:indirect")
      }
    } else {
      tokens.push(ins.mnemonic + ":" + normalize_operand(ins.op_str))
    }
  }
  imports.sort_by(fn(a, b) { a.compare(b) })
  (sha_ascii(tokens.join("|")), insns.length(), imports, direct_calls, refused)
}

///|
fn raw_functions(
  data : Bytes,
  pe : @pe.Pe,
) -> (Array[RawFunction], Int32, Int32) {
  let sections = section_views(pe)
  let pe_off = u32(data, 0x3C)
  if pe_off < 0L {
    return ([], 0, 1)
  }
  let opt = (pe_off + 24L).to_int()
  let magic = u16(data, opt)
  let is64 = magic == 0x20B
  if !is64 && magic != 0x10B {
    return ([], 0, 1)
  }
  let dd = opt + (if is64 { 112 } else { 96 })
  let pdata_rva = u32(data, dd + 3 * 8)
  let pdata_size = u32(data, dd + 3 * 8 + 4)
  let out : Array[RawFunction] = []
  if pdata_rva > 0L && pdata_size >= 12L {
    let base = rva_to_off(sections, pdata_rva)
    if base >= 0L {
      let mut count = pdata_size / 12L
      if count > 65536L {
        count = 65536L
      }
      let mut i = 0L
      while i < count {
        let at = (base + i * 12L).to_int()
        let begin = u32(data, at)
        let end = u32(data, at + 4)
        if begin >= 0L && end > begin && end - begin <= 16_777_216L {
          out.push({ start: begin, end, source: "pdata", })
        }
        i = i + 1
      }
    }
  }
  if out.length() > 0 {
    out.sort_by(fn(a, b) { a.start.compare(b.start) })
    return (out, out.length(), 0)
  }
  let entry = u32(data, opt + 16)
  match section_of(sections, entry) {
    Some(sec) =>
      (
        [
          {
            start: entry,
            end: sec.vaddr + sec.size,
            source: "entrypoint-fallback",
          },
        ],
        0,
        1,
      )
    None => ([], 0, 1)
  }
}

///|
/// Recover function facts for one PE. Malformed or truncated inputs return an
/// empty report with zero coverage instead of fabricating function identities.
pub fn functions_of(data : Bytes) -> PeFunctionReport {
  let pe = match @pe.parse(data) {
    Ok(value) => value
    Err(_) =>
      return {
        functions: [],
        pdata_functions: 0,
        fallback_functions: 0,
        refused_bytes: 0,
        coverage: 0,
      }
  }
  let (raw, pdata_count, fallback_count) = raw_functions(data, pe)
  let sections = section_views(pe)
  let slots = @peinfo.import_slots(data)
  let functions : Array[FunctionFact] = []
  let mut refused_total = 0
  for item in raw {
    let sec = match section_of(sections, item.start) {
      Some(value) => value
      None => continue
    }
    let offset = rva_to_off(sections, item.start)
    let size = item.end - item.start
    let code = match bytes_slice(data, offset, size) {
      Some(value) => value
      None => continue
    }
    let (semantic_hash, instruction_count, imports, direct_calls, refused) = semantic_facts(
      code,
      item.start,
      slots,
    )
    refused_total = refused_total + refused
    functions.push({
      start_rva: item.start,
      end_rva: item.end,
      section: sec.name,
      file_offset: offset,
      size,
      byte_hash: hex_of(@crypto.sha256(code)),
      semantic_hash,
      instruction_count,
      imports,
      direct_calls,
      boundary_source: item.source,
    })
  }
  let coverage = if pdata_count > 0 {
    95
  } else if fallback_count > 0 && functions.length() > 0 {
    55
  } else {
    0
  }
  {
    functions,
    pdata_functions: pdata_count,
    fallback_functions: fallback_count,
    refused_bytes: refused_total,
    coverage,
  }
}

///|
fn direct_call_json(call : DirectCallFact) -> Json {
  Json::object({
    "call_rva": Json::number(call.call_rva.to_double()),
    "target_rva": Json::number(call.target_rva.to_double()),
    "target_label": Json::string(call.target_label),
  })
}

///|
pub fn FunctionFact::to_json(self : FunctionFact) -> Json {
  let imports : Array[Json] = []
  for name in self.imports {
    imports.push(Json::string(name))
  }
  let direct_calls : Array[Json] = []
  for call in self.direct_calls {
    direct_calls.push(direct_call_json(call))
  }
  Json::object({
    "start_rva": Json::number(self.start_rva.to_double()),
    "end_rva": Json::number(self.end_rva.to_double()),
    "section": Json::string(self.section),
    "file_offset": Json::number(self.file_offset.to_double()),
    "size": Json::number(self.size.to_double()),
    "byte_hash": Json::string(self.byte_hash),
    "semantic_hash": Json::string(self.semantic_hash),
    "instruction_count": Json::number(self.instruction_count.to_double()),
    "imports": Json::array(imports),
    "direct_calls": Json::array(direct_calls),
    "boundary_source": Json::string(self.boundary_source),
  })
}

///|
pub fn PeFunctionReport::to_json(self : PeFunctionReport) -> String {
  let items : Array[Json] = []
  for fact in self.functions {
    items.push(fact.to_json())
  }
  Json::object({
    "functions": Json::array(items),
    "coverage": Json::object({
      "pdata_functions": Json::number(self.pdata_functions.to_double()),
      "fallback_functions": Json::number(self.fallback_functions.to_double()),
      "refused_bytes": Json::number(self.refused_bytes.to_double()),
      "score": Json::number(self.coverage.to_double()),
    }),
  }).stringify()
}
