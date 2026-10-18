# 03 性能模型：帧预算、CSS 成本、CEF 生命周期与审查清单

日期: 2026-10-18
范围: Garry's Mod 13 x86-64, Windows, CEF 86 (Chromium 86.0.4240.198), 2560x1600 @ 175% 缩放
作者: cef-researcher (task-1)
配套: research/01-render-layers.md (路线与进程模型), research/sources.md (来源)

数字口径:
- [本机实测] 2026-10-18 本机采集 (进程/配置/版本), 附命令或路径。
- [文档] wiki/Chromium/MDN/caniuse, 附 URL。
- [建议] 本文给出的起始预算或阈值, 依据机制推算, 必须用 bench 数据校准后才能写进最终报告。
- [待实测] 没有可靠来源、也未在本机测过, 只给测法。

---

## 0. 结论先行

1. GMod 本机 fps_max=300 (config.cfg), 即目标帧时间 3.33 ms。UI 的任何游戏主线程开销都直接从这个
   预算里扣; 300 fps 下留给 UI 的主线程开销应 <= 0.7 ms/帧 [建议], 否则帧率会明显掉。
2. CEF 的 JS/布局/绘制在独立 renderer 进程, 不直接吃游戏主线程; 但 **软件光栅 (--disable-gpu-compositing)
   吃 CPU 核**, 面板纹理更新/绘制吃游戏主线程, 两者都会通过 CPU 竞争与内存带宽影响游戏帧。
3. 最贵的三件事: **大面积 backdrop-filter (每帧重算背景)**、**大面积 filter: blur / 大半径阴影动画**、
   **大量合成层 (每层一份内存)**。最便宜的是 **transform / opacity 动画** 与 **contain / content-visibility** 的隔离。
4. 960x540 面板在 175% 缩放下最多 1680x945 设备像素 (约 158.8 万像素, 是 CSS 像素的 3.06 倍) [建议推算,
   取决于实测 dpr]。同样面积的模糊/阴影/混合, 成本按这个物理面积算, 不按 CSS 面积算。
5. 性能问题在本项目里主要不是"CEF 太慢", 而是: **每帧全屏重绘**、**面积失控的模糊**、**无谓的层**、
   **桥调用过频**、**隐藏面板继续动**。审查清单 (第 6 节) 就是围绕这五件事。

---

## 1. 帧预算

### 1.1 帧时间对照

帧时间 = 1000 / fps (ms):

| 目标 fps | 帧时间 ms | 10% 预算 | 20% 预算 | 30% 预算 | 说明 |
|---|---|---|---|---|---|
| 60 | 16.67 | 1.67 | 3.33 | 5.00 | 现代 UI 的通用底线; MDN: "Responsive user interfaces have a frame rate of 60 frames per second" [文档] |
| 144 | 6.94 | 0.69 | 1.39 | 2.08 | 高刷显示器目标 |
| 300 | 3.33 | 0.33 | 0.67 | 1.00 | 本机 fps_max=300 [本机实测: garrysmod/cfg/config.cfg] |

补充 [本机实测]: config.cfg 里 fps_max "300", 未看到 mat_vsync 行; mat_queue_mode "2"。
实际可达帧率受场景/服务器/硬件限制, 300 是上限不是承诺。bench 必须先测"无面板基线帧时间",
再谈 UI 增量。

### 1.2 UI 允许占多少 (起始预算, 待 bench 校准)

| 目标 fps | UI 游戏主线程总成本/帧 | CEF renderer 主线程/帧 | 备注 |
|---|---|---|---|
| 300 | <= 0.7 ms | <= 2 ms | 游戏自身已用掉约 2.6-3.3 ms; UI 超过 1 ms 就开始掉到 200 fps 级 |
| 144 | <= 1.5 ms | <= 3.5 ms | 6.94 ms 里给 UI 约 20-30% |
| 60 | <= 3.0 ms | <= 6 ms | 16.67 ms 里给 UI 约 20-35% |

换算示例: 若基线帧时间 3.33 ms (300 fps), UI 每帧增加 2 ms, 则新帧时间 5.33 ms => 约 188 fps。
公式: 新 fps = 1 / (1/基线fps + 新增ms/1000)。可见 300 fps 档位对 UI 成本极其敏感,
"看起来不卡"不等于"没掉帧"。

### 1.3 成本落在哪 (三层 + 两个外部)

