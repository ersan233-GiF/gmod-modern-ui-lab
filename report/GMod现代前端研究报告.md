# GMod 现代前端研究报告：怎样做得现代，又不吃性能

版本: 2026-10-18
研究对象: Garry's Mod 13 (64-bit) 的 mod 界面，载体为 DHTML/CEF 面板与 Derma/VGUI
证据基础: 本机真机基准 3 次、CEF 86 能力探针、GMod 出货源码、官方 wiki 与 Facepunch issue
配套文件:
- `research/01-render-layers.md` 渲染层选型与 API 事实
- `research/03-performance-model.md` 性能模型、预算表、审查清单
- `research/02-modern-visual-language.md` 现代视觉语言与三个候选方向
- `research/04-css-recipes.md` CEF 86 可用 CSS 组件配方
- `demo/ui/index.html` 960x540 可运行样例
- `bench/` 真机基准 addon、测试页、原始数据
- `report/评审回应.md` 独立评审 30 条 findings 的逐条处置

---

## 0. 结论先行

### 0.1 一句话结论

**现代感的主要来源是排版层级、间距节奏、克制配色和短促动效，这四件事在 GMod 的 CEF 里几乎不花每帧成本；
真正贵的是"每帧都在变的像素"——全屏动画背景、动画模糊、动态毛玻璃、大面积滤镜。**
本机实测：静态页与 10,000 节点静态 DOM 的每帧增量在噪声内，而 40 个动画元素 mean +1.33 ms、
全屏滤镜动画 +3.70 ms。把效果改成"静态绘制 + 只动 transform/opacity"，每帧增量可从毫秒级降到接近 0；
总帧时间降幅实测约 14%-30%，不是数量级。

### 0.2 六条可执行结论

1. **载体选 DHTML/CEF 单面板，尺寸固定 960x540。**
   GMod 的 DHTML 是官方支持路径，能跑完整 Chromium 86 的 HTML/CSS/JS；Derma 的视觉上限太低，
   混合路线只建议用于"中文输入框"这类 CEF 确实不可靠的局部。[本机实测 + 官方 wiki + 出货 dhtml.lua]
2. **面板只创建一次，不 resize，不反复销毁重建。**
   resize 会触发 DHTML 上游内存泄漏（Facepunch issue #5011，差值越大漏得越多）；
   反复开关有长时崩溃报告（#6882）。分辨率变化应销毁重建面板，而不是 SetSize。[官方 issue]
3. **静态 DOM 节点数不是每帧成本，但首次布局是一次性成本。** 本机实测 10,010 个节点与 9 个节点的
   保持帧时间差在噪声内（blank +0.13 ms，其余静态度量 +0.00 到 +0.02 ms）；节点数的代价在首次布局、
   内存与滚动重绘。首次布局实测：10,000 节点首帧 733 ms、2000 行全量列表 367 ms、虚拟化列表 50 ms
   （页面 ready 前的 rAF 间隔）。长列表仍建议虚拟化，但收益主要在内存与滚动/更新，不在静态挂载的每帧成本。[本机实测]
4. **动画只动 transform 与 opacity，但"合成属性"不等于免费。**
   本机 CEF 渲染进程带 `--disable-gpu-compositing`（软件合成）。2560x1600 下 40 个 transform 动画
   mean +1.33 ms/帧（p50 +2.03，p95 +3.67）；opacity 同量级（mean +1.44，p95 +3.87）；
   全屏动画背景 +1.09 到 +1.82 ms/帧。[本机实测]
5. **毛玻璃的贵贱取决于"背后内容是否每帧变化"。**
   同一张 240x160 毛玻璃卡片：背后静态时 +0.03 ms/帧（模糊结果被缓存），背后动画时
   mean +0.90 / p95 +5.17 ms/帧；全屏毛玻璃 + 旋转渐变 mean +0.93 / p95 +4.67 ms/帧。
   默认关闭毛玻璃，只在小面积静态卡片上开，并提供关闭开关。[本机实测]
6. **隐藏面板不等于停止成本。**
   VGUI 隐藏后游戏侧不再绘制、Lua Think 不再执行（出货 dhtml.lua 的队列机制也依赖 Think），
   但 CEF 页面里的 CSS/JS 动画仍可能在跑，实测隐藏后仍有 mean +0.38 / p95 +0.92 ms/帧
   （按机制推断是页面动画，未单独采 renderer CPU）。面板隐藏时必须由页面 JS 主动暂停动画与定时器。
   [本机实测 + 出货源码]

### 0.3 默认推荐配置（可直接照抄）

| 项 | 默认值 | 依据 |
|---|---|---|
| 载体 | 单实例 DHTML，固定 960x540 | #5011 / #6882；本机实测 dpr=1，1:1 |
| 布局 | 外壳绝对定位，区域内部 flex/grid；5px 网格 | 机主既有布局规格；960x540 固定画布 |
| 动画 | 只动 transform/opacity；时长 70/120/160/200ms；同时动画 <= 30 个（预算值） | 实测 40 个 mean +1.33；30 是预算不是实测 |
| 毛玻璃 | 默认关；小面积静态卡片 <= 面板 10%；背后内容不动 | 实测静态 +0.03，动态 mean +0.90 / p95 +5.17 |
| 全屏动画背景 | 禁止；需要氛围用静态渐变 + 小面积光斑 | 主证据全屏动画 +1.09 到 +1.82 ms/帧 |
| filter: blur | 只做静态小面积；不做动画 | 主证据全屏滤镜动画 +3.70 mean / +4.88 p50 |
| 列表 | 可视行渲染；超过 200 行虚拟化 | 2000 行静态挂载无每帧差，虚拟化收益在内存/滚动 |
| 隐藏 | 页面 JS 监听 visibilitychange 暂停动画/定时器 | 本机实测隐藏仍有残余成本 |
| 主题 | CSS 变量整体切换，一次性完成 | 无逐帧成本 |
| 桥 | 异步消息、批量 JSON、事件驱动；回调 <= 100 次/秒（预算值） | 出货 dhtml.lua：回调在游戏主线程执行；本轮未压测 |
| 图标/字体 | 内联 Lucide SVG；系统字体或本地 woff2，<= 2 家族 3 字重 | CEF 86 无 CDN；中文 400/700 真实字重 |
| 缩放 | 面板像素尺寸不变；需要缩放时在页面内做 transform: scale | 避免 resize 泄漏 |

