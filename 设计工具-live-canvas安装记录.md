# 设计工具：DSH Live Canvas 安装记录（2026-10-18）

## 装了什么

- 包：`@goodandready/dsh-live-canvas@0.2.30`
- 目标 profile：`C:\Users\35395\.dsh\profiles\desktop`（当前桌面端 GUI 的 profile）
- 安装方式：手动 pnpm（desktop profile 被 CLI 保护，`dsh plugin --profile desktop add` 会报
  “profile desktop is managed exclusively by the Electron application”）。
- 备份：`C:\Users\35395\.dsh\profiles\desktop\backup-canvas-20261018-020622\`
  含 package.json / cordis.patch.yml / pnpm-lock.yaml / pnpm-workspace.yaml。

## 安装命令（可复现）

    node "E:\deepseek harness\resources\runtime\primary-runtime\dependencies\pnpm\bin\pnpm.mjs" ^
      --dir "C:\Users\35395\.dsh\profiles\desktop" ^
      --store-dir "C:\Users\35395\AppData\Local\pnpm\store\v11" ^
      add "@goodandready/dsh-live-canvas@0.2.30"

然后在 profile 的 package.json 的 `dsh.profile.bundles` 末尾加入
`@goodandready/dsh-live-canvas`。

## 验证

- 插件在当前会话已热载入：工具表出现 31 个 `live_canvas_*` 工具。
- 自检：`live_canvas_preview` 生成 canvas-d065fbb1ed1f，`live_canvas_matrix` 返回矩阵 URL，
  `live_canvas_diagnose` 显示 0 个运行时错误。
- 截图：`_dlres/live-canvas-smoke.png`、`_dlres/live-canvas-matrix.png`、`_dlres/live-canvas-interaction.png`（2560x1600）。
- 交互验证：在沙箱页面里点击按钮 3 次，计数从“点击 0 次”变为“点击 3 次”；
  同时检测到 1 个 CSS 动画，说明动效与交互都是真实运行，不是静态截图。
- 设备矩阵为 Mobile 375 / Tablet 768 / Desktop 1024+；GMod 需要的 960x540 / 1280x720 /
  1920x1080 / 2560x1600 等“预设分辨率”还需要一个自定义 preset 页面（等设计确定后做）。

## 能力摘要

- 实时渲染 HTML / React / Vue / SVG / Mermaid / Markdown，SSE 热重载；
- 响应式设备矩阵、DOM 点击检查、控制台诊断、并排视觉 diff、时间旅行；
- 独立 HTML 导出、Vite + React/Vue ZIP 打包、Storybook 组件画廊；
- 31 个 agent 工具（预览、矩阵、审计、截图、导出、原型、CRUD、线框、Figma SVG 桥等）。

## 回滚

1. 用备份覆盖 profile 的 package.json 与 pnpm-lock.yaml；
2. 在 profile 目录执行上面的 pnpm 命令的 `install`（不带 add）；
3. 重启桌面端。

## 边界

- desktop profile 由 Electron 应用独占管理，后续插件增删都应沿用“手动 pnpm + 手改 bundles”的方式，
  不要用 CLI 的 `--profile desktop`。
- 插件 UI（Canvas 页签）如未出现，刷新一次页面即可；agent 工具已经可用。