| 位置 | 承担什么 | 典型成本来源 | 是否与游戏帧同步 |
|---|---|---|---|
| 游戏主线程 (gmod.exe 主进程) | Lua 桥回调、面板 Think/Paint、材质/渲染目标拷贝、VGUI 绘制 | AddFunction 回调频率、QueueJavascript 执行、面板面积、动画 Derma | 是, 直接吃帧预算 |
| CEF renderer 进程主线程 | JS、样式计算、布局、paint 记录 | rAF 里改 DOM、动画数量、重排、长任务 | 独立进程, 但 CPU 与游戏竞争 |
| CEF renderer 光栅/合成线程 | 软件光栅化、图层混合、模糊/阴影/backdrop-filter | 4 个光栅线程 (--num-raster-threads=4); 重效果占满 CPU 核 | 独立进程 |
| 游戏渲染线程 / GPU | 面板纹理上传、绘制四边形、游戏世界渲染 | 纹理面积 x 更新频率; 与游戏场景争夺 GPU | 是 |
| 内存/带宽 | CEF 堆、图层 backing store、每面板 HTML 材质+渲染目标、解码图片 | 层数、面板数、图片尺寸、resize 泄漏 | 间接 (GC/带宽) |
| 磁盘/网络 | asset:// 加载、字体、图片 | 首次加载与缓存 | 一次性 |

本机进程证据 [本机实测 2026-10-18 00:43]:
main gmod.exe + --type=renderer (带 --disable-gpu-compositing --device-scale-factor=1.75
--num-raster-threads=4) + --type=utility (network.mojom.NetworkService); 无 GPU 进程 (见 01 第 3 节)。
这决定了一条关键结论: **没有 GPU 加速, 重效果的成本是 CPU 成本**, 且 renderer 与游戏抢同一批核心。

### 1.4 面板面积成本 (按物理像素算)

假设 dpr 按 1.75 生效 [待实测 A1]:

| 面板 CSS 尺寸 | CSS 像素数 | 设备像素 (1.75x) | 设备像素数 | 相对 960x540 CSS 面积 |
|---|---|---|---|---|
| 960x540 | 518,400 | 1680x945 | 1,587,600 | 1.00x |
| 480x270 (半尺寸预览) | 129,600 | 840x472 | 396,480 | 0.25x |
| 940x480 (面板内大卡片) | 451,200 | 1645x840 | 1,381,800 | 0.87x |
| 300x200 (小卡片) | 60,000 | 525x350 | 183,750 | 0.116x |

规则: 模糊/backdrop-filter/大阴影/大面积混合的成本按"设备像素数 x 每像素操作量"增长;
把效果从全屏缩到 1/8 面积, 成本大致按 1/8 量级下降 [建议, 机制推算; 具体系数必须以 bench 为准]。

---

## 2. CSS 成本分级表 (CEF 86)

等级: 便宜 = 每帧成本可忽略; 中 = 可接受, 但不要大面积/持续动画; 贵 = 必须有明确预算并实测;
很贵 = 默认禁止, 只有静态、小面积、可关闭时才考虑。
触发阶段: composite 合成 / layout 布局 / paint 绘制 / raster 光栅。