### 0.4 三个必须先拍板的点

1. **视觉方向**: 研究给了 A 深色高密度 / B 浅色高留白 / C 游戏化 HUD 三套 token，全部标"候选待拍板"。
   方向 A 与既有 960x540 布局的契合度最高，但**没有机主拍板不得落地**（机主裁定原文见 D:/程序/harness远程/ultra-ulx-4x-体检/设计黑名单.md 第 2 条；是裁定记录，不是前代数据）。
2. **毛玻璃是否作为卖点**: 若保留，必须接受"只在小面积、静态背景上"的约束；
   若追求零风险，用 02 文档的"假玻璃"配方（半透明分层 + 内高光 + 细描边 + 噪点）替代。
3. **中文输入方案**: DHTML 的 IME/组合键有已知缺陷（#6530/#6529），封禁理由、公告编辑这类输入密集场景，
   需要预留"HTML 外壳 + VGUI 输入框"的混合路线，或在游戏内实测中文输入法后再定。

---

## 1. 研究问题、环境与方法

### 1.1 问题

"为 GMod 制作的 mod，怎样用最现代的前端风格呈现，而且不吃性能。"

拆成三个可验证的子问题:

1. 现代风格里，哪些效果在 GMod 的 CEF 86 里**能实现**？哪些会静默失效？
2. 在真实游戏里，这些效果**每帧各花多少毫秒**？哪些是噪声，哪些是真正的成本？
3. 把成本压住之后，**架构上必须遵守什么**（面板生命周期、桥、数据推送、降级）？

### 1.2 评测环境

| 项 | 值 | 来源 |
|---|---|---|
| 游戏 | Garry's Mod 13, 64-bit, Steam 版 | E:\Steam\steamapps\common\GarrysMod |
| CEF 内核 | Chromium 86.0.4240.198 | 游戏内 user-agent + `data/cef_caps.json` |
| CEF 渲染进程参数 | `--disable-gpu-compositing`, `--device-scale-factor=1.75`, `--num-raster-threads=4` | 本机进程命令行 |
| 硬件 | AMD Ryzen 7 H 255 w/ Radeon 780M；AMD Radeon 780M；15.3 GB RAM | `run_20261018_013636/machine.json` |
| 系统/显示 | Windows 11 家庭版 10.0.26200；120 Hz；GPU 驱动 32.0.31041.1004 | 同上 |
| 屏幕 | 2560x1600, Windows 缩放 175%, 单屏 | 工作区实测 |
| 游戏 DPI 感知 | per-monitor DPI aware (DPI_AWARENESS=2) | 本机 Shcore 查询 |
| 游戏配置 | fps_max 原值 300；mat_queue_mode 2；mat_vsync 未显式设置；基准运行时 fps_max 临时改为 0 | `config.before.cfg` + 启动参数 |
| 测试地图 | `gm_flatgrass`，玩家固定在出生点，无动态实体 | 基准 addon |
| 面板 | `vgui.Create("DHTML")`，父面板 960x540 居中，页面 `asset://garrysmod/html/zz_bench/index.html` | `bench/addon` |
| 面板内 DPR | **1**（所有有效运行一致），页面视口 **960x540** | 页面 `ready` 回传，见 `bench/results/` |
| 窗口模式 | 无边框窗口 2560x1600（`-windowed -noborder -w 2560 -h 1600`），engine 自报 ScrW/ScrH = 2560x1600 | `run_20261018_011527/results.json` 的 env |
| 截图校验 | 输出必须 2560x1600、与主屏一致、非空白；不满足时脚本中止本轮 | `tools/capture-window.ps1` 返回值 |

**一个必须先说的反直觉事实**: CEF 渲染进程命令行带 `--device-scale-factor=1.75`，
但 DHTML 面板里的 `devicePixelRatio` 实测是 **1**，页面视口正好 960x540。
也就是说 960x540 的面板就是 960x540 的 CSS 像素画布，**不需要按 1.75 倍面积算预算**。
旧资料里"dpr 可能是 1.75"的猜测不成立（所有有效运行均复现，面板内 dpr 恒为 1）。

### 1.3 测量方法

基准 addon 的每个用例执行同一套流程:

1. 创建面板（或复用无面板基线），加载测试页，等待页面通过 `AddFunction` 桥报告就绪；
2. 预热 120 帧（第一版 90 帧），用 `SysTime()` 逐帧记录帧间隔；
3. 连续采样 600 帧（第一版 420 帧），跳过预热段；
4. 输出 mean / p50 / p95 / p99 / max、每秒帧数、超 16.7ms 的帧数；
5. 销毁面板，等待 0.25 秒，进入下一个用例；
6. 进程侧每 2 秒采样一次 GMod 全部进程的 WorkingSet/Private/CPU，并按主进程、renderer、utility 拆分；
   每次运行前清空 console.log 与 chromium.log，results.json 是本轮权威记录，日志只作辅助。

