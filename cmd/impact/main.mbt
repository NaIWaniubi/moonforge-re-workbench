// impact CLI: moonforge-impact <old.exe> <new.exe> [--policy policy.json]

///|
fn fail_json(message : String) -> Unit {
  println("{\"error\":" + Json::string(message).stringify() + "}")
  @sys.exit(2)
}

///|
fn main {
  let argv = @env.args()
  if argv.length() < 3 {
    fail_json(
      "usage: moonforge-impact <old.exe> <new.exe> [--policy policy.json]",
    )
  }
  let mut policy_text = ""
  let mut i = 3
  while i < argv.length() {
    if argv[i] == "--policy" && i + 1 < argv.length() {
      policy_text = @fs.read_file_to_string(argv[i + 1]) catch {
        @fs.IOError(message) => {
          fail_json("impact: cannot read policy: " + message)
          ""
        }
      }
      i = i + 2
    } else {
      fail_json("impact: unexpected argument " + argv[i])
    }
  }
  let old_data = @fs.read_file_to_bytes(argv[1]) catch {
    @fs.IOError(message) => {
      fail_json("impact: cannot read old artifact: " + message)
      Bytes::from_array([])
    }
  }
  let new_data = @fs.read_file_to_bytes(argv[2]) catch {
    @fs.IOError(message) => {
      fail_json("impact: cannot read new artifact: " + message)
      Bytes::from_array([])
    }
  }
  let policy = if policy_text.length() == 0 {
    None
  } else {
    match @policy.parse_policy(policy_text) {
      Ok(value) => Some(value)
      Err(error) => {
        fail_json("impact: invalid policy: " + error)
        None
      }
    }
  }
  let report = @impact_lib.analyze(old_data, new_data, policy)
  println(report.to_json())
  if report.verdict.status == "block" {
    @sys.exit(1)
  }
}