| # | 特性/属性 | 等级 | 触发阶段 | 机制 (为什么) | CEF 86 注意 |
|---|---|---|---|---|---|
| 1 | transform: translate/scale/rotate 动画 | 便宜 | composite | 只改图层变换, 不重排重绘; 合成器直接复用位图 [文档: Chromium GPU compositing] | 本机 --disable-gpu-compositing 时合成在 CPU: 仍有每帧整层拷贝/混合; 优点是省掉重排重绘, 不是零成本; 全屏层动画的实测见 bench bg_conic_transform |
| 2 | opacity 动画 | 便宜 | composite | 同上; 半透明层需要混合 | 与 transform 同层时可合并; 避免每帧改 z-index |
| 3 | background-color / color / border-color 过渡 | 中 | paint | 改颜色触发重绘 (区域通常小), 不重排 | 整块面板改背景色 = 全屏重绘; 主题切换要一次性 |
| 4 | width/height/top/left/margin/padding/font-size/line-height/border-width 动画 | 贵 | layout + paint + composite | 触发布局, 可能级联到子元素/兄弟元素 | 布局动画是 CEF 86 下最该避免的一类; 用 transform 模拟 |
| 5 | box-shadow (静态, 中等半径) | 中 | paint/raster | 一次性生成阴影位图; 半径越大越贵 | 动画 box-shadow = 每帧重绘, 变贵 |
| 6 | border-radius / overflow:hidden 裁剪 | 中 | paint/raster | 圆角裁剪通常在绘制阶段; 大圆角 + 子层可能触发离屏 | 静态 UI 常用, 成本可接受; 不要给大量元素加 radius + overflow |
| 7 | filter: blur / drop-shadow / grayscale | 贵 | raster | 逐像素卷积, 面积 x 半径; 软件光栅在 CPU | 动画或每帧变化的 filter 很贵; 静态遮罩可接受 |
| 8 | backdrop-filter: blur | 很贵 | raster + composite | 必须回读元素背后内容再模糊, 再合成; 意味着每帧额外的一遍背景处理 [文档: MDN backdrop-filter 描述] | 本机实测无前缀可用 (2026-10-14 探针); 只做小面积静态或低频; 不要全屏常驻 |
| 9 | 大面积半透明/渐变背景 | 中-贵 | paint + composite | 填充率成本, 每像素混合; 175% 缩放下设备像素 x3 | 全屏渐变 + 半透明面板层叠会叠加; 静态可接受, 动画背景很贵 |
| 10 | 多层合成 (多个 compositing layer) | 贵 | composite + memory | 每层一份 backing surface; Chromium 文档明确层会消耗内存 [文档: Chromium GPU compositing] | 每层 1680x945 RGBA 约 6.1 MiB; 层数应受控 (建议 <=3 个常驻提升层) |
| 11 | will-change | 中-贵 | composite + memory | 提前提升图层; 用错会多占内存 [文档: MDN will-change] | 只给确实会动的 1-3 个元素; 动画结束后移除; 不要全局加; 软件合成下提升层省重绘但不省混合, 还额外占内存 |
| 12 | contain: layout / paint / size / content / strict | 便宜 | 隔离失效范围 | 把布局/绘制/尺寸失效限制在子树内 [文档: MDN contain] | Chrome 52+ 支持, CEF 86 可用; 面板内每个大区块可加 contain: layout paint |
| 13 | content-visibility: auto | 便宜-中 | 跳过离屏渲染 | 离屏内容跳过布局/绘制 [文档: MDN content-visibility]; Chrome 85+ | CEF 86 可用; 需要 contain-intrinsic-size 防滚动条抖动; 隐藏内容对 find-in-page 行为有差异 |
| 14 | 文字渲染 / 自定义字体 | 中 | raster | 每字形光栅化; CJK 字形多; 字号/字重变化触发重排 | 字体数量与字重控制在 2 家族 x 2-3 字重; 不要动画 font-size |
| 15 | text-shadow / 渐变文字 (background-clip:text) | 贵 | paint/raster | 每帧重绘文字阴影/裁剪; 大量文字时明显 | 只用于标题等少量元素, 不要用于列表 |
| 16 | 图片解码/缩放 | 中 | decode + raster | 大图解码与缩放占内存/CPU; 图片尺寸与显示尺寸不一致会额外缩放 | 按显示尺寸 1x/2x 准备图; 避免超大图; 首屏外懒加载 |
| 17 | 长列表滚动 / 虚拟化 | 中 | layout + paint | DOM 节点多 => 布局/绘制范围大; 滚动时重绘 | 行数超过约 200 行用虚拟化, 只挂可见行 [建议, 待 bench 校准节点阈值] |
| 18 | position: sticky | 中 | composite | 吸顶元素在滚动时位移, 常被提升 | CEF 86 支持; 不要把 sticky 嵌在 overflow:hidden 内 (失效) |
| 19 | 内联 SVG 图标 | 便宜 | raster | 静态路径在光栅阶段绘制; 数量多时累加 | 100-300 个图标需实测; 不要给每个图标加 filter/shadow |
| 20 | SVG filter / CSS mask (-webkit-mask-image) | 中-贵 | raster | 滤镜逐像素; 遮罩多一遍 alpha 处理 | CEF 86 必须 -webkit- 前缀 (本机实测); 不要大面积动画遮罩 |
| 21 | @property 自定义属性过渡 | 中 | style + paint | 每帧重新计算样式, 不如 transform; 但可用于颜色主题过渡 | CEF 86 支持 (本机实测); 过渡期间避免同时改布局属性 |
| 22 | mix-blend-mode | 中-贵 | composite | 混合模式需要隔离与额外合成 | 小面积可用; 大面积/动画慎用 |
| 23 | canvas 2D 动画 | 中-贵 | JS + raster | 每帧 JS 绘制 + 位图上传; 尺寸越大越贵 | 小面积仪表盘可接受; 不要全屏 canvas 动画 |
| 24 | conic-gradient 动画背景 | 中-贵 | paint | 每帧重绘渐变; 可改用 transform 旋转伪元素模拟 | CEF 86 支持 conic-gradient (本机实测); 静态便宜, 动画贵 |

### 2.1 CEF 86 不支持的属性: fallback 为什么会变贵