基线漂移的处理: 用例表首尾各放一个"无面板"基线，报告里的"相对基线"按用例在时间轴上的位置做线性插值，
避免把 GPU 升温/降频造成的漂移算到某个效果头上。
readyMs 是“面板创建到用例结束”（含加载、预热、采样），不是加载延迟；wallMs 从 013636 起记录。
011527 的无面板基线 readyMs 因时钟未重置而无效（已在后续版本修正为 -1）。

### 1.4 运行记录与证据边界

本项目的所有基准运行都保留在 `bench/results/`，每一轮的有效性由 `bench/results/README.md` 记录。
**4.1/4.2/4.4 的数字来自 run_20261018_011527**：无边框窗口 2560x1600、engine 自报分辨率 2560x1600、
18/18 用例通过、showcase 截图为 2560x1600 真全屏。该轮在运行前把 `addons/Ultra ULX` 移出 addons 目录
（操作记录），但该版本 results.env 还没有记录 `ulx_loaded`；013636 起 env 记录 `ulx_loaded=false`。
注意 console.log 是追加日志，历史轮次的 ULX 启动行会留在里面，不能拿整份日志判断某一轮是否加载 ULX。

| 运行 | 配置 | 用途 |
|---|---|---|
| run_20261018_011527 | 无边框 2560x1600，ULX 移出 addons | **主证据**，4.1/4.2/4.4 的数字来自这里 |
| run_20261018_013636 | 无边框 2560x1600，22 用例，env 记录 ulx_loaded=false | 控制用例来源；早期用例受失焦干扰，仅用同批控制用例的相对差 |
| run_20261018_011320 | 无边框 2560x1600，smoke | 分辨率与截图链路验证 |
| run_20261018_011003 | 原生全屏 2560x1600，smoke | 分辨率验证；PrintWindow 对独占全屏返回黑图，故不作为截图方案 |
| run_20261018_005659 | 原生全屏 2560x1600，ULX 未禁用 | 探索性交叉验证（基线含 ULX MOTD） |
| run_20261018_010209 | 1280x720 窗口 | 探索性成本排序（非真实游戏场景，已被机主指正） |
| run_20261018_014231 | 无边框 2560x1600，20/22 用例后中止 | 未用：hidden_anim 失焦卡住，无 baseline_end/showcase |
| run_20261018_010541 / 010818 / 011150 | 分辨率错误或被强制拉伸 | **作废**，不进入任何结论 |

证据边界：

- 帧时间差只能归因到“面板开着 vs 关着”的差值，不能把 CEF 内部拆成 JS/布局/光栅三段；
  renderer 的 CPU 与内存采样只用于判断“CEF 是否在持续烧 CPU/内存”。
- 环境是单机、单地图、固定视角；不同地图、服务器 tick、玩家数量会改变基线帧率，
  但“静态页近乎零成本、动画/模糊按面积收费”的排序不受影响。
- 本机 CEF 是软件合成（`--disable-gpu-compositing`），所以本机数字代表“CPU 光栅”这一档；
  如果玩家机器上该参数不同，绝对毫秒会变；GPU 合成下 transform/opacity 的排序也可能变，
  其他机器需要重测，不能把本机排序外推为通用结论。
- 面板固定 960x540、不 resize，因此 #5011 的 resize 泄漏没有被本轮测量覆盖；报告只引用其原文作为设计约束。

### 1.5 分辨率与截图：一次必须记住的事故

2026-10-18 第一次尝试“2560x1600 无边框窗口”时，runner（PowerShell，未声明 DPI 感知）调用
SetWindowPos(2560x1600)。在 175% 缩放下，系统把这次调用放大成 4480x2800 物理像素，
GMod 的 engine 内部分辨率随之变成 4480x2800，窗口被压回 2560x1600 显示，画面整体发虚。
截图工具拍到的窗口是 2560x1600，但拍的是一张被拉伸的低分辨率画面，**看起来满屏，实际不是**。

修正与门禁（现已固化到脚本）：

1. runner 启动时先调用 SetProcessDPIAware，避免任何坐标被系统二次缩放。
2. 不主动 resize 游戏窗口；用 `-windowed -noborder -w 2560 -h 1600` 让引擎自己按物理像素建窗口。
3. 游戏启动后从 `results.json` 的 env 读 engine 自报的 ScrW/ScrH，不等于 2560x1600 立即中止本轮并杀进程。
4. 截图脚本输出 width/height、与主屏尺寸是否一致、是否空白；三项任一不满足即判失败。
5. 最终证据 `run_20261018_011527/shots/ingame-showcase.png` 为 2560x1600、非空白、无窗口边框。

结论：**不要用窗口矩形证明分辨率，要用 engine 自报分辨率 + 截图尺寸双重校验。**

---

## 2. 渲染层选型：为什么是 DHTML，而不是 Derma 或混合

### 2.1 四条路线

| 路线 | 表现力上限 | 每帧成本落点 | 输入 | 适合 |
|---|---|---|---|---|
| Derma/VGUI | 低: 无 CSS 层叠、无毛玻璃/渐变体系 | 游戏主线程 Lua Paint | 原生可靠，IME 正常 | HUD、简单菜单、输入框、兜底 |
| **DHTML/CEF** | **高: Chromium 86 全套 HTML/CSS/JS** | **CEF renderer 进程 + 游戏主线程贴图/桥** | VGUI 转发，IME/快捷键有已知缺陷 | **管理面板、计分板、复杂菜单** |
| 混合 | 高，但接缝处受 VGUI 限制 | 两者相加 | 各取所长 | 中文输入密集、需要原生控件的局部 |
| HTML 贴图 | 高，但通常不可交互 | 游戏主线程每帧更新纹理 | 无输入通道 | 世界内屏幕、展板 |

