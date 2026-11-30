#!/usr/bin/env bash
# Build the moonforge wasm workbench and stage it next to web/index.html.
#
# The MoonBit wasm backend emits only the module; the host glue lives in
# web/runtime.mjs and is shared with the node acceptance test, so the page and
# CI exercise the same code path.
#
# Usage:  bash web/build.sh
# Serve:  cd web && python -m http.server 8080   ->  http://localhost:8080/
# Test:   node test/web_node_check.mjs
set -euo pipefail
cd "$(dirname "$0")/.."

moon build --target wasm --release src/web

wasm=_build/wasm/release/build/src/web/web.wasm
cp "$wasm" web/main.wasm

# Keep the redistribution notices adjacent to the artifact reviewers download.
cp LICENSE web/LICENSE-APACHE-2.0.txt
cp NOTICE web/NOTICE
cp THIRD_PARTY_NOTICES.md web/THIRD_PARTY_NOTICES.md

node scripts/check_third_party.mjs
echo "staged web/main.wasm ($(wc -c < web/main.wasm) bytes) with license notices"