| 不支持的写法 | CEF 86 状态 | 常见 fallback | fallback 的额外成本 |
|---|---|---|---|
| color-mix() | 不支持 [本机实测 2026-10-14 探针] | 预先算好静态色值; 或 rgba 叠加层; 或 JS 计算后写 style | 静态色值最便宜; rgba 叠加层 = 额外混合层; JS 写 style = 每次主题变化触发样式重算 (中) |
| :is() / :where() | 不支持 [探针] | 选择器展开; 或 JS 加 class | CSS 展开只增加选择器匹配量 (便宜); JS class 切换触发 style/layout (中) |
| :has() | 不支持 [探针; caniuse 在 Chrome 86 为 n] | JS 监听子状态并 toggle 父类 | 每次状态变化一次样式重算; 高频交互时贵 |
| @container | 不支持 [探针; caniuse n] | 媒体查询 + ResizeObserver 加 class | 面板固定 960x540 时基本不需要; 若做响应式, JS 布局回调是额外主线程成本 |
| CSS nesting | 不支持 [探针; caniuse n] | 展开平铺 CSS | 无运行时成本 (只是可维护性) |
| aspect-ratio | 不支持 [探针; Chrome 88 起] | padding-top 百分比占位 | 多一层布局盒; 一次性布局成本 (便宜-中) |
| 裸 inset | 不支持 [探针; Chrome 87 起] | 写 top/right/bottom/left | 无额外成本 (写法不同) |
| 裸 mask-image | 不支持, 必须 -webkit- [探针] | -webkit-mask-image | 一样有光栅成本; 忘前缀则静默失效 (视觉损失, 无性能收益) |
| -webkit-backdrop-filter | 本机探针记录为 false, 无前缀可用 [探针] | 若只写前缀则毛玻璃静默失效, 退化为普通半透明层 | 视觉损失; 若改用多层半透明模拟, 每层增加混合成本 (中-贵) |
| 大范围 CSS 变量主题切换 | 支持 (CSS 变量) | @property 过渡 (支持) 或 JS 改根变量 | 改根变量会让整棵树样式重算; 主题切换应一次性做完, 不要每帧改 |

结论: fallback 本身大多不贵, **贵的是"用 JS 每帧补偿缺失能力"** (每帧 toggle class、每帧读布局再写样式、
每帧改根 CSS 变量)。审查时重点抓这类补偿逻辑。

---

## 3. DOM 节点数、层数、重排重绘、动画帧率

### 3.1 经验阈值表 (必须标注状态)

| 项目 | 建议起始阈值 | 依据/状态 |
|---|---|---|
| 常驻 DOM 节点 (960x540 面板) | <= 1500 常规; 1500-3000 需要虚拟化/审查; > 5000 视为高风险 | [建议] 待 bench: BRIEF 规定测 2000 / 5000 节点 |
| 可视列表行数 | <= 30 行 (540 高, 5px 间距) | [建议] 布局算术 |
| 长列表虚拟化触发 | > 200 行 | [建议] 待 bench |
| 常驻提升层 (compositing layer) | <= 3 | [建议] 依据 Chromium 文档"层消耗内存" + 每层 6.1 MiB 算术; 待实测 |
| 同时动画元素 | <= 30 个 transform/opacity 动画 | [建议] 待实测 (bench: transform 动画页) |
| 单个 JS 长任务 | <= 8 ms (renderer 主线程) | [建议] 超过即可能卡一帧; 对应 60fps 的半帧预算 |
| 桥回调频率 | <= 100 次/秒 (交互类); 批量数据一次性传 | [建议] 待 bench B7 (01 文档) |
| 每帧 DOM 变更节点 | <= 50 个 (文本/样式) | [建议] 待实测 |
| 字体 | <= 2 家族, 每家族 <= 3 字重 | [建议] |
| 常驻动画背景 | 0 个全屏动画背景; 允许小面积 (<= 面板 10%) | [建议] bench 有"全屏动画背景"对照项 |

来源: 60fps 期望来自 MDN [文档]; 层内存来自 Chromium GPU compositing 文档 [文档];
其余为机制推算的起始值, 全部需要 bench 校准, **不得在最终报告里写成事实**。

口径统一说明: 02 文档写 "会 will-change 的元素数量目标 < 10", 本文写 "常驻提升层 <= 3"。
两者不冲突: 前者是短时列表行级提升 (动画期间), 后者是常驻提升层数。报告引用时必须写清
"常驻" 与 "短时", 不要合并成一个数字。

### 3.2 层的算术 (为什么层数要控制)

- 960x540 CSS px, dpr 1.75 => 1680x945 设备像素。
- 注意: Windows 175% 缩放不等于游戏窗口被放大。GMod 主进程是 per-monitor DPI aware
  ([本机实测] DPI_AWARENESS=2, 2026-10-18), 系统不对游戏窗口做位图缩放; 游戏实际分辨率需用
  ScrW/ScrH 确认 (待测 A3)。1.75 只影响 CEF 内部按多少设备像素渲染页面 (dsf), 是否生效看 A1/A2 实测。
