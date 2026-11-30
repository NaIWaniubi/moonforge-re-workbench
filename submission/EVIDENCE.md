# MoonForge 0.3.0 验收证据

## 本地命令

```bash
moon fmt --check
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
node test/cli_contract.mjs
node scripts/mutation_check.mjs 10000
node scripts/cross_check.mjs
node bench/run_bench.mjs 1000
node bench/run_impact_bench.mjs 100
bash scripts/clean_clone_check.sh
```

## 关键数字

- MoonBit 单测：57/57
- WASM 工作台 + 影响图断言：34/34
- 图布局断言：7/7
- Impact CLI 契约：8/8
- 变异 harness：10,000 inputs，0 failures
- 原创 `dbg.exe` xref v2：5 decoded calls / 2 attributed sites / 2 APIs / 3 unresolved direct
- 影响图 Demo：1 added function / 1 changed function / 3 new APIs / 1 new capability / 2 policy violations
- 发布判决：BLOCK，risk 80/100，confidence 95%
- 证据图：10 nodes / 10 edges / 2 full risk paths
- PE sections：MoonForge 5，objdump 5
- CLI contract：diff JSON/SARIF、gate 0/1/2、impact 0/1/2、错误 stdout JSON 全部通过
- 扫描基准（干净树）：1,000 文件 p50 2.13 ms，p95 31.20 ms，默认门限 150 ms
- 影响图基准（干净树）：100 次浏览器内分析 p50 3.35 ms，p95 15.61 ms，默认门限 150 ms
- SARIF：输出通过 SARIF 2.1.0 官方 schema 校验
- 真实浏览器：ZCode 内置 Chrome 完成 Demo 加载、BLOCK 判决、10 节点证据图、路径下钻、API 节点下钻、JSON / SVG 导出；截图见 `submission/command-center.png` 与 `submission/impact-graph.png`
- 无缓存干净树：重新 `moon update`、57/57 单测、6 个 CLI、WASM、34/34 协议、7/7 图布局、8/8 impact CLI、10,000 变异、两项基准与严格合规哈希全部通过
- 申报书：最终提交 `PROPOSAL.md`（Markdown）；`submission/PROPOSAL.pdf` 仅作预览，不上传。内容仍为 AI 底稿，提交前必须由用户本人重写

## 分发合规

- `node scripts/check_third_party.mjs --strict-hash`：通过
- 完整 Apache-2.0：根目录 `LICENSE` 与 `web/LICENSE-APACHE-2.0.txt`
- MoonPlist 上游 NOTICE：根目录 `NOTICE` 与 `web/NOTICE`
- 第三方映射：根目录 `THIRD_PARTY_NOTICES.md` 与 `web/THIRD_PARTY_NOTICES.md`
- Notepad：`examples/notepad.exe` 已删除，版本控制中不再分发
- 可执行 fixture：原创 `dbg.c` 的 `-nostdlib` 构建产物，共两组（baseline / candidate）及浏览器副本
- 逐项整改说明：`submission/LICENSE-COMPLIANCE.md`

## 线上链接

- 新仓库：https://github.com/NaIWaniubi/moonforge-re-workbench
- GitHub Actions：https://github.com/NaIWaniubi/moonforge-re-workbench/actions
- 0.3.0 CI：main 推送自动触发
- GitHub Pages：https://naiwaniubi.github.io/moonforge-re-workbench/
- mooncakes：`NaIWaniubi/moonforge@0.3.0` 已发布
- GitHub tag：`v0.3.0` 已创建
- 飞书提交记录截图：待提交后填写