### 2.2 DHTML 的关键事实（三源核对）

- **桥是异步的**: JS 调 Lua 走 `AddFunction(obj, name, callback)`，回调在游戏主线程执行；
  Lua 调 JS 走 `QueueJavascript`（`Call` 是别名），返回 `nil`，不能取 JS 表达式的值。
  官方 wiki 提到 x86-64 上回调返回值可回传，但**本机实测未复现**（页面调用 `zzBench.call("echo","ping")` 得到 `undefined`）。
  工程上按异步协议设计，不要依赖同步返回。[wiki + 本机实测]
- **注入时机**: `RunJavascript` 不会自动等 DOM 就绪；首次注入必须放在 `OnDocumentReady`（或 `OnFinishLoadingDocument`）里。
  出货 `dhtml.lua` 的 `Think` 还会把 `QueueJavascript` 排队，等 `IsLoading()` 为 false 才执行。[出货源码]
- **不可见面板**: `Panel:IsVisible()` 为 false 时 `Think` 不跑，因此 JS 注入队列不会被处理（wiki 原文），
  游戏侧也不再 Paint；但 CEF 页面自己的动画/定时器是否继续跑，取决于页面，实测隐藏后仍有残余帧成本（见 4.2 第 6 条）。
- **没有 GPU 进程**: 本机进程树是 main + 1 个 renderer + 1 个 network utility，没有独立 GPU 进程；
  renderer 带 `--disable-gpu-compositing`，CSS 合成与光栅走 CPU（`--num-raster-threads=4`）。
- **面板材质与泄漏**: 每个 DHTML 面板会创建自己的 HTML 材质与渲染目标；resize 时旧的不释放，
  issue #5011 的原话是"The bigger the difference between resizes, the more memory it leaks"。
  反复创建/销毁另有 #6882 的长时崩溃报告。

### 2.3 官方自己也用 HTML 做界面

GMod 的主菜单就是 `asset://garrysmod/html/menu.html`，由 AngularJS + jQuery 驱动（出货 `html/js/thirdparty/` 里就是这两个库）。
这说明"用 Web 技术做 GMod 界面"不是歪路，而是官方路径；同时它也是"老 CEF + 大量 DOM"的现成反面参照:
主菜单不在游戏内高频绘制路径上，所以可以接受较重的前端栈；mod 的常驻面板不能照抄这个量级。

### 2.4 选型结论

- 管理面板/计分板/复杂菜单: **DHTML 单面板**，这是本报告的主线。
- HUD 与少量高频交互: **Derma**，成本在游戏主线程，视觉上限低，但输入可靠。
- 中文输入/文件对话框等 CEF 不可靠的局部: **混合**，把 VGUI 控件嵌在 HTML 外壳的指定区域。
- 世界内屏幕/展板: **HTML 贴图**，但不要用于 HUD 或管理面板。

---

## 3. 现代视觉语言：哪些"现代"值得做，哪些不该进操作面板

### 3.1 现代感的构成（按"性价比"排序）

| 维度 | 做法 | 成本 | 对观感的贡献 |
|---|---|---|---|
| 排版层级 | 5 级字号足够（20/16/14/13/12），行高取整数，字重只用 400/700（中文真实字重） | 近零 | 最大 |
| 间距节奏 | 5px 网格；组内 5、组间 15；控件高度 30，表头 25 | 近零 | 大 |
| 配色克制 | 一个主色 + 语义色（成功/警告/危险）+ 3 级文字色；深色底不用纯黑 | 近零 | 大 |
| 层级与描边 | 用 1px 低对比描边 + 表面色阶代替大阴影 | 近零 | 大 |
| 图标 | Lucide 内联 SVG（24x24, 2px 描边, currentColor） | 光栅成本，小 | 中 |
| 短动效 | 70-200ms，cubic-bezier(.2,0,0,1) 系；只动 transform/opacity | 40 个元素 mean +1.33 ms/帧（主证据） | 中 |
| 毛玻璃 | 小面积、静态背景、可关闭 | 静态 +0.03；动态 mean +0.90 / p95 +5.17 | 小到中（容易被过度使用） |
| 全屏动态背景 | 静态渐变 + 小面积光斑替代 | 1.09-1.82 ms/帧（主证据） | 小（在高频操作面板里通常是负分） |

02 文档把这套拆成 11 个维度，并给出 Linear/Geist/Raycast/Apple HIG/Notion/Steam/Discord 的对照值。
这里只保留与 GMod 约束直接相关的部分。

### 3.2 CEF 86 的支持矩阵（本机探针 + 本轮复核）

**能用且建议用**: CSS 变量、flex gap、clamp、conic-gradient、@property、transform/opacity 动画、
Web Animations、rAF、IntersectionObserver/ResizeObserver、内联 SVG、canvas 2D、woff2、localStorage。

**能用但要注意**:
- `backdrop-filter` **必须无前缀**；写 `-webkit-backdrop-filter` 反而失效（探针实测）。
- `mask-image` **必须带 `-webkit-` 前缀**；裸写失效。
- `contain` / `content-visibility` 在 Chromium 86 可用（Chrome 52+/85+），但本机未针对它们单独做帧时间对照，
  列为建议而非实测结论。

