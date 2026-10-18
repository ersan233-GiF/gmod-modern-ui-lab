# research/sources.md - 来源汇总

日期: 2026-10-18
用途: research/01 与 research/03 的全部外部引用与本机证据索引。
访问状态: 2026-10-18 本机实际抓取。标注 [可访问] 表示本次抓取成功 (HTTP 200);
标注 [间接访问] 表示本机 DNS 拦截直连域名, 通过镜像/代理取得原文, 给出的是原始 URL。

---

## A. Garry's Mod 官方 wiki (wiki.facepunch.com/gmod)

| # | 链接 | 内容 | 状态 |
|---|---|---|---|
| A1 | https://wiki.facepunch.com/gmod/DHTML | DHTML 面板总览; 方法表 (AddFunction/Call/GetAllowLua/GetScrollbars/QueueJavascript/SetAllowLua/SetScrollbars); asset:// 用法; SetHTML + SetAllowLua + RUNLUA 示例 | [可访问] |
| A2 | https://wiki.facepunch.com/gmod/DHTML:AddFunction | AddFunction 定义; "Must be called after the HTML document has fully loaded"; 返回值经 callback 回传 (x86-64), issue #3995 链接 | [可访问] |
| A3 | https://wiki.facepunch.com/gmod/DHTML:QueueJavascript | 队列注入; 返回 nil; 不可见时 Think 不跑 => 队列不处理; 原文 "If Panel:IsVisible is false, PANEL:Think will NOT run" | [可访问] |
| A4 | https://wiki.facepunch.com/gmod/DHTML:Call | Call 是 QueueJavascript 的别名 | [可访问] |
| A5 | https://wiki.facepunch.com/gmod/DHTML:SetAllowLua | SetAllowLua(boolean); 默认 false | [可访问] |
| A6 | https://wiki.facepunch.com/gmod/HTML | HTML 面板事件表 (ConsoleMessage/OnBeginLoadingDocument/OnCallback/OnChangeAddressBar/OnChangeTargetURL/OnChangeTitle/OnChildViewCreated/OnDocumentReady/OnFinishLoadingDocument); 被禁 URL 扩展名 | [可访问] |
| A7 | https://wiki.facepunch.com/gmod/HTML:ConsoleMessage | console.* -> ConsoleMessage; x86-64 覆盖全部 console.*; 覆写会关闭默认打印 | [可访问] |
| A8 | https://wiki.facepunch.com/gmod/HTML:OnDocumentReady | DOM 就绪事件, "You can run JavaScript in here" | [可访问] |
| A9 | https://wiki.facepunch.com/gmod/HTML_Web_Engine | Chromium Web Renderer 总览; CEF 86 平台表; CEF 已知问题清单 (#5644/#3148/#6982/#6882/#4541/#6530/#6529/#5878/#4930/#4464/#4414/#3994/#3543) | [可访问] |
| A10 | https://wiki.facepunch.com/gmod/Panel:OpenURL | OpenURL 允许的协议白名单 http/https/asset/about:blank/chrome://credits | [可访问] |
| A11 | https://wiki.facepunch.com/gmod/Panel:SetHTML | SetHTML(string) 存在与示例 | [可访问] |
| A12 | https://wiki.facepunch.com/gmod/Panel:RunJavascript | RunJavascript; Chromium 不自动延迟, 必须等 OnDocumentReady/OnFinishLoadingDocument | [可访问] |
| A13 | https://wiki.facepunch.com/gmod/Panel:IsLoading | IsLoading 语义; Chromium 只在根文档未就绪时为 true; 页内加载不暂停渲染 | [可访问] |
| A14 | https://wiki.facepunch.com/gmod/Panel:GetHTMLMaterial | 返回 HTML 材质 (__vgui_texture_N); 只对完全加载的 HTML/DHTML 面板有效; 世界内屏幕示例 | [可访问] |
| A15 | https://wiki.facepunch.com/gmod/Panel:UpdateHTMLTexture | 面板不可见时强制刷新材质; 建议在 GM:PreRender 调用 | [可访问] |
| A16 | https://wiki.facepunch.com/gmod/DHTML:GetScrollbars | 已废弃, 标注 Broken | [可访问] |
| A17 | https://wiki.facepunch.com/gmod/DHTML:SetScrollbars | 已废弃, 标注 Broken | [可访问] |

