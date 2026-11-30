#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
git -C "$ROOT" archive HEAD | tar -x -C "$TMP"
cd "$TMP"
moon update
moon check --deny-warn
moon test -j 1
moon build --target native cmd/main
moon build --target native cmd/bundle
moon build --target native cmd/wasmcheck
moon build --target native cmd/diff
moon build --target native cmd/gate
moon build --target native cmd/impact
moon build --target wasm --release src/web
bash web/build.sh
node scripts/check_third_party.mjs --strict-hash
node test/web_node_check.mjs
node test/graph_layout_check.mjs
node test/impact_cli.mjs
node bench/run_impact_bench.mjs 100
echo "CLEAN CLONE PASS"
