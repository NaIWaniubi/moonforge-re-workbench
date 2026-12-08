<!-- 提交前请用户本人用自己的话重写本稿，以符合表单“不要使用 AI 编写”的要求。最终上传文件为本文件 PROPOSAL.md；PDF 仅作本地预览。 -->

# MoonForge RE Workbench 项目申报书

## 1 项目名称

MoonForge RE Workbench — 函数级语义差分、能力增量与发布证据指挥台

## 2 项目简介

我平时做逆向和发布分析，最耗时的不是解析一个文件，而是把多个工具的结果对齐：哪个函数变了、新增了哪个 API、这个变化会带来什么能力、这个版本该不该放行。MoonBit 已经有 moonbin、moonpe、moonseek、moonplist、moonbit-wasm-inspect 这些零件，但缺少一条把它们串起来、并且能审计每个结论来源的工作流。

MoonForge 做的是这条证据链：PE / ELF / Mach-O / Info.plist / WASM 先变成统一事实；PE 进一步从 `.pdata` 恢复函数边界，对归一化指令流做语义哈希；两个版本对齐后，新增 API 被映射为可解释能力；最后生成 artifact → function → API → capability → policy 的影响图，并给出 `pass` / `review` / `block` 发布判决。同一份 MoonBit 核心同时编译成 native CLI 和离线 WASM 指挥台。

## 3 项目方向与通用性

方向是二进制发布证据与决策层，不是再写一个解析器。生态里已有容器解析、反汇编、熵扫描和 WASM 检查，我不重复它们；我填的是它们之间的缝：

- **证据信封**：所有结论带来源、状态和位置，错误不再被写成零值成功。
- **xref v2**：按可执行节逐节解码，从指令字节识别 `E8 rel32` 与带 REX 前缀的 `FF 15 rip-rel32`，精确落到 IAT 槽才归因。
- **函数边界恢复**：使用 PE32/PE32+ `.pdata` Runtime Function 表恢复函数起止 RVA；缺失时明确使用入口点回退，并把置信度降到 55，不冒充完整覆盖。
- **函数语义差分**：将指令流归一化为确定性哈希；导入调用按 API 名归一化，本地直接调用按调用站与目标的相对位移归一化，间接调用保持 unresolved。先对齐语义相同的函数，再按同 RVA 匹配；移动但未变的函数不会被误报，直接调用目标变化会明确报告为 changed。
- **能力增量**：先计算基线与候选各自的能力集合，再按能力 ID 做集合差分。基线已有能力类别内新增 API 只算 API 变化，不再重复计算为新增能力。
- **变更影响图**：每个判决都能下钻到函数、API、能力与 policy 违规，支持 JSON / SVG 导出。
- **基线门禁**：只阻断相对可信基线新增的能力，并给出完整证据路径。

核心输入是字节、输出是 canonical JSON，不碰文件系统、不联网，既能做 CLI，也能进浏览器，还能被其他 MoonBit 项目 import。

## 4 预期使用场景

1. **样本初筛**：扫描目录，一次得到格式、大小、SHA-256、节/符号/导入导出计数。
2. **API 使用面盘点**：对 PE 做 IAT 槽到调用点的精确归因，知道某个导入从哪些地址被调用。
3. **函数级发布差分**：比较两个构建，定位新增、删除、变更函数，并看到每个函数新增或移除了哪些 API。
4. **供应链风险分诊**：候选版本新增 `CreateRemoteThread` / `VirtualAllocEx` 时，自动形成进程注入能力证据链，而不是只列一串导入名。
5. **CI 放行门禁**：用 policy 阻止意外新增导入、函数或能力；`impact` 退出码严格为 0/1/2。
6. **离线浏览器指挥台**：拖入两个 PE，一屏查看风险分、置信度、函数差分、能力增量、证据图与政策违规。

## 5 核心功能与正确性证据

已实现：`scan`、`xref`、`search`、`bundle`、`wasmcheck`、`diff`、`gate`、`impact`，以及 `moonforge-v2` / `moonforge-impact-v1` 浏览器协议。

原创 Demo 使用 `examples/dbg.exe` 与 `examples/dbg_v2.exe`。影响图分析得到：

- **1** 个新增函数、**1** 个变更函数；
- **3** 个新增 API：`VirtualAllocEx`、`GetCurrentProcess`、`CreateRemoteThread`；
- **1** 个新增能力：`process-injection`；
- **2** 条 policy 违规；
- 最终判决 **BLOCK**，风险分 **80/100**，证据置信度 **95%**；
- **10** 个证据节点、**10** 条证据边、**2** 条完整风险路径。

