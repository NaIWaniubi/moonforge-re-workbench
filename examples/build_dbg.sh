#!/usr/bin/env bash
# Rebuild the original PE fixtures used by tests and the browser demo.
# Requires the MSYS2/MinGW-w64 cross compiler. No C runtime or third-party
# implementation is linked into the outputs; only KERNEL32 import stubs are used.
set -euo pipefail
cd "$(dirname "$0")/.."

cc="${CC:-x86_64-w64-mingw32-gcc}"
export SOURCE_DATE_EPOCH=0
common=(
  -O2 -nostdlib -fno-ident -s
  -Wl,--no-insert-timestamp
  -Wl,--entry=mainCRTStartup
  -Wl,--subsystem,console
)
"$cc" "${common[@]}" examples/dbg.c -o examples/dbg.exe -lkernel32
"$cc" "${common[@]}" -DMOONFORGE_V2 examples/dbg.c -o examples/dbg_v2.exe -lkernel32

cp examples/dbg.exe web/demo/dbg.exe
cp examples/dbg_v2.exe web/demo/dbg_v2.exe
sha256sum examples/dbg.exe examples/dbg_v2.exe web/demo/dbg.exe web/demo/dbg_v2.exe
