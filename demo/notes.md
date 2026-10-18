# 960x540 现代 UI 浏览器样例 - 交付说明与实测记录

本文件记录 demo 样机的实际构成、本机实测数字、Chromium 86 兼容策略，以及必须进游戏才能确认的清单。
所有数字来自 2026-10-18 00:47-00:51 本机运行；外部事实给出 URL；无法验证的一律标注"未验证"。

## 1. 交付物

| 文件 | 作用 |
|---|---|
| `demo/ui/index.html` | 自包含样例，单文件 69,687 字节，HTML/CSS/JS/图标全部内联，无框架、无构建、无网络依赖 |
| `demo/shot.mjs` | Playwright-core + 本机 Edge (channel msedge) 截图与自动断言脚本 |
| `demo/check-compat.mjs` | CEF 86 兼容性静态闸：禁用特性、网络/模块、注释 ASCII、动效属性预算 |
| `demo/shots/shell-dark.png` | 深色主界面，含 toast 与 tooltip，960x540 |
| `demo/shots/shell-light.png` | 浅色主界面，含 tooltip，960x540 |
| `demo/shots/debug.png` | ?debug=1 HUD、动态背景开启、236x150 毛玻璃卡片打开，960x540 |
| `demo/shots/metrics.json` | 截图脚本输出的原始指标（几何、节点数、FPS、断言结果） |

说明：`demo/shots/browser-960x540.png`（时间戳 00:47:33，旧版含 FPS 显示）不是本脚本产出，保留未动；
`demo/ui/css/`、`demo/ui/js/` 是初始脚手架留下的空目录，本实现选择单文件以适配 asset://，两目录未使用。

## 2. 运行方式

```
cd D:\程序\harness远程\gmod-modern-ui-lab
node demo/shot.mjs          # 重拍三张图并跑交互断言，输出 metrics.json
node demo/check-compat.mjs  # CEF 86 静态闸，0 = 通过
node "D:\程序\harness远程\_shared\check-shot-hygiene.mjs" "D:\程序\harness远程\gmod-modern-ui-lab"
```

浏览器里直接打开 `demo/ui/index.html` 即可；加 `?debug=1` 显示调试 HUD。
进游戏时把单文件放进 addon 的资源目录，用 `asset://` URL 打开（已在第 9 节验证：游戏内按 960x540 正常渲染）。

## 3. 布局几何（实测，非推算）

六个区域用绝对定位锁定坐标，内部用 flex/grid。脚本读取 getBoundingClientRect，逐项与规格比对：

| 区域 | 规格 left,top,w,h | 实测 left,top,w,h |
|---|---|---|
| 顶栏 | 5, 5, 950x30 | 5, 5, 950x30 |
| 侧栏 | 5, 40, 165x405 | 5, 40, 165x405 |
| 主面板信息栏 | 175, 40, 780x30 | 175, 40, 780x30 |
| 主面板 | 175, 75, 780x425 | 175, 75, 780x425 |
| 用户卡片 | 5, 450, 165x50 | 5, 450, 165x50 |
| 底栏 | 5, 505, 950x30 | 5, 505, 950x30 |

区域之间的 5px 间距由坐标保证。页面无滚动：document scrollWidth/scrollHeight = 960/540，innerWidth/Height = 960/540。
区域几何不随窗口变化，符合"不做全屏自适应"的硬约束。

## 4. 界面内容清单（对照任务验收项）