**不能用（写了不报错，只是静默失效）**: `color-mix()`、`:is()`、`:where()`、`:has()`、CSS nesting、
`@container`、`aspect-ratio`、裸 `inset`、裸 `mask-image`。
这些是"静默失败"，必须有静态检查闸（demo 的 `check-compat.mjs` 就是干这个的）。

**asset:// 协议限制**: 不能用 ES modules、不能 `fetch`、不能引外部 CDN；
所有资源必须本地，首包自带。演示页把 HTML/CSS/JS/图标全部内联成单文件，就是为了避开这条。

### 3.3 三个候选方向（全部待拍板）

| 方向 | 关键词 | 适合 | 风险 |
|---|---|---|---|
| A 深色高密度 | 表面色阶、细描边、13px 正文、30px 行高 | 管理面板/高频操作 | 与既有 960x540 规格最契合，但需机主确认不是"上一次被否的深色 Linear"换皮 |
| B 浅色高留白 | 白底、弱阴影、较大行距 | 展示型、低密度 | 在 960x540 里容易损失信息密度 |
| C 游戏化 HUD | 高对比、霓虹、扫描线 | 游戏内氛围 | 长期阅读疲劳，性能装饰项多 |

三条方向共用同一套 token 骨架，换方向只换变量值，不换组件结构。**本轮 demo 用的是 A 的基线色板，
仅作候选样张**；机主拍板后应把 02 文档的 token 原样灌入，而不是继续在样张上微调。

### 3.4 中文与 175% 缩放

- 中文层级靠字号/颜色/间距，不靠 500/600 字重（Windows 上微软雅黑只有 400/700 两个真实字重）。
- 175% 缩放下 1px 描边落在 1.75 设备像素上会被抗锯齿冲淡: 装饰线可以淡，功能边界要提到 3:1 对比度。
- 本轮实测面板内 dpr=1，所以 1px 就是 1 物理像素；这条在真机上比 175% 网页场景更"实"。
- 中文输入法在 CEF 里的行为未验证（见 01 文档待测项）；输入密集场景先留混合方案预案。
---

## 4. 真机性能：数字与解读

### 4.1 主表

来源: run_20261018_011527。无边框窗口 2560x1600，engine 自报 2560x1600，Ultra ULX 已移出 addons
（该轮 env 未记录 ulx_loaded；013636 起记录为 false），gm_flatgrass 出生点，fps_max=0；
每用例预热 120 帧、采样 600 帧。相对基线按用例在时间轴上的位置线性插值；行序即执行顺序，
backdrop_small 在 backdrop_static 之前。

| 用例 | DOM 节点 | 动画数 | mean ms | p50 | p95 | 相对基线 mean | 相对 p50 | 相对 p95 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline_start | - | - | 8.34 | 8.31 | 11.06 | 0.00 | 0.00 | 0.00 |
| blank | 9 | 0 | 8.46 | 8.40 | 10.71 | +0.13 | +0.10 | -0.34 |
| static_small | 310 | 0 | 8.35 | 8.27 | 10.81 | +0.02 | -0.02 | -0.23 |
| static_2000 | 2010 | 0 | 8.35 | 8.16 | 11.14 | +0.02 | -0.12 | +0.11 |
| static_5000 | 5010 | 0 | 8.35 | 8.27 | 10.73 | +0.02 | -0.01 | -0.29 |
| static_10000 | 10010 | 0 | 8.33 | 8.16 | 10.85 | 0.00 | -0.11 | -0.17 |
| anim_transform | 2051 | 40 | 9.65 | 10.29 | 14.68 | +1.33 | +2.03 | +3.67 |
| anim_opacity | 2051 | 40 | 9.76 | 10.62 | 14.87 | +1.44 | +2.37 | +3.87 |
| backdrop_small | 35 | 24 | 9.22 | 7.45 | 16.16 | +0.90 | -0.80 | +5.17 |
| backdrop_static | 35 | 0 | 8.34 | 8.16 | 11.19 | +0.03 | -0.08 | +0.21 |
| backdrop_full | 11 | 1 | 9.23 | 8.41 | 15.65 | +0.93 | +0.18 | +4.67 |
| bg_conic_transform | 10 | 1 | 9.39 | 10.00 | 14.53 | +1.09 | +1.77 | +3.57 |
| bg_conic_paint | 10 | 1 | 10.12 | 10.95 | 15.05 | +1.82 | +2.73 | +4.10 |
| filter_blur_anim | 11 | 1 | 11.99 | 13.09 | 16.95 | +3.70 | +4.88 | +6.00 |
| list_full_2000 | 8010 | 0 | 8.43 | 8.21 | 11.46 | +0.14 | +0.02 | +0.52 |
| list_virtual_2000 | 116 | 0 | 8.41 | 8.23 | 11.46 | +0.12 | +0.04 | +0.53 |
| hidden_anim | 2051 | 40 | 8.66 | 8.47 | 11.84 | +0.38 | +0.29 | +0.92 |
| baseline_end | - | - | 8.28 | 8.18 | 10.91 | 0.00 | 0.00 | 0.00 |

基线均值: baseline_start 8.34 ms, baseline_end 8.28 ms, 平均 8.31 ms (约 120 fps)。
静态用例的相对差值全部落在 +/-0.15 ms 内，这是本机噪声地板；小于 0.2 ms 的差异不要当结论。

### 4.2 解读

