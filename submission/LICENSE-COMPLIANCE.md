# MoonForge 分发合规整改说明

## 驳回项与处理

### 1. `web/main.wasm` 中的 `moonplist` 缺完整 Apache-2.0 许可证与 NOTICE

已处理：

- 根目录 `LICENSE` 改为完整 Apache-2.0 全文，不再是简短授权声明。
- 根目录 `NOTICE` 保留 MoonForge 归属，并逐字收录 `moonplist@0.1.1` 上游 `NOTICE`。
- `web/LICENSE-APACHE-2.0.txt`、`web/NOTICE`、`web/THIRD_PARTY_NOTICES.md` 与 `web/main.wasm` 同目录。
- `THIRD_PARTY_NOTICES.md` 记录依赖版本、来源、许可证、NOTICE 状态和 `moonplist` 固定提交。
- `web/build.sh` 每次构建自动刷新上述文件。
- CI 执行 `node scripts/check_third_party.mjs`，缺文件、内容不同步或出现非预期可执行文件时失败。

### 2. Notepad 再分发依据不明

已处理：

- 删除仓库中的 `examples/notepad.exe`。
- 公开文档不再把 Notepad 作为随仓库分发的样本或验收输入。
- 测试、benchmark、浏览器 demo 统一改用原创 `examples/dbg.exe` 与 `examples/dbg_v2.exe`。
- `examples/dbg.c` 与 `examples/build_dbg.sh` 提供完整来源和构建命令；产物使用 `-nostdlib`，不包含 MinGW C运行时。

### 3. 项目 LICENSE 只有简短声明

已处理：

- `LICENSE` 现在是完整 Apache-2.0 文本。
- `NOTICE` 与 `THIRD_PARTY_NOTICES.md` 单独保留，不再用项目许可证替代第三方归属材料。

## 复核入口

- `PROPOSAL.md`：最终提交的 Markdown 申报书
- `LICENSE`：完整 Apache-2.0
- `NOTICE`：MoonForge + MoonPlist 归属
- `THIRD_PARTY_NOTICES.md`：第三方依赖与分发映射
- `web/LICENSE-APACHE-2.0.txt`：浏览器产物同目录许可证
- `web/NOTICE`：浏览器产物同目录 NOTICE
- `web/THIRD_PARTY_NOTICES.md`：浏览器产物同目录第三方清单
- `scripts/check_third_party.mjs`：自动合规检查
- `.github/workflows/ci.yml`：CI 门禁

## 提交格式

飞书表单上传 `PROPOSAL.md`。`submission/PROPOSAL.pdf` 仅作本地预览，不上传。

## 干净历史要求

从工作树删除文件不会清除旧 Git 历史中的 `examples/notepad.exe`。因此最终提交必须使用全新单提交仓库（或等效的历史重写），并将旧全史仓库转为私有留档。不得把仍包含该二进制的旧历史作为正式提交仓库。

干净发布目录应排除：

- `.git/` 与旧提交历史；
- `.tower/`、`_build/`、`.mooncakes/` 等本机缓存；
- `submission/PROPOSAL.pdf` 与 `submission/PROPOSAL-preview.png`（仅预览，不上传）。
