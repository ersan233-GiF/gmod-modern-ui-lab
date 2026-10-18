# GMod 现代前端研究 - 项目简报

工作目录: D:\程序\harness远程\gmod-modern-ui-lab
创建时间: 2026-10-18 00:4x (本机时间)
负责人: Lead (团队 lead)

## 一、要回答的问题

为 Garry's Mod 制作的 mod，怎样用"最现代的前端风格"呈现，同时"不吃性能"。
最终交付不是感想，是可复用的结论 + 可运行样例 + 本机实测数字。

## 二、本机环境（本会话已核对）

| 项 | 值 | 来源 |
|---|---|---|
| 游戏 | Garry's Mod 13, 64-bit, Steam 版 | E:\Steam\steamapps\common\GarrysMod |
| CEF 内核 | Chromium 86.0.4240.198 | 游戏内探针 user-agent，本机关联文件 data/cef_caps.json |
| CEF 渲染进程参数 | 含 --disable-gpu-compositing, --device-scale-factor=1.75 | 本会话读取进程命令行 |
| 屏幕 | 2560x1600, Windows 缩放 175% | 工作区规则 |
| 游戏帧率设置 | fps_max 300，未设 mat_vsync | garrysmod/cfg/config.cfg |
| 既有 CEF 能力探针 | 2026-10-14 在真机 DHTML 面板测得 | ultra-ulx-4x-体检/design-skills/techniques/gmod-cef-capabilities.md |

探针旧结论（只当线索，涉及性能与 dpr 的必须本机重测）：
- backdrop-filter 无前缀可用，-webkit- 前缀反而失效；mask-image 必须 -webkit- 前缀
- color-mix / :is / :where / :has / CSS nesting / @container / aspect-ratio / inset 不可用
- flex gap / clamp / conic-gradient / @property / Web Animations / rAF / IO / RO 可用
- asset:// 协议下 fetch 与 ES modules 会失败（协议限制，不是引擎限制）
- 面板内 devicePixelRatio 旧记录为 1，但渲染进程带 1.75 缩放参数，必须重测

## 三、GMod 侧硬约束（来自机主既有裁定，不得违反）

1. 目标面板是 960x540 的悬浮窗口，不做全屏自适应（设计黑名单第 1 条）
2. 间距统一 5px；区域坐标见 ultra-ulx-4x-体检/AGENTS.md 的布局规格表
3. 图标用 Lucide，内联 SVG，不用 GMod 2008 像素图标，不引 CDN
4. 不自行发明视觉语言：研究可以给候选方向，但 demo 里必须写成"候选，待机主拍板"
5. 代码注释精确英文、纯 ASCII、无 emoji；文档中文可以，但同样不用 emoji 和装饰符号

## 四、交付物

1. research/01-render-layers.md：Derma / DHTML(CEF) / 混合 / HTML 贴图四条路线的能力与成本对比 + 适用场景
2. research/02-modern-visual-language.md：现代视觉语言的构成、成熟设计系统 token 提取、3 个候选方向、GMod 适配
3. research/03-performance-model.md：帧预算、CSS 成本分级、DOM/层数/合成、CEF 生命周期与泄漏、预算表
4. research/04-css-recipes.md：CEF86 可用的可复制 CSS 组件配方
5. demo/ui/：960x540 自包含现代 UI 样例（无框架、无网络依赖），带性能自检开关
6. bench/：真机 GMod 基准 addon + 自动化脚本 + 原始结果
7. report/GMod现代前端研究报告.md：综合报告，结论先行，所有数字标来源
8. 游戏内截图与浏览器截图，放 demo/shots/ 或 bench/results/shots/

## 五、证据规则

1. 能自己量的不抄别人：帧时间、DOM 节点数、面板开销、内存，必须来自本项目的运行
2. 外部事实（API 行为、已知 bug、浏览器支持）必须给可访问 URL
3. 旧项目数字只能当线索；写进报告时必须标注"前代数据，待重测"或已重测
4. 无法验证的写"未验证"，不要写成结论

## 六、团队分工与写文件范围

| 成员 | 写范围 | 任务 |
|---|---|---|
| lead | bench/**, report/**, README.md, tools/** | 基准、游戏的启动与采集、综合报告 |
| cef-researcher | research/01-*.md, research/03-*.md, research/sources.md | 渲染层与性能模型 |
| style-researcher | research/02-*.md, research/04-*.md | 视觉语言与 CSS 配方 |
| demo-builder | demo/** | 960x540 现代 UI 样例与截图 |

不要改别人范围内的文件。不要在团队内启动 Garry's Mod（由 lead 统一跑，避免两个实例冲突）。

## 七、完成标准

- 所有文档有目录/小标题，结论可执行，不写空话
- demo 在 Edge/Chromium 里零 console 错误，截图 960x540
- bench 至少产出：无面板基线、静态页、2000 节点、5000 节点、transform 动画、backdrop-filter 小面积、全屏动画背景、隐藏面板 这几项的帧时间
- 报告给出"哪些现代效果便宜、哪些贵、贵多少"的量化表，以及默认推荐配置
