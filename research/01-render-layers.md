# 01 渲染层选型：Derma / DHTML(CEF) / 混合 / HTML 贴图

日期: 2026-10-18
范围: Garry's Mod 13 x86-64 (Steam 版), Windows, CEF 86 (Chromium 86.0.4240.198)
作者: cef-researcher (task-1)
配套: research/03-performance-model.md (成本与预算), research/sources.md (全部来源)

证据等级标注:
- [本机实测] 2026-10-18 在本机读取/采集到的值, 附命令或路径
- [文档] 官方 wiki / Chromium 文档 / MDN / caniuse, 附 URL
- [未验证] 有线索但本机未测, 或外部说法未在本机复现; 一律列入待测清单

---

## 0. 结论先行

1. 目标形态 (960x540 悬浮管理面板, 现代视觉, 不吃性能) 应走 **单实例 DHTML/CEF 面板**:
   现代 CSS 全部在 CEF 里实现, 游戏主线程只承担面板绘制/贴图更新和桥回调, 这部分可以做到很小。
2. DHTML 的三个硬成本必须在设计期锁死: **面板只创建一次且不再 resize** (issue #5011 泄漏),
   **不反复创建销毁** (issue #6882 长时崩溃), **重效果只放在小面积且不常驻动画**。
3. 输入/IME 是 DHTML 的真实短板。中文输入、文本框、组合键要按"混合路线"做预案:
   HTML 外壳 + 关键 VGUI 部件 (或至少用浏览器内自绘输入 + 兜底), 见 1.3。
4. HTML 贴图 (GetHTMLMaterial) 只适合世界内屏幕/展板, 不适合 HUD 与管理面板:
   它没有现成输入通道, 且每块屏幕都要一个面板 + 材质 + 渲染目标。
5. 四种路线不是互斥的: 推荐 "DHTML 主面板 + Derma 兜底控件 + (可选) 世界内 HTML 贴图"。

路线选择决策树 (先问用途, 再谈视觉):

1. 只是 HUD / 简单列表 / 输入框 -> Derma, 不要引入 CEF 进程成本。
2. 要现代排版/动效, 但以展示为主 -> 单实例 DHTML 面板。
3. 管理面板且中文输入密集 (搜索/封禁理由/公告) -> DHTML 外壳 + VGUI TextEntry 混合。
4. 要放到世界里 (电视/展板/车辆屏幕) -> HTML 贴图 (GetHTMLMaterial), 交互另做。
5. 同一用途不要混用多条路线; 混合只在"某类输入控件"这个粒度上使用。

一页对比 (细节见第 1 节):

| 路线 | 表现力上限 | 单帧成本落点 | 启动/常驻成本 | 输入 | 缩放/DPI | 适合 |
|---|---|---|---|---|---|---|
| Derma/VGUI | 低: 无 CSS, 无毛玻璃/渐变/圆角阴影体系 | 游戏主线程 (Lua Paint + VGUI 绘制) | 无额外进程; 内存小 | 原生, 可靠 | VGUI 像素坐标, 需自行适配 | HUD, 简单菜单, 输入框, 兜底 |
| DHTML/CEF | 高: Chromium 86 的 HTML/CSS/JS | CEF renderer 进程 + 游戏主线程贴图/桥 | 常驻 renderer + network utility 进程; 每面板一个材质+渲染目标 | VGUI 转发, IME/快捷键有已知缺陷 | CSS px -> 设备像素受 device-scale-factor 影响, 实测 dpr 待定 | 管理面板, 计分板, 菜单, 复杂布局 |
| 混合 (HTML 外壳 + VGUI 关键件) | 高, 但接缝处受 VGUI 限制 | 两者相加, 且有两套事件 | 同上 + VGUI | 各取所长, 但坐标/焦点同步成本 | 两套坐标需换算 | 中文输入密集的管理面板 |
| HTML 贴图 (GetHTMLMaterial / 世界内屏幕 / 3D2D) | 高 (同 CEF), 但不可交互或需自建 | 游戏主线程每帧 UpdateHTMLTexture + 贴图拷贝 | 每块屏幕: 面板+材质+渲染目标, 泄漏风险叠加 | 无, 需自建射线/按键映射 | 材质分辨率自定, 与屏幕缩放解耦 | 电视/展板/告示牌, 非 HUD |

---

## 1. 四条路线逐条

### 1.1 Derma / VGUI

- 能力上限: 纯 VGUI 绘制。能做布局、贴图、字体、渐变 (表面材质有限)、动画 (每帧 Lua Paint 或 Derma 动画库)。
  没有 CSS 的 filter/backdrop-filter/mask/阴影体系; 圆角、半透明、毛玻璃要么用预渲染贴图, 要么做不出来。
- 典型用途: HUD、简易菜单、输入框、下拉、提示气泡; 以及作为 DHTML 的兜底控件。
- 启动与常驻成本: 无额外进程; 面板本身只占 Lua 表与 VGUI 对象。
  但 **动画在游戏主线程**: 任何逐帧变化的 Derma 效果都会直接挤占游戏帧预算, 这是它和 DHTML 最大的成本差异。
- 输入与缩放: 原生输入, 焦点/IME/快捷键由引擎处理, 是四条路线里最可靠的。
  坐标是 VGUI 像素 (ScrW/ScrH 体系)。GMod 主进程是 per-monitor DPI aware
  ([本机实测] 2026-10-18 用 Shcore GetProcessDpiAwareness 查到 DPI_AWARENESS=2), 所以 Windows 不会
  把 175% 缩放强行应用成位图放大; 若游戏以 2560x1600 运行 (未验证), 960x540 的面板约占宽度的 37.5%。
  VGUI 尺寸与屏幕像素的关系仍需用 ScrW/ScrH 在游戏内确认 (待测 A3), 不能假设 1 VGUI 单位 = 1 物理像素。
- 已知缺陷: 视觉上限低 (2008 年风格); 字体在非整数缩放下发虚; 复杂半透明/阴影要预烘焙;
  大量面板逐帧重绘时 Lua 开销线性上升。

### 1.2 DHTML / CEF 面板

- 能力上限: 完整 Chromium 86 渲染。HTML/CSS/JS、Web Animations、canvas 2D、内联 SVG、woff2、
  localStorage、IntersectionObserver/ResizeObserver 都可用 (本机 2026-10-14 探针, 见
  D:/程序/harness远程/ultra-ulx-4x-体检/design-skills/techniques/gmod-cef-capabilities.md)。
  不支持: color-mix / :is / :where / :has / CSS nesting / @container / aspect-ratio / 裸 inset / 裸 mask-image
  (同一探针; 完整表与用法见 style-researcher 的 02/04 文档)。
- 典型用途: 管理面板、计分板、复杂菜单、MOTD、设置页; 任何需要现代排版与动效的地方。
- 启动与常驻成本:
  - 进程: 游戏启动时 CEF 已经起来 (主菜单本来就是 asset://garrysmod/html/menu.html 的 CEF 页面),
    本机观察到 main 进程之外有 1 个 renderer + 1 个 network utility (见第 3 节, [本机实测])。
  - 内存 (快照): renderer 进程 WorkingSet 128.9 MB / Private 47.6 MB; utility 进程 53.3 MB / 12.9 MB。
    这是 2026-10-18 00:43 单一时刻的快照, 当时页面内容未受控, 只能当量级参考, 不能当基线。
  - 每个 DHTML 面板还会创建自己的 HTML 材质与渲染目标, 且引擎不主动释放 (issue #5011 评论, 见 4.1)。
  - 首个面板通常**不会新起进程**: CEF 已随主菜单启动, 打开面板的成本主要是创建 browser 实例 +
    HTML 材质 + 渲染目标 + 首次页面解析/光栅; 这部分的具体耗时 (首次打开延迟) 仍待测。
    反过来, 若把面板销毁再重建, 每次都要重付这部分成本, 且叠加 #6882 的崩溃风险。
- 输入与缩放: 鼠标/键盘由 VGUI 面板转发进 CEF; 滚轮、焦点、快捷键都有已知缺陷 (见 4.2)。
  缩放由 Chromium 的 device scale factor 控制: 本机 renderer 命令行带 --device-scale-factor=1.75,
  但旧探针记录的页面 devicePixelRatio 为 1, 两者矛盾, 必须重测 (待测 A1/A2)。
- 已知缺陷: resize 内存泄漏 (#5011), 反复创建/销毁后崩溃 (#6882), IME 不可见 (#6530),
  CompositionEvent 缺失 (#6529), 表单行为异常 (#5878), 点击事件在部分框架下不触发 (#4930),
  非 QWERTY 键盘输入异常 (#4414), 符号键返回 0 (#3543), mp4 不支持 (#3148), YouTube 视频不支持 (#5644)。
  详见 4.2 与 research/sources.md。

### 1.3 混合 (HTML 外壳 + 关键 VGUI 部件)

- 能力上限: 视觉仍由 HTML 决定; VGUI 只补 DHTML 不可靠的部分 (中文输入框、组合键、原生文件对话框、下拉)。
- 典型用途: 需要大量中文输入的管理面板 (封禁理由、公告编辑、搜索框);
  或需要与游戏内实体选择器 (Entity 选择器、玩家选择器) 联动的界面。
- 启动与常驻成本: DHTML + VGUI 相加; 每个 VGUI 覆盖件都要跟随 HTML 布局坐标, 改布局时两处同步。
- 输入与缩放: 优点是可以把 IME 密集控件交给原生 VGUI TextEntry (IME 可靠);
  代价是焦点在两套系统间切换, 坐标要换算 (HTML css px 与 VGUI px, 且受 dpr 影响), z 序要保证 VGUI 在 CEF 面板之上。
- 已知缺陷: 接缝明显 (字体、行高、颜色、动效曲线不一致); 覆盖件位置在面板移动/resize 时要重算;
  两套事件可能同时响应 (点击穿透/重复触发); 全屏面板上 VGUI 子面板的 DPI 与 HTML 不一致。

### 1.4 HTML 贴图 (GetHTMLMaterial / 世界内屏幕 / 3D2D)

本机可确认的 API (来自 x86-64 client.dll 的引擎方法名表, [本机实测]):
Panel:GetHTMLMaterial, Panel:UpdateHTMLTexture, Panel:SetHTML, Panel:OpenURL, Panel:RunJavascript, Panel:IsLoading。

名称核对: 引擎二进制里 **没有 CreateHTMLMaterial 这个符号** (client.dll / menusystem.dll / engine.dll / libcef.dll
均未找到, [本机实测] 2026-10-18)。社区教程里的 HTML 贴图路线实际由 GetHTMLMaterial + UpdateHTMLTexture 完成;
不要照抄写着 CreateHTMLMaterial 的旧代码。

- 机制: 创建一个 DHTML/HTML 面板 (可以不显示在屏幕上), 通过 Panel:GetHTMLMaterial() 拿到
  材质 (名字形如 __vgui_texture_N), 再把材质贴到实体/模型/3D2D 平面上。
  面板不可见时不会自动刷新材质, 需要每帧在 GM:PreRender 里调 Panel:UpdateHTMLTexture() ([文档] wiki)。
- 能力上限: 与 CEF 相同, 但 **交互要自建**: 世界内屏幕没有现成的鼠标事件, 需要用射线 + 屏幕坐标
  反算成页面坐标, 再通过 QueueJavascript 注入点击/滚动。
- 典型用途: 电视、告示牌、排行榜展板、车辆屏幕; 不适合 HUD 和管理面板。
- 启动与常驻成本: 每块屏幕 = 1 个面板 + 1 份 HTML 材质 + 1 个渲染目标;
  面板隐藏时每帧还要 UpdateHTMLTexture (游戏主线程 + 贴图拷贝)。多屏幕时成本线性叠加,
  且 #5011 的泄漏按面板计, 屏幕越多越明显。
- 输入与缩放: 无原生输入 (见上); 材质分辨率可与屏幕实际像素解耦, 但放大后会糊。
- 已知缺陷: 无输入; 面板不绘制时必须手动刷新; 材质/渲染目标不释放 (issue #5011);
  屏幕多时与 DHTML 面板共享同一个 renderer 进程, 所有页面共用一个 Blink 主线程 (单 renderer 观察见第 3 节, 待测 B4)。

---

## 2. DHTML API 事实核对

核对方法 (三条独立证据):
1. 官方 wiki 页面 (URL 逐条给出)。
2. 本机 64 位引擎二进制的方法名表: E:/Steam/steamapps/common/GarrysMod/bin/win64/client.dll
   与 menusystem.dll 中的 ASCII 字符串 (方法名注册表), [本机实测] 2026-10-18。
3. 本机出货 Lua: E:/Steam/steamapps/common/GarrysMod/garrysmod/lua/vgui/dhtml.lua,
   4113 字节, 与 GitHub master 版本同长 ([文档] GitHub; 本机 DNS 拦截 github.com, 通过
   jsdelivr 镜像读取 https://cdn.jsdelivr.net/gh/Facepunch/garrysmod@master/garrysmod/lua/vgui/dhtml.lua)。

### 2.1 方法总表

"是否存在"指 CEF 86 x86-64 出货版本; 证据栏的 W=wiki, B=本机二进制字符串, L=本机 dhtml.lua。

| 方法/事件 | 是否存在 | 证据 | 行为与限制 |
|---|---|---|---|
| vgui.Create("DHTML") | 是 | L (derma.DefineControl, 基类 HTML), W | 基类是 HTML 面板; 默认 SetAllowLua(false), SetScrollbars(true) |
| OpenURL(string) | 是 | W (Panel:OpenURL), B (client.dll 含 "Panel:OpenURL external URLs blocked by -disablehttp launch parameter" 与 "RequestOpenURL"; menusystem.dll 亦含 OpenURL) | 只接受 http:// https:// asset:// about:blank chrome://credits/; 禁止 .exe/.bat/.dll/.zip/.mp3/.swf 结尾 |
| SetHTML(string) | 是 | W (Panel:SetHTML), B (client.dll, menusystem.dll 方法表) | 直接设置页面 HTML; 相对路径/资源用 asset://; 页面脚本在解析时执行 |
| RunJavascript(string) | 是 | W (Panel:RunJavascript), B | 立即注入; **Chromium 不像 Awesomium 那样等文档就绪**, 页面未就绪时注入会操作空 DOM; 返回 nil |
| QueueJavascript(string) | 是 | W (DHTML:QueueJavascript), L | 队列版注入; 无返回值; 不可见时 Think 不跑 => 队列不处理; 背后调用 RunJavascript |
| Call(string) | 是 | W (DHTML:Call), L | QueueJavascript 的别名, 同一实现 |
| AddFunction(lib, name, callback) | 是 | W, L (NewObject/NewObjectCallback + OnCallback) | **必须在文档完全加载后调用**; 创建 JS 侧 lib.name; JS 调用时把参数传给 Lua callback |
| OnCallback(lib, name, args) | 是 | W (HTML:OnCallback), L | 引擎回调入口; 覆写即接管 AddFunction 的分发; 返回 true 抑制默认动作 (该返回值语义来自第三方 LuaLS 元数据, 未在官方 wiki 原文核对) |
| SetAllowLua(bool) / GetAllowLua() | 是 | W, L (m_bAllowLua) | 默认 false; 开启后允许页面用 console.log("RUNLUA:<lua code>") 执行客户端 Lua (RunString) |
| ConsoleMessage(msg,file,line,severity) | 是 | W (HTML:ConsoleMessage), L | console.* 进入游戏控制台; 覆写会关闭默认打印; 旧式 RUNLUA 也走这里 |
| OnDocumentReady(url) | 是 | W (HTML:OnDocumentReady) | DOM 建好时触发; 官方原话 "You can run JavaScript in here"; 首次注入 JS 的正确时机 |
| OnFinishLoadingDocument(url) | 是 | W (HTML 面板事件表) | 页面成功加载完成; 比 OnDocumentReady 晚, 适合加载资源后收尾 |
| OnBeginLoadingDocument(url) | 是 | W | 开始加载 |
| OnChangeTitle / OnChangeTargetURL / OnChangeAddressBar / OnChildViewCreated | 是 | W | 标题、悬停链接、地址栏、弹窗/新窗口事件 |
| IsLoading() | 是 | W (Panel:IsLoading), B, L | Chromium 下只在根文档未就绪时为 true; 页内图片/iframe 加载不会暂停渲染 |
| GetScrollbars()/SetScrollbars() | 是但已废弃 | W (标注 Broken) | 用 CSS overflow 代替 |
| GetHTMLMaterial() | 是 | W (Panel:GetHTMLMaterial), B | 返回面板的 HTML 材质 (__vgui_texture_N); 仅对完全加载的 HTML/DHTML 面板有效 |
| UpdateHTMLTexture() | 是 | W (Panel:UpdateHTMLTexture), B | 强制刷新面板材质; 面板不可见时用它, 建议在 GM:PreRender 调用 |
| Refresh/StopLoading/GoBack/GoForward/GoToHistoryOffset | 是 | B (方法名表) | 导航控制; 管理面板一般用不到 |
| AddText/Exec/SetOpenLinksExternally/KillFocus | 是 | B | 旧 API/边缘 API; 文档缺失, 不要依赖 |
| NewYoutube | 否 (未找到) | W 404, B 无该字符串, 本地 Lua 无 | 网上提到的 NewYoutube 在本机出货版本中查不到; 不要使用; 若确需视频, 先试 webm/ogg, mp4/m4a 已知不支持 (#3148) |

补充: "HTML" 面板类型 (Awesomium 时代) 在 Windows x64 上已被 CEF 取代 ([文档] HTML_Web_Engine:
"Since 2025, GMod is using CEF 86 on all supported platforms and branches ... Windows (all branches) CEF 86")。
因此 HTML 与 DHTML 在 Windows x64 上共用同一个 Chromium 渲染栈, DHTML 多了与 Lua 通信的 Lua 层。

### 2.2 JS -> Lua 通道

1. AddFunction 回调 (主通道): JS 调 lib.name(args) -> CEF IPC -> 游戏进程 HTML:OnCallback -> dhtml.lua
   查表 -> 执行 Lua callback。参数从 JS 值映射为 Lua 值; Vector/Player 等 userdata 在 JS 侧是 undefined。
   回调在游戏主线程执行, 所以回调里做重活 = 掉帧。
2. 返回值: Lua callback 的返回值 **不会** 同步返回给 JS。x86-64 分支支持"把 JS 函数当最后一个参数传进来"
   (例: gmod.test('x', console.log)), 由引擎在 Lua 返回后异步回调该 JS 函数 ([文档] wiki DHTML:AddFunction
   原文与 issue #3995 评论)。这是唯一的 Lua -> JS 返回值通道。
3. RUNLUA 通道: SetAllowLua(true) 后, console.log("RUNLUA:..." ) 在客户端执行 RunString (L 源码可见)。
   这等于给页面任意 Lua 执行权; 只对本地可信页面开启。
4. console 通道: console.log/warn/error -> ConsoleMessage -> 游戏控制台; 可当低带宽日志, 不能当数据通道。

### 2.3 Lua -> JS 通道

- QueueJavascript / RunJavascript: 只接受字符串, 没有结构化序列化, 需要自己 JSON.stringify/parse。
- QueueJavascript 的实际时机 (L 源码):
  - 若队列为空且 !IsLoading(): 立即 RunJavascript;
  - 否则入队, 在 PANEL:Think 里逐条 RunJavascript, 然后清空队列;
  - 不可见 => Think 不跑 => 队列不处理 (wiki 原文: "If Panel:IsVisible is false, PANEL:Think will NOT run,
    meaning the Javascript Queue will not be processed")。
- 首次注入: 不要紧跟 OpenURL/SetHTML 之后直接 RunJavascript。Chromium 不会自动延迟注入
  ([文档] Panel:RunJavascript 原文: "The Awesomium web renderer automatically delays the code execution
  if the document is not ready, but the Chromium web renderer does not!"), 正确时机是 OnDocumentReady。
- OnDocumentReady 前与后的差别: 在它之前调用 QueueJavascript 时, 若此刻 IsLoading() 恰为 false, 会立即
  RunJavascript (L 源码逻辑), 而 DOM 可能尚未解析完; 在它之后调用才有 DOM 保证。
  所以首次注入必须放进 OnDocumentReady 回调, 并在 JS 侧用 ready 标志做幂等保护。
- 注入与页面加载赛跑还有一个已知 bug: #4541 "DHTML:IsLoading slowness causes javascript to execute prematurely"
  (wiki 已知问题表)。issue 原文描述: 对一个已经打开过的 DHTML 再 OpenURL 后立即 QueueJavascript,
  注入的代码可能执行在**上一个页面** (原文: "it may execute on the previous page"; 复现日志里
  huh1 打印的是旧页面 URL)。所以换页后必须等 OnDocumentReady / OnFinishLoadingDocument 再注入,
  并且 JS 侧要检查 location 是否为目标页面。

### 2.4 桥为什么必须异步

- 结构上: CEF 是浏览器进程 (gmod.exe 主进程) + renderer 子进程 + network utility 子进程的多进程模型
  ([文档] Chromium Multi-process Architecture)。JS 在 renderer 进程, Lua 在游戏主进程。
- 两个进程之间只有 Mojo IPC, 没有共享 Lua 状态; 同步调用会让一方阻塞等另一方, 而 renderer 的 JS 又需要
  浏览器进程继续泵消息, 一旦互相等待就是死锁风险。因此 CEF/GMod 暴露的桥全部是"发出去 + 回调/事件回来":
  AddFunction 是回调式, QueueJavascript 是单向注入, 没有"返回值"。
- 对本项目的直接约束:
  1. 任何 UI 状态变更必须按消息/事件设计, 不能写成 "local v = html:QueueJavascript(...)"。
  2. 高频交互 (mousemove/拖动) 在 JS 侧节流后再过桥; 桥回调按游戏帧处理, 不是实时。
  3. 大批量数据 (玩家列表/日志) 用一次 QueueJavascript 注入 JSON, 不要每行一次调用。

---

## 3. 进程模型与本机实测

### 3.1 本机进程树 [本机实测]

采集时间 2026-10-18 00:43 (游戏由 lead 启动, 本 agent 只读进程信息, 未启动游戏)。
命令: Get-CimInstance Win32_Process -Filter "Name='gmod.exe'"。

```text
PID 29592 (PPID 19420 = Steam)  gmod.exe -steam
  PID 25744  gmod.exe --type=utility --utility-sub-type=network.mojom.NetworkService
             --lang=en-US --service-sandbox-type=network ...
  PID 29388  gmod.exe --type=renderer --disable-gpu-compositing
             --device-scale-factor=1.75 --num-raster-threads=4
             --renderer-client-id=4 --enable-blink-features=HTMLImports ...
```

- 没有 --type=gpu-process 子进程 (同一时刻枚举结果里不存在)。
- CEF 版本: libcef.dll FileVersion = 86.0.24+g85e79d4+chromium-86.0.4240.198 (win64 与 win32 两份都是),
  [本机实测] 用文件版本信息读取, 与游戏内 user-agent 一致。
- 主菜单本身是 CEF 页面: chromium.log 可见 asset://garrysmod/html/menu.html 的 console 输出;
  这解释了 CEF 进程为何在游戏启动 6-7 秒时就存在, 而不是等到第一个 DHTML 面板。

### 3.2 三个关键参数的含义与后果

| 参数 | 含义 | 性能后果 |
|---|---|---|
| --disable-gpu-compositing | 关闭 GPU 合成; renderer 用软件合成/软件光栅 | 没有 GPU 进程; 光栅和合成吃 CPU (num-raster-threads=4); filter/backdrop-filter/大面积混合的成本落在 CPU 而不是 GPU; 页面的最终位图经共享内存交给游戏进程 |
| --device-scale-factor=1.75 | 把系统缩放 175% 传给 Chromium | 若页面按 1.75 dpr 渲染, 960x540 CSS px 对应 1680x945 设备像素 (约 3.06 倍像素量), 模糊/阴影/大面积半透明的成本按该面积放大; 若实际 dpr=1, 则页面在低分辨率下渲染再被 VGUI 放大, 会糊 (旧探针记录 dpr=1, 与参数矛盾, 待测 A1/A2) |
| --num-raster-threads=4 | 软件光栅线程数 4 | CEF 用 4 个线程光栅化; 重效果会占满这些线程并与游戏抢 CPU; 不是 "GPU 加速" |

关于 Windows 175% 缩放的边界 [本机实测]: 主进程 DPI_AWARENESS=2 (per-monitor), 游戏窗口不做 OS 位图缩放;
--device-scale-factor=1.75 是传给 CEF 的缩放因子, 只影响 Chromium 内部按多少设备像素渲染页面,
不等于 "Windows 把游戏画面放大了 1.75 倍"。因此 dpr 问题的实质是 "CEF 位图分辨率是否为面板尺寸的 1.75 倍",
而不是 "游戏画面是否被系统拉伸" (待测 A1/A2 用 DHTML 内部打印与截图像素计数确认)。

补充: --enable-blink-features=HTMLImports 是 Blink 特性开关 (HTML Imports), 与界面性能无关;
--enable-system-flash 也是遗留开关。不要根据这些开关推断页面能力, 用 CSS.supports/UA 探测。

### 3.3 面板纹理如何进入游戏画面

- CEF 面板在 GMod 里是离屏渲染: 页面不显示成系统窗口, 位图交给游戏侧 (术语对应 CEF 的 off-screen/windowless rendering; 本机未直接查 CEF 模式文档, 由下方材质机制反推)。游戏侧为每个 HTML/DHTML 面板创建 **HTML 材质 + 渲染目标**,
  把浏览器位图拷贝进渲染目标, 再由 VGUI 把该材质画到屏幕 ([文档] issue #5011 评论, DBotThePony:
  "to display anything on game screen it has to create a HTML material and a rendertarget to copy browser
  bitmap into, and those are never free'ed, unless you change game settings which invalidate texture and
  material cache")。
- 这条链路的成本: CEF 光栅/合成 (renderer 进程) -> 位图共享 -> 游戏侧拷贝进渲染目标 (游戏主线程/渲染线程)
  -> VGUI 采样绘制。面积越大、刷新越频繁, 游戏侧拷贝成本越高; 隐藏面板没有 Paint 时不会自动刷新。
- 结论: "CEF 面板"不是免费贴一张图, 它每帧都有一次纹理更新/绘制的机会成本, 面板像素面积是预算变量。

### 3.4 隐藏/最小化时是否继续渲染

- 游戏侧: 面板不可见 => 不 Paint => HTML 材质不刷新; QueueJavascript 也不处理 (见 2.3)。
  需要"隐藏但仍更新材质"时, 用 UpdateHTMLTexture 在 GM:PreRender 手动刷新 ([文档] Panel:UpdateHTMLTexture)。
- DFrame 最小化: 子面板随父面板不可见, 行为同上。
- CEF 内部: 面板隐藏后 Chromium 页面是否继续跑 setTimeout/rAF、CPU 占用是否下降,
  **未验证**。这决定"隐藏时暂停动画"能否省 CPU, 列入待测 B1/B2。
- 经验规则 (保守): 隐藏面板 = 停止游戏侧采样; 同时在 JS 侧主动暂停动画/定时器 (visibilitychange +
  自己维护的 paused 标志), 不依赖引擎行为。

---

## 4. 已知问题 (带原始链接)

### 4.1 issue #5011: DHTML resize 内存泄漏 (Windows x86-64)

- 链接: https://github.com/Facepunch/garrysmod-issues/issues/5011
- 状态: open (2021-07-17 创建, 2024-02-21 最后更新, milestone: x64, 4 条评论), [文档] 通过 GitHub API 读取。
- 标题原文: "DHTML memory leak when resized on Windows x86-64"
- 正文原文:
  "DHTML leaks memory when resized on Windows x86-64
   The bigger the difference between resizes, the more memory it leaks"
  复现代码 (原文):
  ```lua
  memleak = vgui.Create("DFrame")
  memleak:SetSize(600, 400)
  memleak:Center()
  memleak:MakePopup()

  memleak.HTML = vgui.Create("DHTML", memleak)
  memleak.HTML:Dock(FILL)
  memleak.HTML:OpenURL("about:blank")

  memleak:SetSizable(true)
  ```
- 关键评论原文:
  - thegrb93: "They also leak in general each time you create one as they are never free'd.
    I'm thinking the resizing is creating even more RTs."
  - DBotThePony: "Since to display anything on game screen it has to create a HTML material and a rendertarget
    to copy browser bitmap into, and those are never free'ed, unless you change game settings which invalidate
    texture and material cache"
- 对本项目的含义:
  1. 面板按目标尺寸一次创建, 之后不做 resize (960x540 固定窗口正好满足)。
  2. 不要做"拖拽改变面板大小"的功能; 若必须, 加尺寸变化阈值 + 全局面板复用。
  3. 关闭/重建面板是否真正回收内存存疑 (评论 1); 低频率复用面板而不是频繁创建。
  4. 本机是否复现、每次 resize 泄漏多少字节: 待测 B3 (记录 renderer Private Bytes / 游戏进程 WorkingSet)。
  5. 没有公开的渲染目标销毁 API: 相关请求 issue #435 "Add render.DestroyRenderTarget(string)" 自 2015-03-17
     起仍是 open, 正文原文: "there should be a way to destroy render targets and clear them from memory" (#5011
     评论明确引用了它)。这意味着泄漏目前只能靠"少创建、少 resize、复用面板"规避, 不能靠代码主动释放。

### 4.2 其它已知 DHTML/CEF 问题

来源: 官方 wiki 的 CEF 已知问题表 https://wiki.facepunch.com/gmod/HTML_Web_Engine
(原文: "List of known CEF issues relevant for developers") + issue 原文核对。

| issue | 标题 (wiki 原文) | 对本项目的含义 |
|---|---|---|
| #6882 | Web panels can cause crash after opening repeatedly | 反复创建/销毁 DHTML 面板, 约 2 小时后崩 (issue 原文: 反复开关 2 小时, 每次复现); 面板复用, 不要每次开窗都 vgui.Create |
| #4541 | DHTML:IsLoading slowness causes javascript to execute prematurely | 加载竞态: 换 URL 后立即注入可能落在旧页面; JS 注入必须等 OnDocumentReady 且校验 location |
| #6530 | IME is invisible when typing in DHTML | 原文: 中文/日文等 CJK 输入时**候选窗完全不可见**, IME 本身在工作, 组合完成后文字才出现; 中文输入必须准备 VGUI 兜底 |
| #6529 | CompositionEvents don't exist for IME/Emoji | 输入法组合事件缺失; 自绘输入框需自行兜底 |
| #5878 | DHTML Text Form has unexpected behavior | 原文: 输入偶尔**倒着打**、一次只能输入一个字母、输入框会失焦; 少用原生表单控件 |
| #4930 | CEF click events not firing in vuejs app | 原文: 前 5-10 次点击不触发, 之后偶尔恢复; 事件用原生 addEventListener, 必要时 mousedown/mouseup 兜底 |
| #4414 | Some characters cant be typed by non-qwerty layouts in chromium panels | 非 QWERTY 布局输入异常 |
| #3994 | Inconsistent CEF keyboard shortcut implementation on x86-64 branch | 快捷键实现不一致; 快捷键最好由 Lua 侧统一处理 |
| #3543 | chromium javascript sees symbol keyboard keys as 0 in onkeydown and onkeyup | 符号键 keyCode 为 0 |
| #3148 | (wiki) Media: mp4 format not supported | mp4/m4v 视频与 m4a 音频不支持 |
| #5644 | (wiki) Media: Youtube videos are unsupported | 不要内嵌 YouTube; CEF 86 也不适合做视频播放器 |
| #6982 | currentTime in a playing video is unreliable | 视频时间轴控制不可靠 |
| - | -webkit-backdrop-filter 反向失效 (本机旧探针) | 本机 2026-10-14 探针: backdrop-filter 无前缀可用, -webkit-backdrop-filter 反而 CSS.supports 为 false; 与本机 CEF 86 官方数据 (Chrome 76 起无前缀, 47 起带前缀) 不一致, 以真机为准, 见 02/04 文档 |

另: HTML_Web_Engine 页面写明 Windows 所有分支都是 CEF 86, Linux main/dev 仍是 Awesomium (Chromium 17);
判断运行环境不要靠 UA 里的 Chrome 版本, 应按 wiki 建议检测 "awesomium" 子串。
本机实测 user-agent 为 "... Chrome/86.0.4240.198 Safari/537.36 GMod/13"。

---

## 4.3 补充: 本机取证命令 (可复现)

本次结论依赖的本机命令 (只读, 不启动游戏):

```powershell
# 进程树与命令行
Get-CimInstance Win32_Process -Filter "Name='gmod.exe'" | ForEach-Object { $_.ProcessId; $_.CommandLine }

# CEF 版本 (win64 与 win32 两份)
Get-Item 'E:/Steam/steamapps/common/GarrysMod/bin/win64/libcef.dll' | ForEach-Object { $_.VersionInfo.FileVersion }

# 导出 Lua 面板实现
Get-Content 'E:/Steam/steamapps/common/GarrysMod/garrysmod/lua/vgui/dhtml.lua'

# 进程 CPU / 内存快照
Get-Process -Id <renderer-pid> | Select-Object WorkingSet64, PrivateMemorySize64, TotalProcessorTime

# 二进制方法名扫描 (node)
node -e "const fs=require('fs');const b=fs.readFileSync('.../bin/win64/client.dll');let i=b.indexOf('RunJavascript',0,'latin1');console.log(b.toString('latin1',i-300,i+300))"
```

完整的进程/版本/内存数值见 3.1 与 sources.md 的 F 组。

---

## 5. 本机待测清单 (交给 bench / lead)

标记: [ ] 未测; 测法尽量用只读探针 + 面板内 JS 计数, 由 lead 统一在游戏里跑。

- [ ] A1 devicePixelRatio: bench 页面已经上报 dpr (bench/pages/index.html: "dpr: window.devicePixelRatio"),
      优先直接读 bench 结果; 若 bench 不覆盖, 再在 DHTML 面板里记录 window.devicePixelRatio、innerWidth、
      matchMedia('(resolution: 1.75dppx)')、screen.width/height, 并写回 garrysmod/data/dhtml_probe.json。
- [ ] A2 CSS px 到物理像素映射: 页面画 100x100 CSS px 的纯色块, 用引擎截图数物理像素;
      区分 "dpr=1.75 渲染" 与 "dpr=1 渲染 + VGUI 放大"。
- [ ] A3 VGUI 坐标与 Windows 175% 缩放: ScrW/ScrH 返回值、面板位置与实际像素的关系 (Derma 路线同样需要)。
      已确认的部分: 主进程 DPI_AWARENESS=2 (per-monitor) [本机实测], 游戏窗口不被 OS 位图放大;
      仍需在游戏内读 ScrW/ScrH 与鼠标坐标验证 1 VGUI 单位映射到多少物理像素。
- [ ] B1 隐藏面板 JS 是否继续跑: visible=false 后 setInterval 计数 60 秒, 记录 renderer CPU 时间与计数。
- [ ] B2 DFrame 最小化后同上。
- [ ] B3 resize 泄漏量: 创建 960x540 DHTML (about:blank), 记录 renderer Private Bytes;
      SetSize 200 次在 960x540 与 640x360 间切换; 再记录; 关闭面板再记录。
- [ ] B4 多面板是否共享 renderer: 同时开 2-3 个 DHTML 面板, 枚举 gmod.exe --type=renderer 数量;
      再测其中一个重动画面板是否拖慢另一个。
- [ ] B5 创建/销毁 100 次: 记录内存增量、崩溃、耗时。
- [ ] B6 QueueJavascript 时机: OpenURL 后立即注入 / OnDocumentReady 后注入 / OnFinishLoadingDocument 后注入,
      各 100 次, 统计失败与 DOM 空写。
- [ ] B7 桥吞吐: AddFunction 回调 1/10/100/1000 次每秒时, 游戏帧时间与 renderer CPU; 找掉帧阈值。
- [ ] B8 HTML 贴图路线: DHTML 不显示, GetHTMLMaterial + PreRender 里 UpdateHTMLTexture,
      分别测 960x540 与 1920x1080 材质的游戏帧时间。
- [ ] B9 输入: 面板内点击/拖动/滚轮/中文输入/组合键 (Alt/Ctrl 组合), 记录失败项。
- [ ] B10 面板内 backdrop-filter 20px 覆盖 900x480 时的帧时间, 与无毛玻璃版本对比 (对应 bench 的静态页/动画页)。
- [ ] B11 asset:// 页面的字体与图标: woff2 自定义字体、内联 SVG 100/300/1000 个的渲染成本。
- [ ] B12 HTML 与 DHTML 面板在 Windows x64 上是否都走 CEF (vgui.Create("HTML") + OpenURL asset://...)。

---

## 6. 引用 (完整版见 research/sources.md)

- DHTML 面板: https://wiki.facepunch.com/gmod/DHTML
- DHTML:AddFunction: https://wiki.facepunch.com/gmod/DHTML:AddFunction
- DHTML:QueueJavascript: https://wiki.facepunch.com/gmod/DHTML:QueueJavascript
- DHTML:SetAllowLua: https://wiki.facepunch.com/gmod/DHTML:SetAllowLua
- Panel:OpenURL: https://wiki.facepunch.com/gmod/Panel:OpenURL
- Panel:SetHTML: https://wiki.facepunch.com/gmod/Panel:SetHTML
- Panel:RunJavascript: https://wiki.facepunch.com/gmod/Panel:RunJavascript
- Panel:IsLoading: https://wiki.facepunch.com/gmod/Panel:IsLoading
- Panel:GetHTMLMaterial: https://wiki.facepunch.com/gmod/Panel:GetHTMLMaterial
- Panel:UpdateHTMLTexture: https://wiki.facepunch.com/gmod/Panel:UpdateHTMLTexture
- HTML 面板事件: https://wiki.facepunch.com/gmod/HTML
- HTML:ConsoleMessage: https://wiki.facepunch.com/gmod/HTML:ConsoleMessage
- HTML:OnDocumentReady: https://wiki.facepunch.com/gmod/HTML:OnDocumentReady
- Chromium Web Renderer / CEF 已知问题表: https://wiki.facepunch.com/gmod/HTML_Web_Engine
- issue #5011: https://github.com/Facepunch/garrysmod-issues/issues/5011
- issue #6882: https://github.com/Facepunch/garrysmod-issues/issues/6882
- issue #3148: https://github.com/Facepunch/garrysmod-issues/issues/3148
- issue #6982: https://github.com/Facepunch/garrysmod-issues/issues/6982
- issue #3995 (AddFunction 返回值讨论): https://github.com/Facepunch/garrysmod-issues/issues/3995#issuecomment-531491316
- Chromium Multi-process Architecture: https://www.chromium.org/developers/design-documents/multi-process-architecture/
- Chromium GPU Accelerated Compositing: https://www.chromium.org/developers/design-documents/gpu-accelerated-compositing-in-chrome/
- 本机出货 dhtml.lua (GitHub master 同源): https://github.com/Facepunch/garrysmod/blob/master/garrysmod/lua/vgui/dhtml.lua
