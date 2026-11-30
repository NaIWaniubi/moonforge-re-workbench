// capabilities: transparent API-to-capability mapping. This is deliberately a
// small explainable ruleset, not a threat-intelligence black box.

///|
pub(all) struct CapabilityFact {
  id : String
  label : String
  severity : String
  weight : Int32
  description : String
} derive(Eq, Debug)

///|
fn lower_ascii(text : String) -> String {
  let out : Array[Char] = []
  for c in text {
    let v = c.to_int()
    if v >= 65 && v <= 90 {
      out.push((v + 32).unsafe_to_char())
    } else {
      out.push(c)
    }
  }
  String::from_array(out)
}

///|
fn api_name(api : String) -> String {
  let mut bang = -1
  let mut i = 0
  while i < api.length() {
    if api[i].to_int() == 33 {
      bang = i
      break
    }
    i = i + 1
  }
  if bang >= 0 {
    api[bang + 1:api.length()].to_owned() |> lower_ascii
  } else {
    lower_ascii(api)
  }
}

///|
fn contains(text : String, needle : String) -> Bool {
  if needle.length() == 0 || needle.length() > text.length() {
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
pub fn capability_id(api : String) -> String? {
  let name = api_name(api)
  if contains(name, "createremotethread") ||
    contains(name, "virtualallocex") ||
    contains(name, "writeprocessmemory") ||
    contains(name, "queueuserapc") ||
    contains(name, "ntcreatethreadex") {
    return Some("process-injection")
  }
  if contains(name, "createprocess") ||
    contains(name, "shellexecute") ||
    contains(name, "winexec") {
    return Some("process-spawn")
  }
  if contains(name, "regsetvalue") ||
    contains(name, "createservice") ||
    contains(name, "startservice") {
    return Some("persistence")
  }
  if contains(name, "credread") ||
    contains(name, "lsass") ||
    contains(name, "samlib") {
    return Some("credential-access")
  }
  if contains(name, "socket") ||
    contains(name, "connect") ||
    contains(name, "winhttp") ||
    contains(name, "internetopen") ||
    contains(name, "send") ||
    contains(name, "recv") {
    return Some("network")
  }
  if contains(name, "bcrypt") || contains(name, "crypt") {
    return Some("cryptography")
  }
  if contains(name, "createfile") ||
    contains(name, "writefile") ||
    contains(name, "deletefile") ||
    contains(name, "movefile") {
    return Some("filesystem")
  }
  if contains(name, "virtualprotect") ||
    contains(name, "virtualalloc") ||
    contains(name, "heapalloc") {
    return Some("memory-control")
  }
  None
}

///|
fn metadata(id : String) -> CapabilityFact {
  match id {
    "process-injection" =>
      {
        id,
        label: "Process injection",
        severity: "critical",
        weight: 45,
        description: "Can write into or execute code in another process.",
      }
    "process-spawn" =>
      {
        id,
        label: "Process spawning",
        severity: "high",
        weight: 30,
        description: "Can launch additional processes or scripts.",
      }
    "persistence" =>
      {
        id,
        label: "Persistence",
        severity: "high",
        weight: 30,
        description: "Can modify registry or service state.",
      }
    "credential-access" =>
      {
        id,
        label: "Credential access",
        severity: "critical",
        weight: 45,
        description: "Can read credential material or interact with LSASS/SAM.",
      }
    "network" =>
      {
        id,
        label: "Network communication",
        severity: "high",
        weight: 30,
        description: "Can open sockets or perform HTTP/network operations.",
      }
    "cryptography" =>
      {
        id,
        label: "Cryptography",
        severity: "medium",
        weight: 15,
        description: "Can invoke operating-system cryptographic primitives.",
      }
    "filesystem" =>
      {
        id,
        label: "Filesystem mutation",
        severity: "medium",
        weight: 15,
        description: "Can create, write, delete, or move files.",
      }
    _ =>
      {
        id,
        label: "Memory control",
        severity: "low",
        weight: 5,
        description: "Can allocate or change memory protection.",
      }
  }
}

///|
/// Map APIs to unique capability facts. Output is sorted by capability id.
pub fn capabilities_of(apis : Array[String]) -> Array[CapabilityFact] {
  let ids : Array[String] = []
  for api in apis {
    match capability_id(api) {
      Some(id) => {
        let mut seen = false
        for existing in ids {
          if existing == id {
            seen = true
            break
          }
        }
        if !seen {
          ids.push(id)
        }
      }
      None => ()
    }
  }
  ids.sort_by(fn(a, b) { a.compare(b) })
  let out : Array[CapabilityFact] = []
  for id in ids {
    out.push(metadata(id))
  }
  out
}

///|
pub fn CapabilityFact::to_json(self : CapabilityFact) -> Json {
  Json::object({
    "id": Json::string(self.id),
    "label": Json::string(self.label),
    "severity": Json::string(self.severity),
    "weight": Json::number(self.weight.to_double()),
    "description": Json::string(self.description),
  })
}
