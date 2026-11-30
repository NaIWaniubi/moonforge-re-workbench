# MoonForge 0.3.0 · 90 秒演示分镜

## 0–10 秒：问题

画面：左侧基线 PE，右侧候选 PE；中间只有一串新增导入名。
旁白：“发布审查最贵的不是看见变化，而是解释变化为什么危险。”

## 10–25 秒：一键进入指挥台

操作：打开 MoonForge Pages，点击 **加载攻防 Demo**。
画面：判决环点亮 `BLOCK`，风险分 `80/100`，置信度 `95%`。
旁白：“两个原创 PE 样本，纯 MoonBit 在浏览器本地完成函数恢复、语义差分和能力归因。”

## 25–45 秒：从函数到能力

操作：展开 Function-level semantic diff 与 Capability delta。
画面：1 个新增函数、1 个变更函数、3 个新增 API、`Process injection` 能力卡。
旁白：“不是罗列导入，而是定位到 FN 4224：它新增了 VirtualAllocEx、GetCurrentProcess 和 CreateRemoteThread。”

## 45–65 秒：证据图下钻

操作：点击 `CreateRemoteThread` 节点，再点击风险路径。
画面：节点高亮，证据路径依次连接 Candidate → FN 4224 → API → Capability → Policy。
旁白：“每个结论都能回到字节。风险分不是黑盒，而是一条可审计的证据链。”

## 65–80 秒：CI 同源判决

操作：终端运行：

```bash
moon run cmd/impact -- examples/dbg.exe examples/dbg_v2.exe \
  --policy fixtures_breadth/impact-policy.json
```

画面：stdout 输出 `moonforge-impact-v1` JSON，退出码 1；旁边展示 GitHub Actions。
旁白：“同一套核心既能在浏览器里看，也能进 CI。BLOCK 直接阻断发布，错误输入退出码 2。”

## 80–90 秒：收尾

操作：点击 **导出证据图** 与 **导出 JSON**。
画面：SVG 证据图和 canonical JSON 同时落地。
旁白：“MoonForge：函数变得可解释，能力变得可追溯，发布判决变得可审计。”

## GIF 制作

1. 使用 1440×900 窗口，保持 30fps。
2. 重点录制判决环点亮、证据图节点高亮、路径下钻、SVG 导出四个瞬间。
3. 转为调色板 GIF，README 顶部引用。
4. 现场只播放 GIF，避免实时网络或浏览器解码风险。