- 侧栏：搜索框（输入可过滤 7 个导航项）+ 7 个导航项（道具/武器/地图/权限/封禁/命令/日志，各带计数徽章）+ 用户卡片（独立区域，头像、玩家名、超级管理员、设置入口）。
- 主区：标题行（模块名、筛选计数）-> 工具栏（搜索输入、分类下拉、仅看禁用开关、渲染计数、列设置）-> 虚拟化表格 -> 分页/计数。
- 表格：每个模块 1000 条 mock 数据（7 个模块，确定性 LCG 生成，截图可复现）；每页 50 条，DOM 只渲染可视行 + 2 行预渲染。
- 控件：主按钮（新增道具）、次按钮（刷新）、危险按钮（批量禁用，danger ghost）、开关（仅看禁用、动态背景）、输入框（侧栏搜索、表格筛选）、下拉（分类、每页条数）、徽章（角色/状态/环境/候选标记）、工具提示（按钮 hover）、空状态（筛选 0 结果，含清除筛选按钮）、Toast（创建/刷新/批量禁用/行操作）。
- 底栏：在线人数、地图、延迟、服务器快照入口、CEF 目标标记、时钟。
- 主题：`html[data-theme]` 切换整套 CSS 变量，颜色属性上无 transition，切换是一次样式重算，不触发动画。
- 性能自检：`?debug=1` 显示 FPS、DOM 节点数、动画数量、long frames、dpr、viewport；`window.__perf = {fps, nodes, longFrames}` 始终可读。
- 毛玻璃：仅 `#server-popover` 一张 236x150 卡片，`backdrop-filter: blur(14px) saturate(1.15)`，无前缀；全屏不用 backdrop-filter。
- 背景动画：默认关闭；设置弹层里提供开关；开关旁标注"全屏渐变位移动画 + 合成成本，CEF 86 游戏内未验证"。

动效只动 transform/opacity：面板进入（transform/opacity）、侧栏高光扫过（transform/opacity）、按钮按下（transform）、toast 滑入（transform/opacity）。
`prefers-reduced-motion: reduce` 下 animation/transition 时长被压到 1ms。

## 5. 实测数字（本次运行）

环境：Windows，Edge 155.0.4283.45（channel msedge，headless），viewport 960x540，deviceScaleFactor 1，Node v24.18.0，playwright-core 1.64.1。
目标运行时是 GMod CEF Chromium 86.0.4240.198，浏览器截图不能替代游戏内验证。

| 指标 | 实测值 | 来源 |
|---|---|---|
| 三张截图尺寸 | 均 960x540 | PNG IHDR 读取 |
| 六区域几何 | 全部等于规格 | shot.mjs getBoundingClientRect |
| DOM 节点数 | 620（浅色/调试）；627（深色，含 toast 7 个节点） | window.__perf.nodes |
| 表格总行数 / 页行数 / 实际渲染 | 1000 / 50 / 13 | window.__ui.metrics() |
| 动画数量 | 默认 0；开动态背景后 1（body::before） | document.getAnimations() |
| console 错误 | 0 | 页面 console/pageerror 监听 |
| 外部网络请求 | 0（4 个请求全部 file://） | page request 监听 |
| 空状态 | 筛选 zzz 后可见，渲染行数 0 | 自动断言 |
| 分页 | 下一页后 page=2，pageRows=50，rendered=13 | 自动断言 |
| 导航切换 | 点"武器"后标题为"武器管理"，active=weapons | 自动断言 |
| 开关 | 仅看禁用置 true | 自动断言 |
| 主题 | 切浅色后 body rgb(233,236,241)，面板 rgb(255,255,255) | 自动断言 |
| 毛玻璃卡片 | 盒 236x150（x=716,y=350），backdrop-filter = blur(14px) saturate(1.15) | 自动断言 |
| reduced-motion | animationDuration=0.001s，transitionDuration=0.001s | 模拟 reduce 后读取计算样式 |
| rAF FPS | 深色 15、浅色 75、调试 120（同一次运行，见 shots/metrics.json） | window.__perf.fps |

FPS 读数不可当性能结论：headless Edge 的 rAF 不绑定 vsync，且截图/加载时序会让读数在 16-120 之间大幅跳动；longFrames 也只有 1-6（加载期）。真实帧成本请以 bench/ 的游戏内数据为准。
DOM 节点数可复现（620-627），这是本次可用的结构性证据：1000 行里只有 13 行在 DOM 中。
按每行约 19 个节点估算，若一次性渲染 1000 行约 19,400 个节点（估算，未实测）；当前 620 个节点中约 247 个来自这 13 行。

## 6. 性能与成本说明