1. **静态 DOM 不付每帧成本。** 从 9 个节点到 10,010 个节点，mean/p50 的变化都在噪声内
   (+0.00 到 +0.02 ms)。节点数的代价在首次布局、内存和滚动重绘，不在“画面上挂着一个面板”这件事上。
   这条直接推翻了“超过 2000 节点必然掉帧”的旧说法；旧说法描述的是“滚动/重绘/动画时的节点”，不是静态挂载。
2. **动画按“同时运动的元素数”收费。** 40 个 transform 动画 mean +1.33 ms、p50 +2.03、p95 +3.67；
   opacity 同量级（mean +1.44、p95 +3.87）。在 120 fps 基线下，+1.3 ms 约等于掉到 104 fps，
   p95 +3.7 ms 说明尾部帧更慢（是否周期性未测）。动画预算应按“同时动画元素数”控制，而不是按总节点数。
3. **毛玻璃的代价取决于背后内容是否每帧变化，本轮无法把“玻璃”与“背后动画”完全拆开。**
   同一张 240x160 卡片：背后静态时 +0.03 ms（结果被缓存）；背后动画时 mean +0.90、p95 +5.17 ms。
   控制用例（013636，早期用例受失焦干扰，只看同批控制用例）：动画背景不加玻璃 +1.43 mean、
   加玻璃 +3.51；静态背景加不加玻璃都在 +0.5 左右；全屏静态 conic + 玻璃 +0.32。
   方向性结论是“贵的是背后动画 + 玻璃的每帧重算”，精确系数需要一次无失焦对照重测。
   backdrop_small 的 p50 为负（-0.80）只说明分布右尾变重，不能证明双峰或周期性（未验证）。
4. **全屏毛玻璃和全屏动画渐变同一档。** backdrop_full +0.93 mean / +4.67 p95；conic 旋转 +1.09 mean，
   conic 每帧重绘 +1.82 mean。全屏类效果都在 1-2 ms 量级，240x160 的小卡片在 0.9 ms 量级，
   全屏与 240x160 小卡片的 mean 几乎相同（0.93 vs 0.90），说明成本不只由面积决定，
   还取决于背后是否每帧重算、动画/滤镜元素数量。
5. **全屏 filter: blur 是本轮最贵项。** 11.99 ms 均值（83.4 fps），相对基线 +3.70 mean / +4.88 p50 / +6.00 p95。
   默认禁止全屏滤镜动画；静态小面积滤镜也要先测。
6. **隐藏面板仍有残余成本。** hidden_anim 在采样前隐藏面板，仍为 +0.38 mean / +0.92 p95。
   引擎侧确实不画了（VGUI 不可见就停止 Paint），最可能的原因是页面里的 40 个 CSS 动画仍在
   CEF renderer 里跑；本轮没有单独采 renderer CPU 来证明这一点，属于按机制的推断。
   无论原因，结论一致：隐藏必须配合页面侧 visibilitychange 暂停，不能只靠 SetVisible(false)。
7. **2000 行全量 DOM 与虚拟化的每帧成本无差别。** list_full_2000 (8,010 节点) 与 list_virtual_2000 (116 节点)
   的相对差分别是 +0.14 / +0.12 mean，差值在噪声内。虚拟化的收益在滚动重绘、内存和更新成本，
   本次没有测滚动，所以报告不能把“2000 行必须虚拟化”写成每帧收益；它仍是工程上正确的选择（内存与滚动）。
8. **把毫秒换成帧率。** 新 fps = 1 / (1/基线fps + 新增ms/1000)。基线 120 fps 时：
   +0.9 ms -> 108 fps；+1.4 ms -> 102 fps；+3.7 ms -> 83 fps。UI 成本超过 1 ms 就开始掉出 100 fps 档，
   这也是为什么本报告把“每帧 +1 ms”当作常驻 UI 的实际上限。

### 4.3 交叉验证与作废数据

- run_20261018_005659（原生全屏 2560x1600，ULX MOTD 未禁用）：基线 mean 10.13/9.53 ms；
  transform mean +1.57、p50 +2.86、p95 +3.63；滤镜 +2.98 mean。大类排序与主证据一致
  （滤镜最贵、静态免费），但个别项名次不同（例如该轮 conic_transform 高于 transform），
  不能写成“排序一致”。该轮说明“基线里已有另一个 DHTML 面板时，新增面板的边际成本仍按效果类型收费”。
- run_20261018_010209（1280x720 窗口）：基线 3.01/2.78 ms；filter +1.67、backdrop_full +1.56、
  backdrop_small +1.45、transform +0.60、conic_transform +0.84、conic_paint +0.65、opacity +0.37。
  排序与 2560x1600 主证据不同（小分辨率下模糊占比更高），只作方向性参考，不作数字来源。
- run_20261018_013636（22 用例，含玻璃控制项）：env 记录 ulx_loaded=false；早期用例被失焦污染
  （static 的 p95 到 48 ms），不能用于成本表；同批控制用例只在 4.2 第 3 条作方向性引用。
- 29.01 ms 的异常样本在 run_20261018_010541 的 backdrop_full；010818 只有 5 个用例、没有 backdrop_full
  （该轮最大是 static_5000 的 26.54 ms）。两轮都因分辨率/失焦作废，不进入结论。

### 4.4 内存与生命周期观察

- 18 个用例、约 2 分钟的连续创建/销毁面板过程中，renderer WorkingSet 起点约 207 MB、峰值 300 MB；
  主进程起点约 1143 MB、终点 1273 MB（+130 MB）；utility 稳定在 53.8 MB。
  主进程这 130 MB 的增量没有隔离原因（场景加载、CEF 材质、Lua 分配都可能），因此只能说
  “renderer 未观察到单调增长”，**不能**据此排除泄漏；长时开合测试仍未做。