注: DHTML:OpenURL、DHTML:SetHTML、DHTML:GetAllowLua 等旧页面已删除或合并 (部分 404),
方法本身在 Panel 命名空间页面中仍可查到; 详见 01 文档 2.1 的证据栏 (本地二进制 + dhtml.lua 交叉核对)。

---

## B. Facepunch GitHub issue (原始 issue)

| # | 链接 | 内容 | 状态 |
|---|---|---|---|
| B1 | https://github.com/Facepunch/garrysmod-issues/issues/5011 | DHTML memory leak when resized on Windows x86-64; open, 2021-07-17 创建, milestone x64, 4 评论; 正文与评论原文已摘录进 01 文档 4.1 | [间接访问: GitHub API 经 gh-proxy] |
| B2 | https://github.com/Facepunch/garrysmod-issues/issues/6882 | Web panels can cause crash after opening repeatedly; 反复开关约 2 小时后崩溃; open, 2026-05-29 | [间接访问: GitHub API 经 gh-proxy] |
| B3 | https://github.com/Facepunch/garrysmod-issues/issues/3148 | no mp4 support in the CEF build; mp4/m4v 与 m4a 不支持; open, 2017-04-18 | [间接访问: GitHub API 经 gh-proxy] |
| B4 | https://github.com/Facepunch/garrysmod-issues/issues/6982 | [HTML] Using currentTime in a playing video; open, 2026-08-06 | [间接访问: GitHub API 经 gh-proxy] |
| B5 | https://github.com/Facepunch/garrysmod-issues/issues/3995#issuecomment-531491316 | AddFunction 回调返回值的讨论 (wiki DHTML:AddFunction 引用) | [未直接抓取: GitHub 被本机 DNS 拦截; 引用自 wiki 页面] |
| B6 | https://github.com/Facepunch/garrysmod-issues/issues/4541 | DHTML:IsLoading slowness causes javascript to execute prematurely; 原文: 换 URL 后 QueueJavascript 可能执行在旧页面 | [间接访问: GitHub API 经 gh-proxy] |
| B7 | https://github.com/Facepunch/garrysmod-issues/issues/6530 | IME is invisible when typing in DHTML; 原文: CJK 输入法候选窗完全不可见 | [间接访问: GitHub API 经 gh-proxy] |
| B11 | https://github.com/Facepunch/garrysmod-issues/issues/5878 | DHTML Text Form has unexpected behavior; 原文: 倒着打/一次一字母/失焦 | [间接访问: GitHub API 经 gh-proxy] |
| B12 | https://github.com/Facepunch/garrysmod-issues/issues/4930 | CEF click events not firing in vuejs app; 原文: 前 5-10 次点击不触发 | [间接访问: GitHub API 经 gh-proxy] |
| B13 | https://github.com/Facepunch/garrysmod-requests/issues/435 | Add render.DestroyRenderTarget(string); open since 2015-03-17; 证明没有公开的渲染目标销毁 API | [间接访问: GitHub API 经 gh-proxy] |
| B8 | https://github.com/Lexicality/libgmod/blob/main/panels/DHTML.lua | LuaLS 元数据 (第三方, 非官方); 方法签名与 wiki 一致; 用于交叉核对 | [可访问: jsdelivr 镜像] |
| B9 | https://github.com/Lexicality/libgmod/blob/main/panels/HTML.lua | HTML 面板事件元数据 (第三方); 交叉核对 | [可访问: jsdelivr 镜像] |
| B10 | https://github.com/Facepunch/garrysmod/blob/master/garrysmod/lua/vgui/dhtml.lua | 出货版 dhtml.lua 源码 (GitHub master); 本机 Lua 文件与之同长; AddFunction/QueueJavascript/ConsoleMessage/OnCallback 实现 | [间接访问: jsdelivr 镜像 https://cdn.jsdelivr.net/gh/Facepunch/garrysmod@master/garrysmod/lua/vgui/dhtml.lua] |

---

## C. Chromium 文档

| # | 链接 | 内容 | 状态 |
|---|---|---|---|
| C1 | https://www.chromium.org/developers/design-documents/multi-process-architecture/ | 多进程架构: 浏览器进程 + renderer + GPU/utility; 进程隔离与 IPC | [可访问] |
| C2 | https://www.chromium.org/developers/design-documents/gpu-accelerated-compositing-in-chrome/ | GPU 合成原理; compositing layer 的条件; 层会消耗内存 (VRAM especially); 合成器合并各层位图 | [可访问] |