- 主题切换：只换 CSS 变量值，颜色属性无过渡；一次样式重算，未做毫秒级测量（"接近零"是设计结论，未量化）。
- 虚拟化：滚动事件用 rAF 节流，只重建可视行；节点数从"每页 50 行"降到 13 行，页面稳定在 620 个节点。滚动时重建的是 13 行 innerHTML。
- 毛玻璃：全样例只有一张 236x150 卡片，且只在弹层打开时存在；不做全屏 backdrop-filter。CEF 86 上的模糊开销未测。
- 动态背景：默认关闭。开启后新增 1 个 18s 无限 transform 动画（130% 尺寸的伪元素、两层 radial-gradient），属于全屏合成 + 重绘；CEF 86 游戏内成本未验证，建议保持默认关闭并在 bench 里单独测。
- 常驻 rAF 采样器：为了 window.__perf 始终有数，样例常驻一个 rAF 计数器和 500ms 的节点采样；成本很低但生产版本建议用 debug 参数门控。
- 动效预算：静态闸已检查所有 transition 只涉及 transform/opacity/visibility；没有布局属性过渡。

## 7. Chromium 86 兼容策略与静态闸

`demo/check-compat.mjs` 扫描 `demo/ui/index.html` 的 CSS/JS/HTML，当前结果 PASS。规则覆盖：

- CSS 禁用项：color-mix、:is、:where、:has、@container、aspect-ratio、裸 inset、裸 mask-image、-webkit-backdrop-filter。
- JS 禁用项：type=module / import / export / fetch / XMLHttpRequest / Array.prototype.at / findLast / Object.hasOwn / structuredClone。
- 资源约束：src/href 不得指向 http(s)。
- 注释约束：所有注释必须是 ASCII 英文。
- 动效预算：transition 只能动画 transform/opacity/visibility。
- 毛玻璃预算：CSS 中 backdrop-filter 声明最多 1 处。

实际使用的关键特性：CSS 变量、flex gap、conic-gradient、无前缀 backdrop-filter、minmax/calc、SVG use 精灵、ResizeObserver、Element.getAnimations、rAF。
未使用：ES modules、fetch、外部字体、CDN、构建产物。

特性支持窗口参考（只说明 Chromium 版本事实，不是 GMod 实测）：
- caniuse flex gap: https://caniuse.com/flexbox-gap
- caniuse conic-gradient: https://caniuse.com/css-conic-gradients
- caniuse CSS variables: https://caniuse.com/css-variables
- caniuse backdrop-filter: https://caniuse.com/mdn-css_properties_backdrop-filter
- caniuse :is/:where: https://caniuse.com/css-matching
- caniuse :has: https://caniuse.com/mdn-css_selectors_has
- caniuse container queries: https://caniuse.com/css-container-queries
- caniuse aspect-ratio: https://caniuse.com/mdn-css_properties_aspect-ratio
- caniuse inset: https://caniuse.com/mdn-css_properties_inset
- caniuse mask-image: https://caniuse.com/mdn-css_properties_mask-image
- caniuse color-mix: https://caniuse.com/css-color-mix
- caniuse @property: https://caniuse.com/mdn-css_at-rules_property
- caniuse Element.getAnimations: https://caniuse.com/mdn-api_element_getanimations
- caniuse ResizeObserver: https://caniuse.com/resizeobserver
- caniuse optional chaining: https://caniuse.com/mdn-javascript_operators_optional_chaining

截图卫生闸：`node _shared/check-shot-hygiene.mjs <项目目录>` 输出通过（文件数随脚本增减变化，不写死）。
`demo/shot.mjs` 含 `shot-hygiene-allow: 960x540 is the GMod panel design size` 豁免注释，因为视口必须等于设计尺寸，而不是用户真实屏幕。
所有截图调用都带 `fullPage: true`，并逐个校验 PNG 尺寸为 960x540。

## 8. 待游戏内复验清单（以下全部为"未验证"）