- #5011 的 resize 泄漏与 #6882 的反复开关崩溃在本轮没有复现（因为我们不 resize、不反复开关同一个面板），
  它们仍是设计期必须规避的约束，而不是“实测已解决”。
- 面板关闭后 CEF 进程不会退出（它随游戏主菜单常驻），所以“关闭面板”释放的是材质与渲染目标，
  不是整个 CEF；不要用“关闭面板”来回收 CEF 的常驻内存。

---

## 5. 架构与实现（可复制）

### 5.1 单面板 + 内部路由

- 游戏侧只维护一个 DHTML 面板，固定 960x540，创建一次；模块切换在页面内完成，不重建面板。
- 模块用“挂载/卸载”而不是“一直堆 DOM”：切页时卸载旧模块的 DOM 与事件，常驻外壳不动。
- 面板隐藏时保留页面（避免重新加载），但由 JS 暂停动画与定时器（见 4.2 第 6 条）。
- 分辨率变化：销毁整个面板再重建，不调用 SetSize（#5011）。缩放需求用页面内 transform: scale。

### 5.2 异步桥协议

JS -> Lua：

    zzBench.call("op", jsonString)

Lua -> JS：

    html:QueueJavascript("window.App.onData({...})")

协议字段建议：op、id、payload。JS 侧维护 pending map 与超时；Lua 侧收到后按 op 分发，
把结果用 QueueJavascript 推回，而不是依赖返回值。本机实测 AddFunction 的返回值没有回到 JS
（wiki 声称 x86-64 可回传，本机未复现），所以协议必须按异步设计。

回调在游戏主线程执行：一次回调里不要做重活，不要在回调里遍历大表再序列化；
大批量数据在 Lua 侧一次 TableToJSON、一次 QueueJavascript 注入，JS 侧一次解析。

### 5.3 数据推送与虚拟化

- 批量优先：服务端/游戏侧攒事件（0.5 秒窗口），一次压缩推送；实时数字单独走小消息（1 秒一次）。
- net 消息上限 65,533 字节；util.Compress 后可提升约 50 倍（旧项目实测线索，本项目未重测网络层）。
- 列表：可视区渲染 + 2 行预渲染；滚动时只更新变化的行，不重建整表。
- 搜索/过滤在 JS 侧做，避免每敲一个字符过一次桥。

### 5.4 生命周期清单

1. 面板创建一次，固定尺寸。
2. 不 resize；分辨率变化销毁重建。
3. 不反复创建/销毁同一个面板（#6882）。
4. 隐藏时 JS 暂停动画/定时器（实测残余 0.38 ms）。
5. 首次 JS 注入放在 OnDocumentReady；RunJavascript 不会等 DOM。
6. 关闭前清理 JS 定时器、事件监听、图片对象。
7. 不内嵌 YouTube/mp4（CEF 86 不支持或已知问题）。

### 5.5 输入与降级

- DHTML 的鼠标/键盘由 VGUI 转发，滚轮/焦点/快捷键有已知缺陷；输入密集处要实测。
- 中文输入法在 CEF 里的行为未验证（#6530/#6529）。封禁理由、公告编辑这类场景，
  预留“HTML 外壳 + VGUI 输入框”的混合方案；不要等到上线才发现中文打不进去。
- MakePopup 会抢焦点与鼠标；非交互展示不要 MakePopup。

### 5.6 资源与兼容闸

- 所有资源走 asset://，必须是本地文件；不能 fetch、不能 ES modules、不能 CDN。
- 图标用内联 Lucide SVG；字体用系统字体或本地 woff2；中文 400/700 两档。
- 静态兼容闸（demo/check-compat.mjs）扫描 color-mix、:is、:where、:has、@container、aspect-ratio、
  裸 inset、裸 mask-image、-webkit-backdrop-filter、外部 src/href、fetch、ES module 等模式，0 违规才放行。
- 能力探针（本机 2026-10-14）记录 backdrop-filter 无前缀可用、mask 必须 -webkit- 前缀；
本轮没有单独重验这两条（demo 游戏内截图未打开毛玻璃卡片），引用时按“旧探针记录”对待。

### 5.7 测量与门禁

- bench addon 在真机跑固定用例，先验证 engine 分辨率，再采样；分辨率不对直接中止。
- 每次运行保留 results.json、process_samples.csv、console.log、showcase 截图与有效性说明。
- 任何“这一版性能如何”的说法必须能追到某次 run 目录；追不到就是没测。

---

## 6. 960x540 demo

### 6.1 构成与实测

- 单文件 demo/ui/index.html，自包含 HTML/CSS/JS 与内联 Lucide 图标，无框架、无构建、无网络依赖。
- 六区域几何与机主规格逐项相等（5,5,950x30 / 5,40,165x405 / 175,40,780x30 / 175,75,780x425 / 5,450,165x50 / 5,505,950x30），
  页面无滚动溢出。
- 1000 行数据只渲染 13 行，整页 DOM 620-627 节点；默认动画数 0（动态背景默认关闭）。
- 唯一毛玻璃是 236x150 的小卡片（backdrop-filter: blur(14px)），全屏不使用。
- 交互断言（空状态、分页、导航、开关、主题切换、reduced-motion）全部通过，console 错误 0，外部请求 0。
- 浏览器截图 3 张（960x540，Edge 155）；游戏内截图 1 张（2560x1600 真全屏，CEF 86）。

### 6.2 游戏内证据

