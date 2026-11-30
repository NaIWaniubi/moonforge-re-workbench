# Third-party notices

MoonForge RE Workbench is licensed under Apache-2.0. The complete license is in [`LICENSE`](LICENSE); the required attribution notice is in [`NOTICE`](NOTICE).

## Bundled dependencies

The browser artifact `web/main.wasm` is built from the dependency versions pinned in [`moon.mod`](moon.mod).

| Component | Version | Source | License | Distributed notice |
|---|---:|---|---|---|
| MoonForge RE Workbench | 0.3.0 | https://github.com/NaIWaniubi/moonforge-re-workbench | Apache-2.0 | [`NOTICE`](NOTICE) |
| `NaIWaniubi/moonbin` | 0.6.0 | https://github.com/NaIWaniubi/moonbin/tree/v0.6.0 | Apache-2.0 | No upstream `NOTICE` file at the pinned release |
| `Rz-coder8848/moonpe` | 0.8.1 | https://github.com/Rz-coder8848/moonpe | Apache-2.0 | No upstream `NOTICE` file at the pinned release |
| `NaIWaniubi/moonseek` | 0.17.5 | https://github.com/NaIWaniubi/moonseek/tree/v0.17.5 | Apache-2.0 | No upstream `NOTICE` file at the pinned release |
| `Han-Wentao/moonplist` | 0.1.1 | https://github.com/Han-Wentao/moonplist/tree/v0.1.1 | Apache-2.0 | Upstream `NOTICE` reproduced in [`NOTICE`](NOTICE) |
| `clbbbb/moonbit-wasm-inspect` | 0.1.0 | https://github.com/clbbbb/moonbit-wasm-inspect | Apache-2.0 | No upstream `NOTICE` file at the pinned release |
| `moonbitlang/x` | 0.5.6 | https://github.com/moonbitlang/x/tree/v0.5.6 | Apache-2.0 | No upstream `NOTICE` file at the pinned release |

`moonplist` 0.1.1 is pinned to source commit `767d7f3701ddefdcb0817b8eb1f4877fb9ddbb26` (tag `v0.1.1`). Its complete Apache-2.0 license text is covered by [`LICENSE`](LICENSE), and its upstream `NOTICE` is reproduced verbatim in [`NOTICE`](NOTICE).

## Browser artifact

`web/main.wasm` is distributed together with:

- `web/LICENSE-APACHE-2.0.txt` — complete Apache-2.0 text;
- `web/NOTICE` — MoonForge and MoonPlist attribution;
- `web/THIRD_PARTY_NOTICES.md` — this dependency and notice map.

`web/build.sh` refreshes all three files on every build, and `node scripts/check_third_party.mjs` fails if any required file is missing or if the browser copies differ from the root copies.

Verified `web/main.wasm` SHA-256:

```text
6d200278d14caf71479477e9418131db3f531035ec8e4e79ebf288dd1284499e  web/main.wasm
```

## Test fixtures

The delivery tree does **not** distribute Microsoft Notepad or any other Microsoft executable. `examples/notepad.exe` was removed from the delivery tree. Because deleting a file does not erase Git history, the final submission must use a new single-commit repository (or equivalent history rewrite); the legacy repository history is not the submission artifact.

The only executable fixtures are `examples/dbg.exe`, `examples/dbg_v2.exe`, and their identical browser copies under `web/demo/`. They are builds of the original source [`examples/dbg.c`](examples/dbg.c), produced by [`examples/build_dbg.sh`](examples/build_dbg.sh). The fixtures are linked with `-nostdlib`; they contain no MinGW C runtime or third-party implementation source. They import only Windows `KERNEL32` APIs at runtime.

Committed fixture SHA-256:

```text
74ffc6fbc33631dd10f6642c6ab37713b542e708c75aa3842eec211fa7a856e4  examples/dbg.exe
74ffc6fbc33631dd10f6642c6ab37713b542e708c75aa3842eec211fa7a856e4  web/demo/dbg.exe
dcbeb98b316a57ab4ea68a8aa2378074b7f86537c955520ece8c824b57122f8  examples/dbg_v2.exe
dcbeb98b316a57ab4ea68a8aa2378074b7f86537c955520ece8c824b57122f8  web/demo/dbg_v2.exe
```

## Submission format

The competition proposal is [`PROPOSAL.md`](PROPOSAL.md). `submission/PROPOSAL.pdf` is a local preview only and is not an upload deliverable.
