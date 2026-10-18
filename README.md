# gmod-modern-ui-lab

GMod 现代前端研究：怎样把 mod 界面做成 2020 年代的观感，同时不牺牲游戏帧率。

## 当前状态

| 项 | 状态 |
|---|---|
| 综合报告 | `report/GMod现代前端研究报告.md`（主报告，436 行） |
| 渲染层与性能模型 | `research/01-render-layers.md`、`research/03-performance-model.md` |
| 视觉语言与 CSS 配方 | `research/02-modern-visual-language.md`、`research/04-css-recipes.md` |
| 960x540 样例 | `demo/ui/index.html`（自包含，620-627 DOM 节点，13/1000 行渲染） |
| 真机基准 | `bench/`；主证据 `bench/results/run_20261018_011527/`（18/18 用例） |
| 游戏内截图 | `bench/results/run_20261018_011527/shots/ingame-showcase.png`（2560x1600 真全屏） |

## 核心数字（全部来自主证据运行）

- 基线 8.31 ms（约 120 fps，2560x1600 无边框全屏，gm_flatgrass，fps_max=0）
- 静态 DOM 9 到 10,010 节点：每帧成本在噪声内（+0.00 到 +0.02 ms）
- 40 个 transform 动画：mean +1.33 ms，p95 +3.67 ms
- 240x160 毛玻璃：背后静态 +0.03 ms；背后动画 mean +0.90 / p95 +5.17 ms
- 全屏动画背景 +1.09 到 +1.82 ms；全屏 filter blur 动画 +3.70 ms（83.4 fps）
- 隐藏面板仍 +0.38 ms/帧（页面动画未暂停）
- 面板内 DPR = 1，960x540 面板就是 960x540 CSS 像素

## 快速开始

    # 真机基准（无边框 2560x1600，分辨率门禁 + 截图校验）
    powershell -File tools/run-bench.ps1 -ForceCloseIdle

    # 冒烟
    powershell -File tools/run-bench.ps1 -Smoke -ForceCloseIdle

    # 浏览器检查
    node tools/check-pages.mjs

    # demo 兼容闸与截图
    node demo/check-compat.mjs
    node demo/shot.mjs

## 证据边界

- 数字只来自 `bench/results/run_20261018_011527`；无效运行已在 `bench/results/README.md` 标记。
- 外部 API 结论给 URL；CEF 86 能力表来自本机 2026-10-14 的 DHTML 探针。
- 旧项目（Ultra ULX）里的性能数字只当线索，未重测的不写成本报告结论。