CEF 官方 GeneralUsage / Architecture wiki 在 bitbucket 已 404 (2026-10-18 抓取), 未纳入引用。
--disable-gpu-compositing / --device-scale-factor / --num-raster-threads 的含义
以本机 renderer 命令行 + C2 的合成模型解释; 开关本身未找到仍可访问的官方文档页, 相关结论已标注推理链。

---

## D. MDN

| # | 链接 | 内容 | 状态 |
|---|---|---|---|
| D1 | https://developer.mozilla.org/en-US/docs/Web/CSS/will-change | will-change 用法与警告: 不要滥用, 会占用大量资源, 只用于确实会变的少量元素 | [可访问] |
| D2 | https://developer.mozilla.org/en-US/docs/Web/CSS/contain | contain 各值 (size/layout/paint/content/strict); 隔离失效范围 | [可访问] |
| D3 | https://developer.mozilla.org/en-US/docs/Web/CSS/content-visibility | content-visibility: auto 跳过离屏内容; 对 find-in-page/焦点行为的影响; Chrome 85+ | [可访问] |
| D4 | https://developer.mozilla.org/en-US/docs/Web/CSS/backdrop-filter | backdrop-filter 作用于元素背后内容, 需要半透明背景才可见 | [可访问] |
| D5 | https://developer.mozilla.org/en-US/docs/Web/CSS/filter | filter 函数 (blur/drop-shadow/grayscale 等) | [可访问] |
| D6 | https://developer.mozilla.org/en-US/docs/Web/Performance/Animation_performance_and_frame_rate | 动画性能与帧率; 60fps 为响应性 UI 的常用目标; 动画属性成本不同 | [可访问] |
| D7 | https://developer.mozilla.org/en-US/docs/Web/CSS/aspect-ratio | aspect-ratio 定义 (CEF 86 不支持, 本机探针实测) | [可访问] |
| D8 | https://developer.mozilla.org/en-US/docs/Web/CSS/color_value/color-mix | color-mix 定义 (CEF 86 不支持, 本机探针实测) | [可访问] |

---

## E. caniuse (功能在 Chrome 86 的支持状态)

数据获取方式: https://cdn.jsdelivr.net/npm/caniuse-db/features-json/<feature>.json, 2026-10-18 抓取,
读取 stats.chrome["86"]。用于判断"CEF 86 是否支持该特性", 与本机探针互相印证。

| # | 链接 | 结果 (Chrome 86) | 文档用途 |
|---|---|---|---|
| E1 | https://caniuse.com/css-containment | y (Chrome 52+) | 03 成本表: contain 便宜且可用 |
| E2 | https://caniuse.com/css-content-visibility | y (Chrome 85+) | 03 成本表: content-visibility 可用 |
| E3 | https://caniuse.com/css-container-queries | n | 03 fallback 表: 不支持, 需 JS 补偿 |
| E4 | https://caniuse.com/css-has | n | 03 fallback 表: 不支持 |
| E5 | https://caniuse.com/css-nesting | n | 03 fallback 表: 不支持 |
| E6 | https://caniuse.com/css-backdrop-filter | y (无前缀) | 03 成本表; 与探针 "无前缀可用" 一致 |
| E7 | https://caniuse.com/css-filters | y | 03 成本表: filter 可用 (贵) |
| E8 | https://caniuse.com/css-conic-gradients | y (Chrome 69+) | 03 成本表: conic-gradient 可用 |
| E9 | https://caniuse.com/flexbox-gap | y (Chrome 84+) | 02/04 布局: flex gap 可用 |
| E10 | https://caniuse.com/css-overscroll-behavior | y | 04 滚动控制可用 |
| E11 | https://caniuse.com/css-scroll-behavior | y #1 | 04 平滑滚动可用 (有备注) |

---

## F. 本机证据 (可复现, 非外部 URL)