run_20261018_011527/shots/ingame-showcase.png：2560x1600 无边框全屏、非空白；
960x540 面板居中，中文、表格、状态栏、图标全部正常；面板内 dpr=1、视口 960x540 由同环境 bench 页面回传推断
（demo 页本身没有 ready 桥，截图不暴露 dpr）。
它证明 demo 在真实 GMod CEF 86 里不是“浏览器里好看、游戏里崩”，而是能 1:1 渲染。

### 6.3 边界

- 浏览器截图来自 Edge Chromium 155，不是 CEF 86；CEF 86 的最终证据只有游戏内截图与兼容闸。
- demo 的色板是候选方向 A 的基线，不代表机主已拍板；方向 B/C 只存在于 02 文档。
- demo 没有接真实 Lua 数据；桥协议样例在 5.2，接入工作另算。

---

## 7. 落地清单

### 7.1 默认配置

| 项 | 值 | 依据 |
|---|---|---|
| 载体 | 单实例 DHTML，固定 960x540 | 本报告 2/4 节 |
| 动画 | transform/opacity，同时 <= 30 个 | 实测 40 个约 +1.3 ms |
| 毛玻璃 | 默认关；小面积静态、可关闭 | 实测静态 +0.03、动态 +0.90/p95 +5.17 |
| 全屏背景动画 | 禁止 | 实测 +1.09 到 +1.82 ms |
| filter: blur | 不做动画，只做小面积静态 | 实测 +3.70 ms |
| 列表 | 可视行渲染；大数据量虚拟化 | 2000 行静态无每帧差，但内存/滚动不同 |
| 隐藏 | JS 暂停动画与定时器 | 实测隐藏仍 +0.38 ms |
| 桥 | 异步、批量、事件驱动 | 返回值本机未复现 |
| 字体 | 2 家族 3 字重以内，本地 | 02/03 文档 |
| 缩放 | 不改面板尺寸，页面内 scale | #5011 |

### 7.2 必须遵守的 12 条

1. 面板固定尺寸，不 resize。
2. 不反复创建/销毁面板。
3. 动画只动 transform/opacity。
4. 全屏不用 backdrop-filter/filter blur。
5. 小面积毛玻璃给关闭开关。
6. 隐藏时 JS 主动暂停。
7. 首次注入等 OnDocumentReady。
8. 桥异步、批量、回调不做重活。
9. 长列表虚拟化，滚动只更新变化行。
10. 所有资源本地，无 CDN/fetch/ES modules。
11. 用静态兼容闸挡住 CEF 86 不支持的特性。
12. 性能结论必须能追到一次 run 目录。

### 7.3 待机主拍板

1. 视觉方向 A/B/C（02 文档给全 token）。
2. 毛玻璃是否作为卖点（保留则接受面积/静态约束）。
3. 中文输入方案（DHTML 还是混合 VGUI 输入框）。

### 7.4 下一步建议

- 补测滚动与更新成本：list_full 静态无差，但滚动/搜索/分页的真实开销未测。
- 补测桥吞吐：每秒 100/500/1000 次 AddFunction 回调对游戏帧时间的影响。
- 补测 resize 泄漏：按 #5011 的最小复现，量化“差多少像素漏多少 MB”。
- 补测中文 IME、焦点、滚轮在 DHTML 里的真实表现。
- 长时内存：连续开合 1 小时，看 renderer 是否单调增长。

---

## 8. 复现

### 8.1 命令

    # 真机基准（无边框 2560x1600，分辨率门禁，截图校验）
    powershell -File tools/run-bench.ps1 -ForceCloseIdle

    # 冒烟（3 个用例，约 2 分钟）
    powershell -File tools/run-bench.ps1 -Smoke -ForceCloseIdle

    # 浏览器侧检查（bench 页面 + demo）
    node tools/check-pages.mjs

    # demo 的 CEF 86 静态兼容闸与截图断言
    node demo/check-compat.mjs
    node demo/shot.mjs

    # 截图卫生
    node ../_shared/check-shot-hygiene.mjs .

    # 基线插值成本表（run 名可相对 bench/results）
    node tools/analyze-bench.mjs bench/results/run_20261018_011527

### 8.2 文件地图

| 路径 | 内容 |
|---|---|
| bench/addon/ | GMod 基准 addon（Lua） |
| bench/pages/ | 18 个用例的测试页面 |
| bench/results/ | 每次运行的原始数据与有效性记录 |
| tools/run-bench.ps1 | 启动、分辨率门禁、采样、截图、收集 |
| tools/capture-window.ps1 | 2560x1600 全屏窗口截图与尺寸校验 |
| tools/analyze-bench.mjs | 基线插值后的成本表 |
| demo/ui/index.html | 960x540 现代 UI 样例 |
| research/01,03 | 渲染层与性能模型（外部来源 + 待测清单） |
| research/02,04 | 视觉语言与 CSS 配方 |

### 8.3 主要来源

- GMod wiki DHTML: https://wiki.facepunch.com/gmod/DHTML
- GMod wiki HTML: https://wiki.facepunch.com/gmod/HTML
- Facepunch issue #5011: https://github.com/Facepunch/garrysmod-issues/issues/5011
- Facepunch issue #6882: https://github.com/Facepunch/garrysmod-issues/issues/6882
- Chromium GPU compositing: https://www.chromium.org/developers/design-documents/gpu-accelerated-compositing-in-chrome/
- MDN backdrop-filter: https://developer.mozilla.org/en-US/docs/Web/CSS/backdrop-filter
- MDN will-change: https://developer.mozilla.org/en-US/docs/Web/CSS/will-change

完整 56 条外部 URL（另含本机证据记录与访问状态）见 research/sources.md。