- RGBA 每像素 4 字节: 1680 x 945 x 4 = 6,350,400 字节 = 约 6.06 MiB/层 [算术]。
- 3 层约 18.2 MiB; 10 层约 60.6 MiB, 而且每帧都要混合这些层。
- dpr 若实测为 1: 960 x 540 x 4 = 2,073,600 字节 = 约 1.98 MiB/层, 成本约 1/3。
  所以 dpr 实测结果直接决定所有"面积类"预算的系数, 是 A1 待测项的第一优先级。

### 3.3 重排/重绘的判定原则

- 只有 layout 属性 (width/height/position 属性/margin/padding/font-size/display 等) 改才重排;
  只改 paint 属性 (color/background/border-color/box-shadow 等) 只重绘;
  只改 composite 属性 (transform/opacity) 只合成 [文档: Chromium GPU compositing 的分层与合成模型]。
- 一次 rAF 里"读布局再写样式"交替进行 = 强制同步布局 (layout thrashing), 是 renderer 主线程
  最容易被忽视的杀手; 读操作集中在前, 写操作集中在后。
- transform/opacity 动画的层由合成器处理, 主线程不参与; 但层数过多时合成本身变贵。

### 3.4 动画帧率

- 目标 60 fps: 每帧 16.67 ms; 但 CEF 面板动画通常由 renderer 的 rAF/合成器驱动, 与游戏帧率不同步。
  游戏 300 fps 时 CEF 面板仍可能按 60 Hz 更新, 表现为"面板只有 60fps 的顺滑度", 这不是 bug [建议, 待实测]。
- 建议: 面板内动画用 CSS transform/opacity + Web Animations; 不要用 setInterval 改样式;
  rAF 里只做必要的逻辑, 不做布局读取。
- 低帧率排查顺序: 先看 renderer CPU (哪个线程), 再看游戏主线程 (Lua 回调/绘制),
  再看 GPU/纹理上传, 最后才怀疑 CSS 写法。

---

## 4. CEF 生命周期与常驻成本

