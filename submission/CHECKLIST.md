# MoonForge 0.3.0 提交检查清单

## 代码与质量

- [x] `moon fmt --check` 通过
- [x] `moon check --deny-warn` 通过
- [x] `moon test -j 1`：63/63
- [x] native CLI：main / bundle / wasmcheck / diff / gate / impact 全部构建
- [x] wasm workbench + impact 协议：34/34
- [x] 图布局断言：7/7
- [x] impact CLI 契约：8/8
- [x] 10,000 个变异输入：0 panic / 0 hang
- [x] objdump PE 节数交叉核对通过
- [x] CLI stdout / SARIF / gate 0/1/2 / impact 0/1/2 契约通过
- [x] SARIF 2.1.0 官方 schema 校验通过
- [x] 扫描基准 p95 31.20 ms ≤ 150 ms
- [x] 影响图基准 p95 15.61 ms ≤ 150 ms
- [x] clean clone 复现脚本已提供
- [x] 无缓存干净树复现通过

## 深度升级

- [x] `.pdata` 函数边界恢复与入口点回退
- [x] 归一化指令流语义哈希
- [x] 直接调用目标按目标函数身份归一化，A→B 报告 changed
- [x] 函数级 added / removed / changed diff
- [x] 能力 ID 集合差分，新增 API 不冒充新增能力
- [x] `docs/ALIGNMENT.md` 写明对齐与能力差分边界
- [x] artifact → function → API → capability → policy 影响图
- [x] pass / review / block 三态判决与风险分
- [x] 浏览器指挥台：判决环、指标卡、证据图、路径下钻、节点下钻
- [x] JSON / SVG 导出
- [x] 真实 Chrome Demo 验收

## 分发合规

- [x] 根目录 `LICENSE` 为完整 Apache-2.0 全文
- [x] 根目录 `NOTICE` 逐字包含 `moonplist@0.1.1` 上游 NOTICE
- [x] `THIRD_PARTY_NOTICES.md` 列全依赖版本、来源与许可证
- [x] `web/main.wasm` 同目录具备许可证、NOTICE、第三方清单
- [x] `web/build.sh` 构建时自动同步合规文件
- [x] CI 运行 `node scripts/check_third_party.mjs`
- [x] 已移除 `examples/notepad.exe`
- [x] 可执行 fixture 均为原创 `dbg.c` 的 `-nostdlib` 构建产物
- [x] `submission/LICENSE-COMPLIANCE.md` 逐项回应驳回理由

## 交付物

- [x] GitHub 仓库公开
- [x] README 中英双语
- [x] `PROPOSAL.md` 八点申报书源稿（最终提交 Markdown）
- [ ] 用户本人重写 `PROPOSAL.md`，确保不是 AI 文案
- [ ] 人工核验 `PROPOSAL.md`；`submission/PROPOSAL.pdf` 仅作预览，不上传
- [x] 0.3.0 GitHub Pages 部署并返回 200
- [x] 0.3.0 本地真实 Chrome 指挥台验收
- [x] 发布 mooncakes 0.3.0 并保存 `moon view` 证据
- [x] 创建并推送 `v0.3.0` tag
- [x] 合规与升级后的 CI 实时全绿

## 报名记录

- [ ] 使用全新单提交公开仓库，旧全史仓库转私有
- [ ] 原地更新被驳回项目记录
- [ ] 申报书上传 `PROPOSAL.md`，不上传 PDF
- [ ] 备注填写 `submission/LICENSE-COMPLIANCE.md` 与 0.3.0 升级证据入口
- [ ] 核对 GitHub ID、身份证号、银行卡分行
- [ ] 勾选诚信承诺书并提交
- [ ] 保存提交记录截图