| # | 路径/命令 | 证明什么 | 采集时间 |
|---|---|---|---|
| F1 | Get-CimInstance Win32_Process -Filter "Name='gmod.exe'" | 进程树: main + --type=renderer (--disable-gpu-compositing --device-scale-factor=1.75 --num-raster-threads=4) + --type=utility NetworkService; 无 GPU 进程 | 2026-10-18 00:43 |
| F2 | E:/Steam/steamapps/common/GarrysMod/bin/win64/libcef.dll 文件版本 | CEF 86.0.24+g85e79d4+chromium-86.0.4240.198 | 2026-10-18 00:43 |
| F3 | E:/Steam/steamapps/common/GarrysMod/garrysmod/lua/vgui/dhtml.lua | 出货版 DHTML Lua 实现 (4113 字节): QueueJavascript/Think/ConsoleMessage/RUNLUA/AddFunction/OnCallback | 2026-10-18 00:45 |
| F4 | E:/Steam/steamapps/common/GarrysMod/bin/win64/client.dll 与 menusystem.dll 的 ASCII 方法名表 | OpenURL / SetHTML / RunJavascript / IsLoading / GetHTMLMaterial / UpdateHTMLTexture / Refresh / StopLoading / GoBack / GoForward / GoToHistoryOffset / AddText / Exec / SetOpenLinksExternally / KillFocus 存在; 无 NewYoutube | 2026-10-18 00:46 |
| F5 | E:/Steam/steamapps/common/GarrysMod/garrysmod/cfg/config.cfg | fps_max "300"; mat_queue_mode "2"; 无 mat_vsync 行 | 2026-10-18 00:47 |
| F6 | E:/Steam/steamapps/common/GarrysMod/chromium.log | 主菜单 asset://garrysmod/html/menu.html 的 console 输出; CEF 随游戏启动 | 2026-10-18 00:47 |
| F7 | E:/Steam/steamapps/common/GarrysMod/garrysmod/data/cef_caps.json | 本机 2026-10-14 真机 DHTML 探针结果 (CSS/JS 能力表) | 2026-10-14 (旧数据, 性能与 dpr 项需重测) |
| F8 | D:/程序/harness远程/ultra-ulx-4x-体检/design-skills/techniques/gmod-cef-capabilities.md | 同上探针的整理文档; 前代数据, 只当线索 | 2026-10-14 |
| F9 | 本机进程内存/CPU 快照 (同 F1) | renderer WS 128.9 MB / Private 47.6 MB / CPU 4.4 s; utility WS 53.3 MB / Private 12.9 MB / CPU 1.3 s; main WS 940.3 MB / CPU 2980.2 s (游戏已运行约 60 分钟) | 2026-10-18 00:43 (单点快照, 非基线) |
| F10 | client.dll / menusystem.dll / engine.dll / libcef.dll 字符串扫描 (node Buffer.indexOf) | 四个 DLL 均无 CreateHTMLMaterial 符号; HTML 贴图 API 实为 GetHTMLMaterial / UpdateHTMLTexture | 2026-10-18 00:52 |
| F11 | Shcore GetProcessDpiAwareness(OpenProcess(0x1000, gmod pid 29592)) | 返回值 RC=0, DPI_AWARENESS=2 (per-monitor aware); 游戏窗口不被 Windows 175% 缩放位图放大; 推论: 960x540 面板约占 2560 宽的 37.5% | 2026-10-18 00:55 |
| F12 | 同 F1 的两次 Get-Process TotalProcessorTime 采样 | 00:43 -> 00:55 (12.4 分钟): main CPU 2980.2 -> 3763.9 s (+783.7); renderer 4.4 -> 4.4 s (+0.0); utility 1.3 -> 1.3 s (+0.0); 静态页面下 CEF 常驻 CPU 接近 0 | 2026-10-18 00:55 |

---

## G. 访问限制与镜像 (方法说明, 不是结论来源)

本机 2026-10-18 的网络限制:
- github.com / api.github.com / raw.githubusercontent.com 被解析到非公网地址, 直连失败;
- web.dev 抓取失败 (fetch failed);
- bitbucket.org 的 CEF wiki 页面 404 (文档已迁移, 未找到新地址)。

本次使用的替代路径 (只影响取数方式, 不改变引用对象):
- GitHub API 经 https://gh-proxy.com/ 代理读取 issue JSON (B1-B4 原文与评论来自 api.github.com 的响应内容);
- GitHub 源码/元数据经 https://cdn.jsdelivr.net/gh/ 读取 (B8-B10);
- caniuse 数据经 https://cdn.jsdelivr.net/npm/caniuse-db/ 读取 (E 组);
- 官方 wiki 与 Chromium/MDN 直连正常。
- 2026-10-18 对本文 56 条 URL 中 42 条非 GitHub 链接做了可达性抽查: 均返回 HTTP 200
  (GitHub 原始 issue/文件页受本机 DNS 拦截, 只能经 API/镜像取数; 原始 URL 保留在上表)。

写作纪律:
- 外部事实给原始 URL (上表), 镜像只用于取数;
- 本机数字标注采集时间与命令, 单点快照不写成基线;
- 未验证的判断在 01/03 文档中已标注 [未验证] / [待实测] / [建议]。