| 阶段 | 发生什么 | 成本/风险 | 依据 |
|---|---|---|---|
| 游戏启动 | CEF 进程随主菜单启动 (main menu 是 asset:// html) | 常驻 renderer + network utility 进程; 启动阶段多 6-7 秒出现 [本机实测] | 01 第 3 节 |
| 第一个 DHTML 面板 | 创建浏览器实例、HTML 材质、渲染目标 | 面板级常驻内存; 材质名 __vgui_texture_N | wiki Panel:GetHTMLMaterial |
| 加载页面 | asset:// 资源、字体、图片解码 | 首次加载有解析/解码峰值; 之后走缓存 | wiki OpenURL 限制 |
| 可见 + 绘制 | Paint 触发材质更新; CEF 光栅 | 每帧机会成本 (面积 x 更新频率) | wiki UpdateHTMLTexture 说明 |
| 不可见 | 不 Paint => 材质不刷新; Think 不跑 => JS 队列不处理 | 游戏侧成本降为 0; CEF 内部是否继续跑 JS 未验证 | wiki DHTML:QueueJavascript |
| resize | 重建/扩容材质与渲染目标 | 泄漏 (#5011); 差值越大泄漏越多 | issue #5011 |
| 创建/销毁循环 | 反复 vgui.Create/DHTML | 数小时后崩溃风险 (#6882); 材质/RT 不释放 | issue #6882 + #5011 评论 |
| 游戏退出 | 进程回收 | 无 | - |

本机空闲 CPU 参考 [本机实测, 两点采样]:
- 2026-10-18 00:43 (游戏运行约 60 分钟): 主进程 TotalProcessorTime 2980.2 s, renderer 4.4 s, utility 1.3 s。
- 2026-10-18 00:55 (12.4 分钟后): 主进程 3763.9 s (+783.7 s), renderer 4.4 s (+0.0 s), utility 1.3 s (+0.0 s)。
结论: 12 分钟里游戏主进程持续渲染, 而 CEF renderer/utility 的 CPU 时间没有增长,
**CEF 常驻本身几乎不花 CPU; 贵的是持续重绘/动画/大面积效果**。采样时页面内容未知 (至少包含主菜单,
可能还有 bench 或探测页), 只能当量级参考, 不能当基线; bench 必须在受控页面上重测。

设计动作:
1. 面板全局单例, 打开时复用, 关闭时 SetVisible(false) 而不是销毁 (权衡: 隐藏时仍占一份面板级内存
   -- 材质 + 渲染目标 + 页面堆, 具体量级待测; 单层 backing store 在 dpr 1.75 时约 6.06 MiB, 可作下限参考;
   好处是避免 #6882 的反复创建风险; 待 bench 决定"隐藏保活"还是"低频重建")。
2. 面板尺寸一次定死 960x540, 不做 resize (直接规避 #5011)。
3. 页面加载完成后再注入 JS; 不在 OnDocumentReady 前做任何事。
4. 每次打开面板重新注入当前数据的 JSON, 不依赖页面残留状态。
5. 关闭/隐藏时在 JS 侧 pause 动画 (visibilitychange + paused 标志), 不依赖引擎。

---

## 5. 性能预算表 (可直接引用到报告)

状态列: 待测 / 建议 / 已实测。所有"待测"必须由 bench 补数后才能进最终报告。

bench 用例定义见 bench/README.md (最终版每个用例: 预热 120 帧, 采样 600 帧; 首版为 90/420, 历史运行保留原值。主指标为 SysTime 帧时间的
mean/p50/p95/p99; 辅指标为 CEF 进程 CPU/内存采样与页面 rAF 统计)。下表校准列已按 bench 用例 id 对齐;
bench 结果落地在 bench/results/run_<时间戳>/ 后, 把"状态"改成"已实测"并回填数字。

| 项目 | 预算 (300fps 档) | 校准方法 (bench 用例) | 状态 |
|---|---|---|---|
| 无面板基线帧时间 | 记录实测值 (ms) | baseline_start / baseline_end (同时用于排除机器漂移) | 待测 |
| 面板常驻成本 (纯 CEF 开销) | 记录实测值 | blank 与 baseline 的差值 | 待测 |
| UI 游戏主线程增量 | <= 0.7 ms | blank/static 与 baseline 的帧时间差 (SysTime delta) | 待测 |
| CEF renderer 主线程每帧 | <= 2 ms | process_samples.csv 的 renderer CPU 时间差分 + 页面 rAF 统计 | 待测 |
| 面板常驻 DOM 节点 | <= 1500 | static_small / static_2000 / static_5000 / static_10000 成本曲线 | 待测 |
| 提升层数 | <= 3 常驻 | anim_transform 与 anim_opacity 对比 + 代码审查 (bench 不直接给层数) | 待测 |
| 同时动画元素 | <= 30 (bench 压 40 个) | anim_transform (40 个动画) | 待测 |
| backdrop-filter 面积 | <= 面板 10% 且非持续动画 | backdrop_small / backdrop_static / backdrop_full | 待测 |
| filter: blur 面积 | 0 个常驻大面积; 小面积静态 | filter_blur_anim (全屏滤镜动画上限) | 待测 |
| 全屏动画背景 | 0 | bg_conic_transform 与 bg_conic_paint 对比 (变换 vs 每帧重绘) | 待测 |
| 桥回调 | <= 100 次/秒 | bench 未覆盖; 用 B7 自建压测 | 待测 |
| 每帧 DOM 变更 | <= 50 节点 | bench 未覆盖; 需自建页面或性能差分 | 待测 |
| 字体 | <= 2 家族, <= 3 字重 | bench 未覆盖; 用 B11 / C7 自建 | 待测 |
| 图片 | 解码总量 <= 2 MB; 按显示尺寸 | bench 未覆盖; 用内存采样估算 | 待测 |
| 隐藏面板 | JS 动画暂停; 游戏侧 0 成本 | hidden_anim (采样前隐藏动画页) | 待测 |
| 面板创建次数 | 1 次/会话 (复用) | 代码审查 + B5 | 建议 |
| resize 次数 | 0 | 代码审查 (bench 不测 resize) | 建议 |
| 长列表 | > 200 行虚拟化 | list_full_2000 与 list_virtual_2000 对比 | 待测 |

### 5.1 默认推荐配置 (可直接写进报告)

| 项 | 默认值 | 理由 |
|---|---|---|
| 载体 | 单实例 DHTML/CEF 面板, 固定 960x540 | 现代视觉; 规避 #5011 resize 泄漏; 复用规避 #6882 |
| 面板生命周期 | 创建 1 次, 隐藏保活, 不 resize, 不反复销毁 | 见 01 文档第 4 节 |
| 动画 | 只允许 transform / opacity; 同时动画元素 <= 30 | 合成属性, 成本可控; 见第 2 节 |
| 毛玻璃 | 默认关闭; 打开时仅限小面积静态卡片 (<= 面板 10%) | 软件合成下 backdrop-filter 是明确成本项 |
| 全屏动画背景 | 禁止 | 全屏重绘 + 软件合成 |
| filter: blur | 仅静态小面积; 不做动画 | 逐像素 CPU 卷积 |
| 提升层 | 常驻 <= 3; 列表行级 will-change 只在动画期间 | 层内存约 6.06 MiB/层 (dpr 1.75 时) |
| DOM | 常驻 <= 1500; 长列表 > 200 行虚拟化 | 见第 3 节; 以 bench 结果校准 |
| 字体 | 2 家族, <= 3 字重, woff2 本地 | 首次加载与光栅成本 |
| 桥 | 批量数据一次 JSON; 交互事件 JS 侧节流; 回调 <= 100 次/秒 | 回调在游戏主线程 |
| 隐藏 | JS 侧主动 pause 动画/定时器 | 不依赖引擎隐藏行为 (待测 B1/B2) |
| 主题切换 | 一次性切换, 不做整面板逐帧过渡 | 避免全树样式重算 |

---

## 6. 审查清单 (可勾选, 报告可直接引用)

布局/合成:
- [ ] 面板尺寸固定 960x540, 无任何 resize 代码路径 (#5011)。
- [ ] 动画只改 transform / opacity, 不改 width/height/top/left/margin/padding/font-size。
- [ ] 全屏/大面积区域没有常驻 backdrop-filter 或 filter: blur。
- [ ] 毛玻璃只出现在小面积静态卡片上, 且有"关闭毛玻璃"降级开关。
- [ ] 提升层 (will-change / 3D transform / 动画层) 总数 <= 3, 且动画结束移除 will-change。
- [ ] 大区块用 contain: layout paint 隔离; 长页面/离屏区块用 content-visibility: auto + contain-intrinsic-size。
- [ ] 没有全屏动画背景; 动态背景只在小面积或低帧率更新。
- [ ] 盒子阴影/圆角没有出现在长列表每一行 (或已实测可接受)。

CSS/CEF 86 兼容:
- [ ] 没有 color-mix / :is / :where / :has / @container / aspect-ratio / 裸 inset / 裸 mask-image。
- [ ] backdrop-filter 无前缀; mask 用 -webkit- 前缀; (本机探针口径)。
- [ ] 不存在"用 JS 每帧补偿不支持 CSS"的逻辑 (每帧 toggle class / 每帧改根变量 / 每帧读布局)。
- [ ] 主题切换一次性完成, 不是每帧过渡整个面板。
- [ ] 字体 <= 2 家族、<= 3 字重, 全部 woff2 本地, 无 CDN。

JS/桥:
- [ ] JS 注入发生在 OnDocumentReady 之后, 且有幂等/就绪检查。
- [ ] 桥回调里没有重活 (复杂计算/大量 Lua 表操作); 大批量数据一次 JSON 注入。
- [ ] 高频事件 (mousemove/scroll/resize/输入) 在 JS 侧节流/防抖后再过桥。
- [ ] 没有 setInterval 驱动的动画; rAF 中不做同步布局读取。
- [ ] 单次 JS 长任务 <= 8 ms (用 performance.now 采样验证)。
- [ ] 隐藏/关闭时 JS 动画暂停 (visibilitychange), 定时器清理。
- [ ] 面板复用, 不反复 vgui.Create/DHTML 创建销毁 (#6882)。
- [ ] 不依赖 resize 后的渲染正确性 (面板不 resize)。
- [ ] 不内嵌 YouTube/mp4 视频 (#5644 / #3148)。

测量/验证:
- [ ] bench 有"无面板基线"与"开面板"两组帧时间, 差值可归因。
- [ ] 有 2000 / 5000 节点对照, 有 transform 动画、毛玻璃、全屏背景、隐藏面板对照。
- [ ] 所有结论数字标了来源 (本机 bench / 本机探针 / 外部 URL / 建议值)。
- [ ] dpr / 面板物理像素 已实测 (A1/A2), 面积类预算按实测 dpr 修正。

---

## 7. 本机待测清单 (与 01 文档第 5 节合并使用)

渲染层与桥的待测项见 research/01-render-layers.md 第 5 节 (A1-A3, B1-B12)。本文新增:

- [ ] C1 面板主线程成本拆分: 用 panel:Paint 内计时 / 外部 SysTime 差分, 拆出
      "桥回调 / 面板绘制 / 材质更新" 三部分; 对应预算表的 UI 主线程增量。
- [ ] C2 renderer 主线程成本: 面板内用 performance.now + Long Task 观察 (CEF 86 是否支持
      PerformanceObserver longtask? 待验证), 记录 1 秒内长任务数。
- [ ] C3 毛玻璃面积-成本曲线: backdrop-filter blur 20px 在 100x100 / 300x150 / 600x300 / 900x480
      四档的帧时间差, 拟合"面积 -> ms"。
- [ ] C4 filter: blur 半径-成本曲线: 半径 4/10/20/40 在固定面积下的帧时间差。
- [ ] C5 层数-成本: 1/3/5/10 个 will-change 图层叠加的帧时间与内存 (renderer Private Bytes)。
- [ ] C6 content-visibility: auto 在 2000/5000 节点长列表上的滚动帧时间改善量。
- [ ] C7 字体成本: 加载 1/2/3 个 woff2 家族与 300 个内联 SVG 图标的首次渲染与滚动帧时间。
- [ ] C8 隐藏面板 CPU: visible=false 后 renderer CPU 时间 60 秒增量 (有动画 vs 无动画)。
- [ ] C9 面板纹理更新频率: 静态页 vs 每帧 rAF 改 DOM 的 renderer CPU 与游戏帧时间。
- [ ] C10 桥回调成本: 每次 AddFunction 回调的空 Lua 函数耗时; 100 次/帧时的游戏帧时间。

### 7.1 与 BRIEF 的 bench 对照表

BRIEF 第 7 节要求 -> bench 实际用例 (bench/README.md 定义) -> 建议判据。
判据是起始值, 最终以 bench 的实测分布为准; 结果文件在 bench/results/run_<时间戳>/results.json。

| BRIEF 项 | bench 用例 id | 测什么/怎么判 | 对应预算项 |
|---|---|---|---|
| 无面板基线 | baseline_start, baseline_end | 空场景帧时间分布; 两者接近说明无漂移 | 基线 |
| 静态页 | blank | 纯面板+CEF 常驻成本 = blank - baseline; 目标 <= 0.3 ms | 面板常驻成本 |
| 2000 / 5000 节点 | static_2000, static_5000, (static_10000) | 节点成本曲线; 2000 增量 <= 0.5 ms; 5000 若 > 1 ms 则强制虚拟化 | DOM 节点预算 |
| transform 动画 | anim_transform (40 个动画) | 目标游戏主线程增量 <= 0.5 ms; 同时观察 renderer CPU 与 rAF | 同时动画元素 |
| backdrop-filter 小面积 | backdrop_small, backdrop_static | 静态与动画各测; 静态增量 <= 0.5 ms; 动画增量 <= 1 ms | 毛玻璃面积预算 |
| 全屏动画背景 | bg_conic_transform, bg_conic_paint | 变换版 vs 重绘版对比, 量化比值; 预计重绘版 > 2 ms, 默认禁止 | 全屏动画背景 = 0 |
| 隐藏面板 | hidden_anim | 采样前隐藏动画页; 帧时间增量约 0 且 JS 停止才可直接依赖 | 隐藏面板 |
| (附加) 滤镜动画上限 | filter_blur_anim | 全屏 filter 动画成本上限, 用于说明为什么禁止 | filter 面积预算 |
| (附加) 列表虚拟化收益 | list_full_2000, list_virtual_2000 | 全量 vs 虚拟化的帧时间差, 作为 > 200 行虚拟化的依据 | 长列表 |
| (附加) 透明度动画 | anim_opacity | 与 anim_transform 对比, 验证 "opacity 同为合成属性" 是否在本机成立 | 同时动画元素 |

---

## 8. 引用

- Chromium GPU Accelerated Compositing (分层/合成/层内存):
  https://www.chromium.org/developers/design-documents/gpu-accelerated-compositing-in-chrome/
- Chromium Multi-process Architecture:
  https://www.chromium.org/developers/design-documents/multi-process-architecture/
- MDN will-change: https://developer.mozilla.org/en-US/docs/Web/CSS/will-change
- MDN contain: https://developer.mozilla.org/en-US/docs/Web/CSS/contain
- MDN content-visibility: https://developer.mozilla.org/en-US/docs/Web/CSS/content-visibility
- MDN backdrop-filter: https://developer.mozilla.org/en-US/docs/Web/CSS/backdrop-filter
- MDN filter: https://developer.mozilla.org/en-US/docs/Web/CSS/filter
- MDN Animation performance and frame rate:
  https://developer.mozilla.org/en-US/docs/Web/Performance/Animation_performance_and_frame_rate
- caniuse CSS Containment: https://caniuse.com/css-containment
- caniuse CSS content-visibility: https://caniuse.com/css-content-visibility
- caniuse CSS Container Queries: https://caniuse.com/css-container-queries
- caniuse :has(): https://caniuse.com/css-has
- caniuse CSS Nesting: https://caniuse.com/css-nesting
- caniuse CSS Backdrop Filter: https://caniuse.com/css-backdrop-filter
- GMod wiki Panel:UpdateHTMLTexture: https://wiki.facepunch.com/gmod/Panel:UpdateHTMLTexture
- GMod wiki Panel:GetHTMLMaterial: https://wiki.facepunch.com/gmod/Panel:GetHTMLMaterial
- issue #5011: https://github.com/Facepunch/garrysmod-issues/issues/5011
- issue #6882: https://github.com/Facepunch/garrysmod-issues/issues/6882
- 本机 CEF 能力探针 (前代数据, 只当线索, 本机 2026-10-14):
  D:/程序/harness远程/ultra-ulx-4x-体检/design-skills/techniques/gmod-cef-capabilities.md
- 本机进程与 CEF 版本: 2026-10-18 00:43 Win32_Process 枚举 + libcef.dll 文件版本 (见 01 第 3 节)