对照回归进一步固定边界：基线已调用 `VirtualAllocEx`、候选仅新增 `CreateRemoteThread` 时，API 有增量但 `process-injection` 能力增量必须为空；同一函数把非导入直接调用从目标 A 改到目标 B 时，即使指令形状不变也必须报告 `changed`，并输出直接调用目标差分。

质量证据：**63/63** MoonBit 单测；**34/34** WASM 工作台与影响图断言；**7/7** 图布局断言；**8/8** impact CLI 契约；固定种子 **10,000** 个截断/位变异输入 **0 panic、0 hang**；PE 节数与 `objdump -h` 一致；CLI 成功与错误 stdout 均为机器可读 JSON；重复运行 canonical JSON 与图布局字节一致；1,000 文件扫描 p95 **31.20 ms**，100 次影响图分析 p95 **15.61 ms**，均低于 150 ms 门限。

边界写明：xref 目前只归因 `E8 rel32` 和 `FF 15 rip-rel32`；函数边界依赖 `.pdata`，回退模式会降低置信度；语义哈希不是任意编译器输出的语义等价证明；直接调用目标按调用站与目标的相对位移归一化；同幅移动保持稳定，不同幅移动会保守报告变化；能力规则是透明小型规则集，不是穷尽式恶意软件分类器；bundle profile 配对 Mach-O 与 Info.plist，不解包任意 ipa；policy 是小型声明式语言，不是通用编程语言。完整对齐与能力差分边界见 `docs/ALIGNMENT.md`。

## 6 原创性

原创部分是证据信封、section-aware 字节级 xref v2、`.pdata` 函数边界恢复、归一化指令流语义哈希、API-to-capability 规则层、变更影响图和三态发布判决。解析、反汇编、索引、plist、WASM 检查均通过公开 API 使用现有依赖，没有复制或修改它们的实现。

仓库内可执行 fixture 均为原创 `examples/dbg.c` 的构建产物，使用 `-nostdlib`，不包含 MinGW C运行时或第三方实现源码。微软 Notepad 不分发、不上传、不进入发布包。

## 7 参考与依赖说明

| 依赖 | 版本 | 作用 | 许可证 |
|---|---|---|---|
| NaIWaniubi/moonbin | 0.6.0 | 容器解析、x86-64 反汇编、CFG/调用图 | Apache-2.0 |
| Rz-coder8848/moonpe | 0.8.1 | PE 补充视图与独立 API 参考 | Apache-2.0 |
| NaIWaniubi/moonseek | 0.17.5 | 全文索引与排序 | Apache-2.0 |
| Han-Wentao/moonplist | 0.1.1 | Apple plist 有界解析 | Apache-2.0 |
| clbbbb/moonbit-wasm-inspect | 0.1.0 | WASM 节表/导入导出检查 | Apache-2.0 |
| moonbitlang/x | 0.5.6 | crypto、文件系统、系统工具 | Apache-2.0 |

MoonForge 0.3.0 本体采用 Apache-2.0。完整许可证见 `LICENSE`；第三方来源、版本和分发边界见 `THIRD_PARTY_NOTICES.md`。

针对初审反馈，仓库已补齐以下再分发材料：

- `web/main.wasm` 包含 `moonplist@0.1.1`；完整 Apache-2.0 全文已放在同目录 `web/LICENSE-APACHE-2.0.txt`。
- `moonplist` 上游 `NOTICE` 已逐字保留在根目录 `NOTICE` 和 `web/NOTICE`。
- `web/THIRD_PARTY_NOTICES.md` 与根目录清单同步，列明每个依赖的版本、来源、许可证和 NOTICE 状态。
- `web/build.sh` 每次构建自动刷新上述文件；CI 运行 `node scripts/check_third_party.mjs`，缺文件或浏览器副本不同步即失败。
- 已移除 `examples/notepad.exe`，不再分发任何微软二进制。
- 最终提交使用全新单提交仓库，避免旧 Git 历史继续暴露已删除样本。

与 `Lyhdsba/moonforge`（增量构建任务运行器）无功能交集，mooncakes 按作者命名空间区分。

## 8 GitHub 仓库链接

https://github.com/NaIWaniubi/moonforge-re-workbench

合规与升级证据入口：

- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/PROPOSAL.md`
- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/LICENSE`
- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/NOTICE`
- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/THIRD_PARTY_NOTICES.md`
- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/web/LICENSE-APACHE-2.0.txt`
- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/web/NOTICE`
- `https://github.com/NaIWaniubi/moonforge-re-workbench/blob/main/web/THIRD_PARTY_NOTICES.md`