1. asset:// 协议加载单文件 HTML（内联 CSS/JS/SVG 精灵），确认页面完整渲染。
2. CEF 86 下无前缀 backdrop-filter 的实际效果与成本；旧探针记录"可用、-webkit- 反而失效"，需重测。
3. CEF 86 下 conic-gradient 仪表盘渲染是否正常（本机旧探针只说可用，未截图）。
4. CSS 变量整套换肤在 CEF 86 的表现与切换耗时（是否接近零成本）。
5. 嵌套 flex 布局里的 gap 是否按预期生效（旧探针说 flex gap 可用，需在本布局复核）。
6. SVG `<use href="#id"` 图标精灵在 CEF 86 的渲染与换色。
7. ResizeObserver / Element.getAnimations / rAF 在面板内可用性（直接决定虚拟表格与调试 HUD）。
8. DHTML 下鼠标 hover 触发 CSS tooltip、点击触发的 toast 是否正常。
9. 键盘快捷键（"/" 聚焦搜索、Esc 关闭弹层）是否被 DHTML 面板捕获。
10. 面板内 devicePixelRatio：旧记录为 1，但渲染进程带 --device-scale-factor=1.75；本样例按 dpr 无关设计，需确认模糊与描边在 1.75 下是否发虚。
11. 中文字体栈 "Segoe UI"/"Microsoft YaHei" 在游戏内是否命中，11-12px 字号是否清晰。
12. 毛玻璃卡片与动态背景的真实帧成本（需 bench 数据，本次未测）。
13. 虚拟表格在 CEF 86 滚动时是否掉帧（13 行重建的实际帧时间未测）。
14. prefers-reduced-motion 在 CEF 86 内是否可被系统设置触发（本机浏览器模拟已通过）。
15. 视觉方向本身：任务要求标为"候选，待机主拍板"，界面信息栏已写"视觉候选 - 待机主拍板"。

## 9. 与 research/02、research/04 的衔接

`research/02-modern-visual-language.md` 与 `research/04-css-recipes.md` 已完成（2026-10-18 01:00 左右落盘）。
样例暂按任务书基线色板实现：背景 #0b0d10 系、面板 #12151a、描边 rgba(255,255,255,.07)、主色 #7c9cff（深色）/ #4c6ef5（浅色）、
文字 #e6e9ef / #9aa3b2、字号 11/12/13/16、圆角 4/6/8、缓动 cubic-bezier(.2,.8,.2,1)。
所有颜色/圆角/字号集中在 `demo/ui/index.html` 的 `:root` 与 `html[data-theme="light"]` 两个变量块，
research/02、04 落盘后只需改这两块即可对齐 token，不需要动布局与组件结构。

## 10. 边界与遗留

- 未启动 Garry's Mod（由 lead 统一跑），未动 bench/、research/、report/。
- 游戏内截图见 `demo/shots/ingame-2560x1600.png`（2560x1600 真全屏）与 `ingame-panel-crop-960x540.png`；浏览器截图三张仍是 Edge 版本。
- 浏览器版本是 Chromium 155，截图只证明布局/交互/零错误，不证明 CEF 86 行为。
- 175% Windows 缩放下浏览器截图用 deviceScaleFactor 1 输出 960x540 设计尺寸；游戏内缩放行为见第 8 节第 10 条。
- 图标路径取自 Lucide 官方图标集（ISC）：https://lucide.dev ；内联路径来自 lucide-static 包，无运行时依赖。
- 头像、服务器名、玩家名、各项统计均为 mock 数据，不连接游戏。

## 9. 游戏内验证（2026-10-18，CEF 86 真机）

来源: bench/results/run_20261018_011527/shots/ingame-showcase.png（2560x1600 无边框全屏，非空白）。

- 面板在游戏内以 960x540 居中显示，页面视口 960x540，devicePixelRatio = 1，与浏览器布局一致。
- 中文、Lucide 图标、虚拟化表格、状态栏、主题配色全部正常；未观察到错位或裁切。
- 该轮 18 个基准用例全部通过；页面 ready 回传与截图均正常。游戏控制台是追加日志，跨运行累积，
  “新增错误”需按本次运行时间段过滤后再判断，不能用整份 console.log 的行数下结论。
- 仍未验证: 中文 IME、键盘焦点、滚轮、tooltip hover（需要人工在游戏内操作）。
- 毛玻璃/动画的实际帧成本见报告第 4 节；demo 默认关闭毛玻璃与背景动画。