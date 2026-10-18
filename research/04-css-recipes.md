# CEF 86 可用 CSS 组件配方

状态: 研究稿, 2026-10-18, style-researcher (task-2).
目标环境: Garry's Mod 13 64-bit, DHTML(CEF) 内核 Chromium 86.0.4240.198, 960x540 悬浮面板, 5px 间距, Lucide 内联图标.
用法: 下面的 CSS 全部是可直接复制进 demo 的真实代码, 按段落地; 每段标注依赖、CEF 86 支持状态与性能等级.
约束: 不用 color-mix / :is / :where / :has / @container / aspect-ratio / 裸 inset / 裸 mask-image; 不用外部字体与 CDN; 注释纯 ASCII 英文.

---

## 0. 使用说明

### 0.1 兼容性图例

| 标记 | 含义 |
|---|---|
| [C86-OK] | 本机 CEF 86 探针实测可用 (来源: ultra-ulx-4x-体检/design-skills/techniques/gmod-cef-capabilities.md) |
| [C86-INF] | 未进探针, 按 Chromium 86 基线推断可用; 需本机面板验证 |
| [NO] | 明确不可用或本项目禁用, 不要写进 demo |

已实测可用 (探针): backdrop-filter (无前缀), clamp(), flex gap, conic-gradient, @property, transition of custom props, -webkit-mask-image, mix-blend-mode, filter: blur, scroll-behavior, overscroll-behavior, position: sticky, transform 3d, will-change, Web Animations, rAF, prefers-reduced-motion, IntersectionObserver, ResizeObserver.
已实测不可用 (探针): color-mix(), :is(), :where(), :has(), CSS nesting, @container, aspect-ratio, 裸 inset, 裸 mask-image, -webkit-backdrop-filter.

### 0.2 性能等级

| 等级 | 含义 | 本配方里的例子 |
|---|---|---|
| A | 合成层动画或一次性静态绘制, 高频使用也安全 | 颜色切换, transform 位移, 静态光斑, 静态描边 |
| B | 小面积重绘或每帧样式重算, 只用于短时/小区 | 边框流光 (小卡片), @property 渐变, 阴影过渡 |
| C | 大面积极光/模糊/常驻循环, 必须先 bench 再决定 | backdrop-filter, filter: blur 动画, 全屏扫描线 |
| - | 纯静态, 无动画 | 布局, 边框, 圆角 |

### 0.3 与候选方向的关系

配方默认使用 02 文档的"方向 A: 深色高密度"作为 token 默认值, 这是候选值, 待机主拍板.
:root[data-theme="light"] 提供方向 B 的 token; :root[data-theme="hud"] 提供方向 C 的 token.
组件结构不变, 只换变量; 不允许为某个方向复制一套组件 CSS.

### 0.4 文件组织建议

demo 内建议拆成: tokens.css (第 1 节), base.css (第 2 节), components.css (第 3 到 17 节), motion.css (第 18 节), utilities.css (第 19 节), frame.css (第 20 节).
asset:// 下不能 fetch, 用 <link rel="stylesheet"> 按顺序引入; 不使用 ES modules.

---

## 1. 设计 token

依赖: CSS 自定义属性 (Chromium 49+, 可用), color-scheme (Chromium 81+, [C86-INF]).
性能: 静态.

```css
/* tokens.css - candidate direction A (dark high density). Owner decision pending. */
:root {
  color-scheme: dark;

  /* surfaces and lines */
  --bg-canvas: #0a0b0d;
  --bg-surface: #121418;
  --bg-raised: #191c22;
  --bg-hover: #1f232b;
  --bg-active: #252a34;
  --line: #2a2e37;
  --line-strong: #3a3f4b;
  --line-control: #5e6677;

  /* text */
  --text-1: #f2f4f8;
  --text-2: #a9b1be;
  --text-3: #858f9e;
  --text-disabled: #555c68;

  /* accent and semantic */
  --accent: #7b8cff;
  --accent-hover: #96a4ff;
  --accent-pressed: #6678f2;
  --on-accent: #0a0b0d;
  --success: #3dd68c;
  --warning: #f5b84d;
  --danger: #ff6b6b;
  --info: #64b5ff;
  --on-danger: #0a0b0d;
  --focus: #7b8cff;

  /* soft fills: literal rgba, never color-mix */
  --accent-soft: rgba(123, 140, 255, 0.12);
  --accent-soft-strong: rgba(123, 140, 255, 0.2);
  --danger-soft: rgba(255, 107, 107, 0.12);
  --success-soft: rgba(61, 214, 140, 0.12);
  --warning-soft: rgba(245, 184, 77, 0.12);
  --overlay: rgba(0, 0, 0, 0.56);

  /* material helpers */
  --inset-hi: rgba(255, 255, 255, 0.06);
  --sheen: rgba(255, 255, 255, 0.08);
  --grain: rgba(255, 255, 255, 0.02);
  --glow: rgba(123, 140, 255, 0.1);
  --glass-fill: rgba(18, 20, 24, 0.86);
  --scroll-thumb: rgba(242, 244, 248, 0.16);
  --scroll-thumb-hover: rgba(242, 244, 248, 0.26);

  /* elevation */
  --shadow-overlay: 0 8px 24px rgba(0, 0, 0, 0.55), 0 0 0 1px rgba(255, 255, 255, 0.08);
  --shadow-pop: 0 4px 12px rgba(0, 0, 0, 0.45);
  --shadow-glow: 0 0 20px rgba(123, 140, 255, 0.1);

  /* spacing: 5px grid, the project hard rule */
  --sp-1: 5px;
  --sp-2: 10px;
  --sp-3: 15px;
  --sp-4: 20px;
  --sp-5: 25px;
  --sp-6: 30px;

  /* typography: Windows Chinese has real 400 and 700 only */
  --font-ui: "Segoe UI", "Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans SC", sans-serif;
  --font-mono: Consolas, "Microsoft YaHei UI", monospace;
  --fs-display: 20px;
  --lh-display: 25px;
  --fs-title: 16px;
  --lh-title: 22px;
  --fs-body: 14px;
  --lh-body: 20px;
  --fs-dense: 13px;
  --lh-dense: 18px;
  --fs-meta: 12px;
  --lh-meta: 16px;
  --fw-regular: 400;
  --fw-strong: 700;

  /* shape */
  --r-control: 5px;
  --r-card: 8px;
  --r-overlay: 10px;
  --r-pill: 999px;

  /* motion */
  --dur-instant: 70ms;
  --dur-fast: 120ms;
  --dur-base: 160ms;
  --dur-slow: 200ms;
  --ease-standard: cubic-bezier(0.2, 0, 0, 1);
  --ease-enter: cubic-bezier(0.16, 1, 0.3, 1);
  --ease-exit: cubic-bezier(0.4, 0, 1, 1);

  /* density */
  --row-h: 30px;
  --row-h-header: 25px;
  --h-control: var(--row-h);
  --pad-panel: var(--sp-2);
  --pad-card: var(--sp-2);
  --gap-group: var(--sp-3);

  /* stacking */
  --z-sticky: 10;
  --z-dropdown: 20;
  --z-tooltip: 30;
  --z-modal: 40;
  --z-toast: 50;
}

/* Candidate direction B: light high whitespace. Owner decision pending. */
:root[data-theme="light"] {
  color-scheme: light;
  --bg-canvas: #f5f5f3;
  --bg-surface: #ffffff;
  --bg-raised: #ffffff;
  --bg-hover: #f0f0ed;
  --bg-active: #e9e9e5;
  --line: #e3e1dc;
  --line-strong: #c9c6bf;
  --line-control: #8f8a81;
  --text-1: #1b1c1e;
  --text-2: #5c6067;
  --text-3: #63676e;
  --text-disabled: #a8a49b;
  --accent: #2f5fe0;
  --accent-hover: #2452cc;
  --accent-pressed: #1a44b5;
  --on-accent: #ffffff;
  --success: #1b7f3b;
  --warning: #8a5a00;
  --danger: #c42b2b;
  --info: #0b63c5;
  --on-danger: #ffffff;
  --focus: #2f5fe0;
  --accent-soft: rgba(47, 95, 224, 0.08);
  --accent-soft-strong: rgba(47, 95, 224, 0.14);
  --danger-soft: rgba(196, 43, 43, 0.08);
  --success-soft: rgba(27, 127, 59, 0.08);
  --warning-soft: rgba(138, 90, 0, 0.1);
  --overlay: rgba(20, 20, 18, 0.35);
  --inset-hi: rgba(255, 255, 255, 0.9);
  --sheen: rgba(255, 255, 255, 0.5);
  --grain: rgba(20, 20, 18, 0.012);
  --glow: rgba(47, 95, 224, 0.08);
  --glass-fill: rgba(255, 255, 255, 0.9);
  --scroll-thumb: rgba(27, 28, 30, 0.22);
  --scroll-thumb-hover: rgba(27, 28, 30, 0.34);
  --shadow-overlay: 0 12px 32px rgba(20, 20, 18, 0.14), 0 0 0 1px rgba(20, 20, 18, 0.06);
  --shadow-pop: 0 4px 12px rgba(20, 20, 18, 0.08);
  --shadow-glow: 0 4px 16px rgba(47, 95, 224, 0.08);
  --r-control: 8px;
  --r-card: 10px;
  --r-overlay: 16px;
}

/* Candidate direction C: game HUD. Owner decision pending. */
:root[data-theme="hud"] {
  color-scheme: dark;
  --bg-canvas: #05070c;
  --bg-surface: #0b101a;
  --bg-raised: #121a28;
  --bg-hover: #182337;
  --bg-active: #1f2c44;
  --line: #1e2a40;
  --line-strong: #33435f;
  --line-control: #506383;
  --text-1: #eaf2ff;
  --text-2: #a6b8d4;
  --text-3: #7386a8;
  --text-disabled: #46536b;
  --accent: #00e5ff;
  --accent-hover: #66f0ff;
  --accent-pressed: #00c4db;
  --on-accent: #001014;
  --success: #b8ff45;
  --warning: #ffc53d;
  --danger: #ff5252;
  --info: #00e5ff;
  --on-danger: #1a0010;
  --focus: #00e5ff;
  --accent-soft: rgba(0, 229, 255, 0.1);
  --accent-soft-strong: rgba(0, 229, 255, 0.16);
  --danger-soft: rgba(255, 82, 82, 0.12);
  --success-soft: rgba(184, 255, 69, 0.1);
  --warning-soft: rgba(255, 197, 61, 0.12);
  --overlay: rgba(0, 0, 0, 0.62);
  --inset-hi: rgba(0, 229, 255, 0.1);
  --sheen: rgba(0, 229, 255, 0.12);
  --grain: rgba(0, 229, 255, 0.03);
  --glow: rgba(0, 229, 255, 0.14);
  --glass-fill: rgba(11, 16, 26, 0.88);
  --scroll-thumb: rgba(234, 242, 255, 0.18);
  --scroll-thumb-hover: rgba(234, 242, 255, 0.3);
  --shadow-overlay: 0 8px 24px rgba(0, 0, 0, 0.6), 0 0 0 1px rgba(0, 229, 255, 0.16);
  --shadow-pop: 0 4px 12px rgba(0, 0, 0, 0.5);
  --shadow-glow: 0 0 12px rgba(0, 229, 255, 0.18);
  --r-control: 2px;
  --r-card: 2px;
  --r-overlay: 2px;
}

/* Density modes. Comfortable is recommended when direction B is chosen. */
:root[data-density="compact"] {
  --row-h: 25px;
  --pad-panel: var(--sp-2);
  --pad-card: var(--sp-2);
  --gap-group: var(--sp-2);
}
:root[data-density="comfortable"] {
  --row-h: 35px;
  --pad-panel: var(--sp-3);
  --pad-card: var(--sp-3);
  --gap-group: var(--sp-4);
}
```

说明:
- 深色 token 的对比度在 02 文档 3.A 表中逐项给出, 全部由 WCAG 公式计算.
- --line 是装饰线 (约 1.3:1), --line-control 是功能边界 (>= 3:1). 两者不能混用.
- 语义软色全部写死 rgba, 因为 color-mix() 在 CEF 86 不可用; 换主题时软色也要跟着换.

---

## 2. 重置与基础

依赖: box-sizing, CSS 变量, flex gap (探针确认).
性能: 静态.

```css
/* base.css - reset and document defaults. */
*,
*::before,
*::after {
  box-sizing: border-box;
}

html,
body {
  margin: 0;
  padding: 0;
  height: 100%;
  overflow: hidden;
  background: var(--bg-canvas);
  color: var(--text-1);
  font-family: var(--font-ui);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  font-weight: var(--fw-regular);
  -webkit-text-size-adjust: 100%;
}

body {
  /* no font smoothing override: keep Windows default rendering */
  text-rendering: optimizeLegibility;
}

h1, h2, h3, h4, p, ul, ol, figure {
  margin: 0;
  padding: 0;
}

ul, ol {
  list-style: none;
}

button,
input,
select,
textarea {
  margin: 0;
  font: inherit;
  color: inherit;
  background: none;
  border: 0;
  border-radius: 0;
}

button {
  cursor: pointer;
}

a {
  color: var(--accent);
  text-decoration: none;
}

a:hover {
  color: var(--accent-hover);
}

::selection {
  background: var(--accent-soft-strong);
  color: var(--text-1);
}

/* utility: single-line ellipsis without flex overflow bugs */
.ellipsis {
  min-width: 0;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}

.svg-icon {
  display: inline-block;
  flex: none;
  width: 16px;
  height: 16px;
  vertical-align: -3px;
  fill: none;
  stroke: currentColor;
  stroke-width: 2;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.svg-icon--20 { width: 20px; height: 20px; }
.svg-icon--24 { width: 24px; height: 24px; }
```

注意事项:
- html/body overflow: hidden 是 960x540 固定窗口的前提; 滚动只发生在内部容器.
- Lucide SVG 的 stroke 属性写在标记里或这里统一设置, 不要在 CSS 里改 stroke-width 做视觉加粗.
- 不要加 -webkit-font-smoothing: antialiased (Windows 上会变淡).

---

## 3. 焦点环

依赖: :focus-visible (Chromium 86 基线, [C86-INF]).
性能: 静态 (无动画, 立即出现).

```css
/* focus.css - visible focus for keyboard users, mouse clicks stay clean. */
:focus {
  outline: 2px solid var(--focus);
  outline-offset: 2px;
}

/* Chrome 86 supports :focus-visible; if a future engine does not, the
   rule is ignored and the plain :focus ring above remains as fallback. */
:focus:not(:focus-visible) {
  outline: none;
}

/* containers that must show the ring around a group */
.focus-ring:focus-within {
  outline: 2px solid var(--focus);
  outline-offset: 2px;
}

/* dark surfaces need a gap between ring and surface for contrast */
.on-dark-surface:focus-visible {
  outline-offset: 2px;
}
```

说明:
- 焦点环 2px, offset 2px; 焦点环颜色与背景对比度 >= 3:1 (A: 6.18, B: 5.02, C: 12.37).
- 禁止写成 outline: none 而不给替代; 上面第二段只在 :focus-visible 生效时移除鼠标焦点的环.
- 容器内部滚动时, 给容器 padding 留出 2px 以上空间, 防止焦点环被 overflow 裁剪.

---

## 4. 按钮

依赖: flex gap (探针确认), transform, transition, var().
性能: A (只动 transform 与颜色).

```css
/* button.css - heights follow the 5px grid: 25 / 30 / 35. */
.btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: var(--sp-1);
  height: var(--h-control);
  padding: 0 var(--sp-2);
  border: 1px solid transparent;
  border-radius: var(--r-control);
  background: transparent;
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  font-weight: var(--fw-regular);
  white-space: nowrap;
  user-select: none;
  transition:
    background-color var(--dur-fast) var(--ease-standard),
    border-color var(--dur-fast) var(--ease-standard),
    color var(--dur-fast) var(--ease-standard),
    transform var(--dur-instant) var(--ease-standard);
}

.btn:hover {
  background: var(--bg-hover);
}

.btn:active {
  background: var(--bg-active);
  transform: translate3d(0, 1px, 0);
}

.btn[disabled],
.btn[aria-disabled="true"] {
  cursor: default;
  color: var(--text-disabled);
  background: transparent;
  border-color: var(--line);
  transform: none;
}

.btn .svg-icon {
  width: 16px;
  height: 16px;
}

.btn--primary {
  background: var(--accent);
  border-color: var(--accent);
  color: var(--on-accent);
}

.btn--primary:hover {
  background: var(--accent-hover);
  border-color: var(--accent-hover);
}

.btn--primary:active {
  background: var(--accent-pressed);
  border-color: var(--accent-pressed);
}

.btn--secondary {
  background: var(--bg-raised);
  border-color: var(--line-control);
  color: var(--text-1);
}

.btn--secondary:hover {
  background: var(--bg-hover);
  border-color: var(--line-strong);
}

.btn--ghost {
  background: transparent;
  border-color: transparent;
  color: var(--text-2);
}

.btn--ghost:hover {
  background: var(--bg-hover);
  color: var(--text-1);
}

.btn--danger {
  background: var(--danger);
  border-color: var(--danger);
  color: var(--on-danger);
}

.btn--danger:hover {
  background: var(--danger);
  border-color: var(--danger);
  /* no extra brightening: danger color is already at the top of the scale */
  opacity: 0.9;
}

.btn--danger:active {
  transform: translate3d(0, 1px, 0);
  opacity: 0.82;
}

.btn--icon {
  width: var(--h-control);
  padding: 0;
}

.btn--sm {
  height: var(--sp-5);
  padding: 0 var(--sp-1);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}

.btn--lg {
  height: 35px;
  padding: 0 var(--sp-3);
}

.btn--pill {
  border-radius: var(--r-pill);
}

/* optional: cheap sheen on primary buttons, hover only, compositor only */
.btn--sheen {
  position: relative;
  overflow: hidden;
}

.btn--sheen::after {
  content: "";
  position: absolute;
  top: 0;
  bottom: 0;
  left: 0;
  width: 40%;
  pointer-events: none;
  background: linear-gradient(100deg, transparent 0%, var(--sheen) 50%, transparent 100%);
  opacity: 0;
  transform: translate3d(-120%, 0, 0);
}

.btn--sheen:hover::after {
  animation: sheen-sweep 600ms var(--ease-standard);
}
```

使用说明:
- 主按钮用 --on-accent 深色文字 (A 方向对比度 6.6:1); 不要用白字.
- 按钮高度随密度 token 变化; 不要写死 30px.
- 危险按钮不做大面积红色背景, 只在确认类按钮使用.
- .btn--sheen 只给每屏 1 到 2 个主行动按钮用, 不要给所有按钮加.

HTML 结构 (图标内联 Lucide 路径):
```html
<button class="btn btn--primary">
  <svg class="svg-icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14"></path></svg>
  新建
</button>
```

## 5. 开关

依赖: :checked 相邻选择器, transform, transition, :focus-visible ([C86-INF]).
性能: A.

```css
/* switch.css - 30x15 track on the 5px grid, 11px thumb, 70ms movement. */
.switch {
  position: relative;
  display: inline-flex;
  align-items: center;
  gap: var(--sp-2);
  cursor: pointer;
  user-select: none;
}

.switch__input {
  position: absolute;
  top: 0;
  left: 0;
  width: 1px;
  height: 1px;
  margin: 0;
  opacity: 0;
}

.switch__track {
  position: relative;
  flex: none;
  width: 30px;
  height: 15px;
  border: 1px solid var(--line-control);
  border-radius: var(--r-pill);
  background: var(--bg-active);
  transition:
    background-color var(--dur-instant) var(--ease-standard),
    border-color var(--dur-instant) var(--ease-standard);
}

.switch__thumb {
  position: absolute;
  top: 1px;
  left: 1px;
  width: 11px;
  height: 11px;
  border-radius: var(--r-pill);
  background: var(--text-3);
  transition:
    transform var(--dur-instant) var(--ease-standard),
    background-color var(--dur-instant) var(--ease-standard);
}

.switch__input:checked + .switch__track {
  background: var(--accent-soft-strong);
  border-color: var(--accent);
}

.switch__input:checked + .switch__track .switch__thumb {
  transform: translate3d(15px, 0, 0);
  background: var(--accent);
}

.switch__input:focus-visible + .switch__track {
  outline: 2px solid var(--focus);
  outline-offset: 2px;
}

.switch__input:disabled + .switch__track {
  cursor: default;
  opacity: 0.45;
}

.switch__label {
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
}
```

结构 (input 必须保留, 不能 display: none, 否则失焦):
```html
<label class="switch">
  <input class="switch__input" type="checkbox" aria-label="启用白名单">
  <span class="switch__track"><span class="switch__thumb"></span></span>
  <span class="switch__label">启用白名单</span>
</label>
```

---

## 6. 复选框

依赖: :checked, ::after, transform, transition.
性能: A.

```css
/* checkbox.css - 15x15 box, pure CSS check mark, no SVG data URI needed. */
.check {
  position: relative;
  display: inline-flex;
  align-items: center;
  gap: var(--sp-2);
  cursor: pointer;
  user-select: none;
}

.check__input {
  position: absolute;
  top: 0;
  left: 0;
  width: 1px;
  height: 1px;
  margin: 0;
  opacity: 0;
}

.check__box {
  position: relative;
  flex: none;
  width: 15px;
  height: 15px;
  border: 1px solid var(--line-control);
  border-radius: 3px;
  background: var(--bg-surface);
  transition:
    background-color var(--dur-instant) var(--ease-standard),
    border-color var(--dur-instant) var(--ease-standard);
}

.check__input:checked + .check__box {
  background: var(--accent);
  border-color: var(--accent);
}

/* indeterminate shares the accent fill, otherwise the dark dash is invisible */
.check__input:indeterminate + .check__box {
  background: var(--accent);
  border-color: var(--accent);
}

.check__input:checked + .check__box::after {
  content: "";
  position: absolute;
  top: 2px;
  left: 4px;
  width: 4px;
  height: 8px;
  border-right: 2px solid var(--on-accent);
  border-bottom: 2px solid var(--on-accent);
  transform: rotate(45deg);
}

.check__input:focus-visible + .check__box {
  outline: 2px solid var(--focus);
  outline-offset: 2px;
}

.check__input:disabled + .check__box {
  cursor: default;
  opacity: 0.45;
}

/* indeterminate state is set from JS: el.indeterminate = true */
.check__input:indeterminate + .check__box::after {
  content: "";
  position: absolute;
  top: 6px;
  left: 3px;
  width: 7px;
  height: 0;
  border-bottom: 2px solid var(--on-accent);
  border-right: 0;
  transform: none;
}

.check__label {
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
}
```

---

## 7. 输入框 / 文本域 / 搜索

依赖: ::placeholder, box-shadow, transition; icon 用内联 SVG.
性能: A (颜色/阴影过渡只在小面积).

```css
/* input.css - control border must be >= 3:1 against the surface. */
.field {
  display: flex;
  flex-direction: column;
  gap: var(--sp-1);
  min-width: 0;
}

.field__label {
  color: var(--text-2);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}

.input {
  display: block;
  width: 100%;
  height: var(--h-control);
  padding: 0 var(--sp-2);
  border: 1px solid var(--line-control);
  border-radius: var(--r-control);
  background: var(--bg-surface);
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  transition:
    border-color var(--dur-fast) var(--ease-standard),
    box-shadow var(--dur-fast) var(--ease-standard);
}

.input:hover {
  border-color: var(--line-strong);
}

.input:focus {
  outline: none;
  border-color: var(--accent);
  box-shadow: 0 0 0 2px var(--accent-soft);
}

.input::placeholder {
  color: var(--text-3);
}

.input[disabled] {
  cursor: default;
  color: var(--text-disabled);
  background: var(--bg-raised);
}

.input[readonly] {
  color: var(--text-2);
  background: var(--bg-raised);
}

.input.is-invalid {
  border-color: var(--danger);
}

.input.is-invalid:focus {
  box-shadow: 0 0 0 2px var(--danger-soft);
}

.field__hint {
  color: var(--text-3);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}

.field__error {
  color: var(--danger);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}

.textarea {
  display: block;
  width: 100%;
  min-height: 75px;
  padding: var(--sp-1) var(--sp-2);
  border: 1px solid var(--line-control);
  border-radius: var(--r-control);
  background: var(--bg-surface);
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  resize: none;
}

.textarea:focus {
  outline: none;
  border-color: var(--accent);
  box-shadow: 0 0 0 2px var(--accent-soft);
}

/* icon inside an input: icon 16px at left 10, text starts at 35 */
.input-wrap {
  position: relative;
  display: flex;
  align-items: center;
  min-width: 0;
}

.input-wrap .svg-icon {
  position: absolute;
  top: 7px;
  left: var(--sp-2);
  width: 16px;
  height: 16px;
  color: var(--text-3);
  pointer-events: none;
}

.input-wrap .input {
  padding-left: 35px;
}
```

说明:
- 输入框高度 30 = 行高 20 + 上下 5; 不要给 input 设置 line-height 以外的垂直 padding.
- 焦点用边框变色 + 2px box-shadow, 不用 outline 叠加; outline 保留给按钮类.
- 占位符颜色 --text-3 在深色底约 5.6:1; 不要用 --text-disabled 做占位符.

---

## 8. 下拉 (select)

依赖: -webkit-appearance: none, ::placeholder 无关; 内联 SVG 箭头; color-scheme 影响原生弹层 ([C86-INF]).
性能: A (静态).

原生 select 的可控部分只有关闭态; 打开后的列表由系统绘制, 颜色不完全可控. 需要完全可控时用 8.2 的自定义 listbox (需要几十行 JS).

```css
/* select-native.css - closed state only; the popup is drawn by the OS. */
.select-wrap {
  position: relative;
  display: block;
  width: 100%;
}

.select-native {
  display: block;
  width: 100%;
  height: var(--h-control);
  padding: 0 35px 0 var(--sp-2);
  border: 1px solid var(--line-control);
  border-radius: var(--r-control);
  background: var(--bg-surface);
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  -webkit-appearance: none;
  appearance: none;
}

.select-native:focus {
  outline: none;
  border-color: var(--accent);
  box-shadow: 0 0 0 2px var(--accent-soft);
}

.select-wrap .svg-icon {
  position: absolute;
  top: 7px;
  right: var(--sp-2);
  width: 16px;
  height: 16px;
  color: var(--text-2);
  pointer-events: none;
}
```

8.2 自定义 listbox (视觉完全可控, 键盘由 JS 负责):
```css
/* select-custom.css - CSS only; JS toggles aria-expanded and handles keys. */
.select {
  position: relative;
  width: 100%;
}

.select__button {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--sp-1);
  width: 100%;
  height: var(--h-control);
  padding: 0 var(--sp-2);
  border: 1px solid var(--line-control);
  border-radius: var(--r-control);
  background: var(--bg-surface);
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  text-align: left;
}

.select__button:hover {
  border-color: var(--line-strong);
}

.select__button[aria-expanded="true"] {
  border-color: var(--accent);
  box-shadow: 0 0 0 2px var(--accent-soft);
}

.select__list {
  position: absolute;
  top: calc(100% + 5px);
  left: 0;
  right: 0;
  z-index: var(--z-dropdown);
  display: none;
  max-height: 175px;
  overflow-y: auto;
  padding: var(--sp-1);
  border: 1px solid var(--line-strong);
  border-radius: var(--r-control);
  background: var(--bg-raised);
  box-shadow: var(--shadow-overlay);
}

.select__button[aria-expanded="true"] + .select__list {
  display: block;
}

.select__option {
  display: flex;
  align-items: center;
  height: 30px;
  padding: 0 var(--sp-1);
  border-radius: 3px;
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  cursor: pointer;
}

.select__option:hover {
  background: var(--bg-hover);
}

.select__option[aria-selected="true"] {
  background: var(--accent-soft);
}

.select__option[aria-disabled="true"] {
  color: var(--text-disabled);
  cursor: default;
}
```

JS 契约 (写到 demo 的 JS 里, 不放进 CSS):
- button 的 aria-expanded 切换 true/false; listbox 用 role="listbox", option 用 role="option".
- ArrowUp/ArrowDown 移动 active option, Enter 选中, Esc 关闭并把焦点还给 button.
- 关闭时移除 aria-expanded.

---

## 9. 徽章 / 标签 / 快捷键

依赖: flex gap, 圆角, currentColor.
性能: 静态.

```css
/* badge.css - 20px tall on the 5px grid; text 12px. */
.badge {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  height: 20px;
  padding: 0 var(--sp-1);
  border-radius: 3px;
  background: var(--bg-active);
  color: var(--text-2);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
  white-space: nowrap;
}

.badge__dot {
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: currentColor;
}

.badge--accent {
  background: var(--accent-soft);
  color: var(--accent);
}

.badge--success {
  background: var(--success-soft);
  color: var(--success);
}

.badge--warning {
  background: var(--warning-soft);
  color: var(--warning);
}

.badge--danger {
  background: var(--danger-soft);
  color: var(--danger);
}

.badge--outline {
  background: transparent;
  border: 1px solid var(--line-strong);
  color: var(--text-2);
}

.kbd {
  display: inline-block;
  min-width: 15px;
  height: 15px;
  padding: 0 3px;
  border: 1px solid var(--line-strong);
  border-radius: 3px;
  background: var(--bg-raised);
  color: var(--text-2);
  font-family: var(--font-mono);
  font-size: 11px;
  line-height: 13px;
  text-align: center;
}
```

注意: 语义徽章的文字色使用对应的语义色 (对比度见 02 文档), 不要用白字铺色块.

---

## 10. 卡片

依赖: border-radius, 嵌套圆角, 1px 线.
性能: 静态.

```css
/* card.css - no default shadow; borders carry elevation in dark themes. */
.card {
  padding: var(--pad-card);
  border: 1px solid var(--line);
  border-radius: var(--r-card);
  background: var(--bg-surface);
  min-width: 0;
}

.card--raised {
  background: var(--bg-raised);
}

.card--glow {
  position: relative;
  border-color: var(--accent-soft-strong);
  box-shadow: var(--shadow-glow);
}

.card__header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--sp-2);
  min-width: 0;
}

.card__title {
  color: var(--text-1);
  font-size: var(--fs-title);
  line-height: var(--lh-title);
  font-weight: var(--fw-strong);
}

.card__body {
  margin-top: var(--sp-1);
  color: var(--text-2);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
}

.card__footer {
  display: flex;
  justify-content: flex-end;
  gap: var(--sp-1);
  margin-top: var(--sp-2);
  padding-top: var(--sp-2);
  border-top: 1px solid var(--line);
}

/* nested radius: inner controls must be smaller than the card radius */
.card .btn,
.card .input {
  border-radius: 5px;
}
```

注意: 卡片内再套卡片时, 内层用 --bg-raised + 无阴影; 不要用三层以上嵌套.

---

## 11. 表格与虚拟滚动容器

依赖: position: sticky (探针确认), table-layout: fixed, contain ([C86-INF]), transform.
性能: A (滚动只移动合成层); 静态重绘仅发生在滚动出新行时.

```css
/* table.css - sticky header, 25px header, 30px rows, ellipsis cells. */
.table-wrap {
  overflow: auto;
  overscroll-behavior: contain;
  contain: content;
  border: 1px solid var(--line);
  border-radius: var(--r-card);
  background: var(--bg-surface);
}

.table {
  width: 100%;
  border-collapse: separate;
  border-spacing: 0;
  table-layout: fixed;
}

.table th {
  position: sticky;
  top: 0;
  z-index: var(--z-sticky);
  height: var(--row-h-header);
  padding: 0 var(--sp-2);
  border-bottom: 1px solid var(--line);
  background: var(--bg-raised);
  color: var(--text-2);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
  font-weight: var(--fw-regular);
  text-align: left;
  white-space: nowrap;
}

.table td {
  height: var(--row-h);
  padding: 0 var(--sp-2);
  border-bottom: 1px solid var(--line);
  color: var(--text-1);
  font-size: var(--fs-dense);
  line-height: var(--lh-dense);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.table tbody tr:last-child td {
  border-bottom: 0;
}

.table tbody tr:hover td {
  background: var(--bg-hover);
}

.table tbody tr[aria-selected="true"] td {
  background: var(--accent-soft);
}

.table .is-num {
  font-family: var(--font-mono);
  font-variant-numeric: tabular-nums;
  text-align: right;
}

.table .is-actions {
  text-align: right;
}
```

11.2 虚拟滚动容器 (2000 行以上用; 只渲染可见行 + 5 行 overscan):
```css
/* vlist.css - JS contract:
   - set --vtotal = rowCount * rowHeight on .vlist__canvas
   - keep only visible rows in DOM, set --y = index * rowHeight on each row
   - do not read layout inside the scroll handler; write transforms only
*/
.vlist {
  position: relative;
  height: 300px;
  overflow-y: auto;
  overscroll-behavior: contain;
  contain: content;
  border: 1px solid var(--line);
  border-radius: var(--r-card);
  background: var(--bg-surface);
}

.vlist__canvas {
  position: relative;
  height: var(--vtotal, 0px);
}

.vlist__row {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  display: flex;
  align-items: center;
  gap: var(--sp-2);
  height: var(--row-h);
  padding: 0 var(--sp-2);
  border-bottom: 1px solid var(--line);
  transform: translate3d(0, var(--y, 0px), 0);
  will-change: transform;
}

.vlist__row:hover {
  background: var(--bg-hover);
}

.vlist__cell {
  min-width: 0;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
  font-size: var(--fs-dense);
  line-height: var(--lh-dense);
}
```

注意:
- will-change 只放在当前渲染的 20 到 30 行上; 不要给 2000 行都加.
- 行高与行内文字必须固定, 否则计算错位; 行高用 --row-h, 不要在 JS 里写死 30.
- contain: content 可避免内部变化触发外部布局; 若某浏览器版本不支持, 只是失去优化, 不影响显示.

---

## 12. 工具提示

依赖: opacity/transform transition, visibility, :focus-within (Chromium 60+ 基线, [C86-INF]).
性能: A (只动 opacity 与 transform).

```css
/* tooltip.css - CSS only, text comes from a child element (not title attribute). */
.tip {
  position: relative;
  display: inline-flex;
  align-items: center;
}

.tip__text {
  position: absolute;
  bottom: calc(100% + 5px);
  left: 50%;
  z-index: var(--z-tooltip);
  max-width: 240px;
  padding: 3px var(--sp-1);
  border: 1px solid var(--line-strong);
  border-radius: 3px;
  background: var(--bg-raised);
  color: var(--text-1);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
  white-space: nowrap;
  box-shadow: var(--shadow-pop);
  opacity: 0;
  visibility: hidden;
  pointer-events: none;
  transform: translate3d(-50%, 2px, 0);
  transition:
    opacity var(--dur-fast) var(--ease-standard) 0s,
    transform var(--dur-fast) var(--ease-standard) 0s,
    visibility 0s linear var(--dur-fast);
}

.tip:hover .tip__text,
.tip:focus-within .tip__text {
  opacity: 1;
  visibility: visible;
  transform: translate3d(-50%, 0, 0);
  transition:
    opacity var(--dur-fast) var(--ease-standard) 300ms,
    transform var(--dur-fast) var(--ease-standard) 300ms,
    visibility 0s linear 300ms;
}

/* keyboard focus shows the tooltip immediately */
.tip:focus-within .tip__text {
  transition-delay: 0s;
}

/* bottom placement variant */
.tip--bottom .tip__text {
  top: calc(100% + 5px);
  bottom: auto;
  transform: translate3d(-50%, -2px, 0);
}

.tip--bottom:hover .tip__text,
.tip--bottom:focus-within .tip__text {
  transform: translate3d(-50%, 0, 0);
}
```

说明:
- 悬停 300ms 出现, 焦点立即出现, 消失 120ms; 这是"不打断操作"的折中.
- 长文本不要用工具提示; 用可展开的详情行.
- title 属性只作兜底, 视觉提示用 .tip 元素, 因为原生 title 样式不可控.

---

## 13. 空状态

依赖: flex, 圆角, Lucide 内联 SVG.
性能: 静态.

```css
/* empty.css - compact empty state for a 780x425 main panel. */
.empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--sp-1);
  padding: var(--sp-4);
  text-align: center;
}

.empty .svg-icon {
  width: 24px;
  height: 24px;
  color: var(--text-3);
  opacity: 0.8;
}

.empty__title {
  color: var(--text-1);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  font-weight: var(--fw-strong);
}

.empty__desc {
  max-width: 260px;
  color: var(--text-3);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}

.empty .btn {
  margin-top: var(--sp-1);
}
```

规则: 空状态只用 24px 图标 + 一句标题 + 一句说明 + 一个主操作; 不要放大插画, 不要写长文案.

---

## 14. 骨架屏

依赖: transform, overflow: hidden, animation ([C86-OK] animation 属于基础能力); 只动 transform 与 opacity.
性能: A.

```css
/* skeleton.css - static block + moving highlight layer; no background-position animation. */
.sk {
  position: relative;
  overflow: hidden;
  border-radius: 3px;
  background: var(--bg-active);
}

.sk::after {
  content: "";
  position: absolute;
  top: 0;
  bottom: 0;
  left: 0;
  width: 40%;
  background: linear-gradient(90deg, transparent 0%, var(--sheen) 50%, transparent 100%);
  transform: translate3d(-150%, 0, 0);
  animation: sk-sweep 1400ms var(--ease-standard) infinite;
}

.sk--title {
  width: 40%;
  height: 16px;
}

.sk--text {
  width: 100%;
  height: 12px;
}

.sk--text-short {
  width: 60%;
  height: 12px;
}

.sk--avatar {
  width: 30px;
  height: 30px;
  border-radius: 50%;
}

.sk--row {
  width: 100%;
  height: var(--row-h);
  border-radius: 0;
}
```

规则: 骨架屏的尺寸必须与真实内容一致, 否则加载完成时会跳动; 骨架屏最多连续 5 行.

---

## 15. 滚动条

依赖: ::-webkit-scrollbar 系列 (Chromium 专用, CEF 86 可用; 探针未单测, [C86-INF]).
性能: 静态.

```css
/* scrollbar.css - narrow overlay-style scrollbar; scrollbar-width/color are NOT used
   because they are not available in Chromium 86. */
::-webkit-scrollbar {
  width: 10px;
  height: 10px;
}

::-webkit-scrollbar-track {
  background: transparent;
}

::-webkit-scrollbar-thumb {
  border: 2px solid transparent;
  border-radius: 5px;
  background: var(--scroll-thumb);
  background-clip: content-box;
}

::-webkit-scrollbar-thumb:hover {
  background: var(--scroll-thumb-hover);
  background-clip: content-box;
}

::-webkit-scrollbar-corner {
  background: transparent;
}
```

注意: 滚动条占 10px, 表格列宽要按 760-10 规划; 不要用 scrollbar-width/scrollbar-color (Chrome 121 才支持).

---

## 16. Toast

依赖: position: fixed, flex gap, transform/opacity animation, box-shadow 静态.
性能: A.

```css
/* toast.css - bottom-right stack, 160ms enter, 120ms exit; JS adds data-state="closing". */
.toast-region {
  position: fixed;
  right: var(--sp-1);
  bottom: var(--sp-1);
  z-index: var(--z-toast);
  display: flex;
  flex-direction: column;
  gap: var(--sp-1);
  pointer-events: none;
}

.toast {
  display: flex;
  align-items: flex-start;
  gap: var(--sp-2);
  min-width: 200px;
  max-width: 320px;
  padding: var(--sp-2);
  border: 1px solid var(--line-strong);
  border-radius: var(--r-control);
  background: var(--bg-raised);
  color: var(--text-1);
  box-shadow: var(--shadow-overlay);
  pointer-events: auto;
  animation: toast-in var(--dur-base) var(--ease-enter) both;
}

.toast[data-state="closing"] {
  animation: toast-out var(--dur-fast) var(--ease-exit) both;
}

.toast__icon {
  flex: none;
  width: 16px;
  height: 16px;
  margin-top: 1px;
}

.toast__body {
  min-width: 0;
}

.toast__title {
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  font-weight: var(--fw-strong);
}

.toast__desc {
  color: var(--text-2);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}

.toast--success .toast__icon { color: var(--success); }
.toast--warning .toast__icon { color: var(--warning); }
.toast--danger .toast__icon { color: var(--danger); }
.toast--info .toast__icon { color: var(--info); }
```

JS 契约: 最多同时 3 条; 每条 4000ms 后加 data-state="closing", 动画结束移除节点; 鼠标悬停时暂停计时 (可选).

---

## 17. 主题切换与密度

依赖: CSS 变量, 属性选择器.
性能: 静态; 不建议给主题切换加全屏颜色过渡 (全屏重绘, 等级 C).

```css
/* theme.css - all visual variants are token swaps; no component rules here. */
html {
  background: var(--bg-canvas);
}

/* theme and density are set on documentElement from JS:
   document.documentElement.setAttribute("data-theme", "light");
   document.documentElement.setAttribute("data-density", "compact");
   No CSS rules are required for the switch itself. */

/* No prefers-color-scheme fallback on purpose: a partial token override would
   mix light surfaces with dark text. The demo sets data-theme explicitly and
   dark tokens are the default. */
```

说明:
- 主题必须由 demo 显式设置 data-theme; 不要依赖系统 prefers-color-scheme 自动切换, 半套 token 会产生浅底深字.
- 换主题时不要用 transition 过渡全屏背景色: 会产生整屏重绘. 直接切换即可, 120ms 的颜色过渡只用于单个控件.
- 密度切换只改 --row-h/--pad-*/--gap-group, 组件 CSS 全部引用 token, 不需要第二套规则.

---

## 18. 动画 keyframes 与 reduced-motion

依赖: @keyframes, transition, prefers-reduced-motion (探针确认支持), 属性选择器.
性能: 逐条标注; 全部只动 transform/opacity.

```css
/* motion.css - keyframes used by the recipes above. */

@keyframes fade-in {
  from { opacity: 0; }
  to { opacity: 1; }
}

@keyframes rise-in {
  from { opacity: 0; transform: translate3d(0, 5px, 0); }
  to { opacity: 1; transform: translate3d(0, 0, 0); }
}

@keyframes scale-in {
  from { opacity: 0; transform: scale(0.98); }
  to { opacity: 1; transform: scale(1); }
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

@keyframes sheen-sweep {
  0% { opacity: 0; transform: translate3d(-120%, 0, 0); }
  30% { opacity: 1; }
  100% { opacity: 0; transform: translate3d(320%, 0, 0); }
}

@keyframes sk-sweep {
  0% { transform: translate3d(-150%, 0, 0); }
  100% { transform: translate3d(360%, 0, 0); }
}

@keyframes glow-pulse {
  0%, 100% { opacity: 0.35; }
  50% { opacity: 0.75; }
}

@keyframes toast-in {
  from { opacity: 0; transform: translate3d(0, 10px, 0); }
  to { opacity: 1; transform: translate3d(0, 0, 0); }
}

@keyframes toast-out {
  from { opacity: 1; transform: translate3d(0, 0, 0); }
  to { opacity: 0; transform: translate3d(0, 5px, 0); }
}

@keyframes scan-move {
  from { transform: translate3d(0, -100%, 0); }
  to { transform: translate3d(0, 100%, 0); }
}

@keyframes border-spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

/* utility animation classes */
.anim-fade {
  animation: fade-in var(--dur-base) var(--ease-standard) both;
}

.anim-rise {
  animation: rise-in var(--dur-base) var(--ease-enter) both;
}

.anim-scale {
  animation: scale-in var(--dur-base) var(--ease-enter) both;
}

.spinner {
  display: inline-block;
  width: 16px;
  height: 16px;
  border: 2px solid var(--line-strong);
  border-top-color: var(--accent);
  border-radius: 50%;
  animation: spin 800ms linear infinite;
}

/* reduced motion: stop transforms and loops, keep instant opacity fades.
   The CEF probe confirms prefers-reduced-motion is supported. */
@media (prefers-reduced-motion: reduce) {
  .sk::after,
  .btn--sheen::after,
  .glow-frame::before,
  .hud-scan::after,
  .glow-pulse,
  .spinner {
    animation: none;
  }

  .sk::after {
    display: none;
  }

  .anim-fade,
  .anim-rise,
  .anim-scale,
  .toast {
    animation: none;
  }

  .btn,
  .switch__track,
  .switch__thumb,
  .check__box,
  .toast,
  .tip__text,
  .input {
    transition: none;
  }

  .btn:active {
    transform: none;
  }
}

/* manual switch for the panel; demo JS sets this attribute when the user
   chooses reduce motion, independent of the OS setting. */
[data-motion="off"] .sk::after,
[data-motion="off"] .btn--sheen::after,
[data-motion="off"] .glow-frame::before,
[data-motion="off"] .hud-scan::after,
[data-motion="off"] .glow-pulse,
[data-motion="off"] .spinner {
  animation: none;
}

[data-motion="off"] .sk::after {
  display: none;
}

[data-motion="off"] .anim-fade,
[data-motion="off"] .anim-rise,
[data-motion="off"] .anim-scale,
[data-motion="off"] .toast {
  animation: none;
}

[data-motion="off"] .btn,
[data-motion="off"] .switch__track,
[data-motion="off"] .switch__thumb,
[data-motion="off"] .check__box,
[data-motion="off"] .toast,
[data-motion="off"] .tip__text,
[data-motion="off"] .input {
  transition: none;
}

[data-motion="off"] .btn:active {
  transform: none;
}
```

规则:
- reduce 下只保留 opacity 变化 (淡入), 不做 transform 位移; 布局不变.
- 循环动画 (骨架屏/扫描线/旋转) 在 reduce 或 data-motion="off" 时必须停.
- 不要用 animation-duration: 0.001ms 这种全局 hack, 它会让部分元素保留动画结束态并引发闪烁.

---

## 19. 便宜材质工具类

依赖: 伪元素, conic-gradient (探针确认), radial-gradient, repeating-linear-gradient, box-shadow, transform.
性能: 逐条标注.

```css
/* material.css - cheap substitutes for blur, glow and glass. */

/* static glass: no backdrop-filter, layered fills and highlights */
.glass {
  position: relative;
  overflow: hidden;
  background: var(--glass-fill);
  border: 1px solid var(--line);
  border-radius: var(--r-card);
  box-shadow: inset 0 1px 0 var(--inset-hi), var(--shadow-overlay);
}

/* grain: 2px diagonal micro pattern; one paint, no image asset */
.glass--grain::after {
  content: "";
  position: absolute;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  pointer-events: none;
  background: repeating-linear-gradient(
    135deg,
    transparent 0px,
    transparent 2px,
    var(--grain) 2px,
    var(--grain) 3px
  );
}

/* static glow spot: radial gradient painted once; animate opacity only */
.glow-spot {
  position: absolute;
  width: 160px;
  height: 160px;
  border-radius: 50%;
  background: radial-gradient(circle, var(--glow) 0%, transparent 70%);
  pointer-events: none;
}

.glow-pulse {
  animation: glow-pulse 1800ms var(--ease-standard) infinite;
}

/* animated 1px ring: conic gradient rotated by transform, inner cover element.
   Grade B/C - use on one small card only, never on a full panel. */
.glow-frame {
  position: relative;
  overflow: hidden;
  border-radius: var(--r-card);
}

.glow-frame::before {
  content: "";
  position: absolute;
  top: -50%;
  left: -50%;
  width: 200%;
  height: 200%;
  background: conic-gradient(from 0deg, transparent 0deg, var(--accent) 40deg, transparent 80deg);
  animation: border-spin 4000ms linear infinite;
}

.glow-frame::after {
  content: "";
  position: absolute;
  top: 1px;
  right: 1px;
  bottom: 1px;
  left: 1px;
  background: var(--bg-surface);
  border-radius: calc(var(--r-card) - 1px);
}

.glow-frame > * {
  position: relative;
  z-index: 1;
}

/* number roll: fixed height viewport + track translated from JS */
.num-roll {
  display: inline-block;
  height: 1em;
  overflow: hidden;
  vertical-align: bottom;
  font-family: var(--font-mono);
  font-variant-numeric: tabular-nums;
}

.num-roll__track {
  display: block;
  transition: transform var(--dur-base) var(--ease-standard);
}

.num-roll__track > span {
  display: block;
  height: 1em;
  line-height: 1;
}

/* scanline overlay: HUD direction only; static pattern + one moving band */
.hud-scan {
  position: absolute;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  overflow: hidden;
  pointer-events: none;
}

.hud-scan::before {
  content: "";
  position: absolute;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  background: repeating-linear-gradient(
    0deg,
    rgba(0, 229, 255, 0.045) 0px,
    rgba(0, 229, 255, 0.045) 1px,
    transparent 1px,
    transparent 3px
  );
}

.hud-scan::after {
  content: "";
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  background: linear-gradient(
    180deg,
    transparent 0%,
    rgba(0, 229, 255, 0.08) 50%,
    transparent 100%
  );
  animation: scan-move 6000ms linear infinite;
}

/* EXPERIMENTAL: not enabled by default. The CEF probe says backdrop-filter
   works without prefix, but the renderer runs with --disable-gpu-compositing,
   so the cost is unverified. Use only after bench data exists. */
.glass--blur {
  backdrop-filter: blur(12px);
}
```

说明:
- 这些类默认不挂在组件上; 由 demo 决定用在哪里. 一个面板最多一个 .glow-frame 和一个 .glow-spot.
- .glass 的 overflow: hidden 会裁剪内部焦点环; 如果内部有按钮, 给按钮 outer padding 或改用 outline-offset 0.
- conic-gradient 与 @property 已被探针确认可用, 但本配方不依赖 @property, 用 transform 旋转更便宜.
- 扫描线只在 data-theme="hud" 时使用; 其他主题不要挂.

---

## 20. 960x540 参考框架

依赖: absolute 定位 (显式 top/left/width/height, 不用 inset), 5px 网格.
性能: 静态.

坐标来自机主既有布局规格 (ultra-ulx-4x-体检/AGENTS.md), 不是本文发明:

```css
/* frame.css - fixed 960x540 canvas. Do not make it responsive. */
.app-frame {
  position: relative;
  width: 960px;
  height: 540px;
  overflow: hidden;
  background: var(--bg-canvas);
}

.region {
  position: absolute;
}

.region--topbar {
  top: 5px;
  left: 5px;
  width: 950px;
  height: 30px;
}

.region--sidebar {
  top: 40px;
  left: 5px;
  width: 165px;
  height: 405px;
}

.region--info {
  top: 40px;
  left: 175px;
  width: 780px;
  height: 30px;
}

.region--main {
  top: 75px;
  left: 175px;
  width: 780px;
  height: 425px;
}

.region--usercard {
  top: 450px;
  left: 5px;
  width: 165px;
  height: 50px;
}

.region--footer {
  top: 505px;
  left: 5px;
  width: 950px;
  height: 30px;
}

/* shared panel chrome for regions */
.panel {
  height: 100%;
  padding: var(--pad-panel);
  overflow: hidden;
  border: 1px solid var(--line);
  border-radius: var(--r-card);
  background: var(--bg-surface);
}

/* top bar content: title on the left, actions on the right */
.topbar {
  display: flex;
  align-items: center;
  gap: var(--sp-2);
  min-width: 0;
}

.topbar__title {
  min-width: 0;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
  font-size: var(--fs-title);
  line-height: var(--lh-title);
  font-weight: var(--fw-strong);
}

.topbar__spacer {
  flex: 1 1 auto;
}

/* sidebar navigation: 35px rows, icon 16 + 5 gap + 14px text */
.nav {
  display: flex;
  flex-direction: column;
  gap: var(--sp-1);
}

.nav__item {
  display: flex;
  align-items: center;
  gap: var(--sp-1);
  height: 35px;
  padding: 0 var(--sp-2);
  border-radius: var(--r-control);
  color: var(--text-2);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
  text-decoration: none;
}

.nav__item:hover {
  background: var(--bg-hover);
  color: var(--text-1);
}

.nav__item[aria-current="page"] {
  background: var(--accent-soft);
  color: var(--text-1);
}

.nav__item .svg-icon {
  width: 16px;
  height: 16px;
  flex: none;
}

.nav__item .nav__label {
  min-width: 0;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}

/* footer: status text left, version right, 12px meta */
.footer {
  display: flex;
  align-items: center;
  gap: var(--sp-2);
  color: var(--text-3);
  font-size: var(--fs-meta);
  line-height: var(--lh-meta);
}
```

布局规则:
- 六个区域的外框不许改; demo 只能改区域内边距与内容.
- 所有 top/left/width/height 必须是 5 的倍数 (30/35/50/165/175/780/950 全部满足).
- 960x540 画布之外不要再放任何可见元素; overflow: hidden 兜底.

---

## 21. 组件 x 特性 x 性能总表

| 组件 | 依赖的 CEF86 特性 | 状态 | 性能 | 备注 |
|---|---|---|---|---|
| token / 换肤 | CSS 自定义属性, 属性选择器 | [C86-OK] | - | 变量在 Chromium 49+ 可用 |
| reset / base | box-sizing, flex | [C86-OK] | - | - |
| 焦点环 | :focus-visible | [C86-INF] | A | Chromium 86 基线支持; 不支持时有 :focus 兜底 |
| 按钮 | flex gap, transition, transform | [C86-OK] (gap 探针确认) | A | 只动 transform 与颜色 |
| 开关 | :checked + 相邻选择器, transform | [C86-OK] | A | - |
| 复选框 | :checked, :indeterminate, ::after | [C86-OK] | A | 纯 CSS 勾, 无 data URI |
| 输入框 | ::placeholder, box-shadow | [C86-OK] | A | - |
| 原生 select | appearance: none, 内联 SVG 箭头 | [C86-OK] | A | 弹层颜色不可控; color-scheme 辅助 |
| 自定义 listbox | absolute 定位, box-shadow, aria 属性选择器 | [C86-OK] | A | 键盘交互需要 JS |
| 徽章 / kbd | flex, 圆角 | [C86-OK] | - | - |
| 卡片 | 1px 线, 圆角, 可选静态阴影 | [C86-OK] | A | 深色主题无阴影 |
| 表格 | position: sticky, table-layout: fixed, contain | [C86-OK] (sticky 探针确认; contain 为 [C86-INF]) | A | 粘性表头要求 border-collapse: separate |
| 虚拟滚动 | transform, overflow, contain, will-change | [C86-INF] | A | will-change 只给可见行 |
| 工具提示 | :focus-within, transition, visibility | [C86-INF] | A | 只动 opacity/transform |
| 空状态 | flex, 内联 SVG | [C86-OK] | - | - |
| 骨架屏 | animation, 渐变, transform | [C86-OK] | A | reduce 下停用 |
| 滚动条 | ::-webkit-scrollbar 系列 | [C86-INF] | - | 不用 scrollbar-width/color |
| Toast | fixed, animation, box-shadow 静态 | [C86-OK] | A | 最多 3 条 |
| keyframes / reduce | @keyframes, prefers-reduced-motion | [C86-OK] (reduce 探针确认) | A/B | 循环动画需要停止条件 |
| 假玻璃 | 多层 rgba, inset shadow, 斜纹 | [C86-OK] | A | 无实时模糊 |
| 边框流光 | conic-gradient + transform rotate | [C86-OK] (conic 探针确认) | B/C | 只用于小卡片 |
| 扫描线 | repeating-linear-gradient + transform | [C86-OK] | A/B | 仅 HUD 方向, 默认关闭 |
| 数字滚动 | transform, overflow hidden | [C86-OK] | A | JS 只改 transform |
| 960x540 框架 | absolute 定位 (显式 top/left) | [C86-OK] | - | 坐标来自机主布局规格 |

明确不要写的东西 (代码里不要出现):

| 禁止写法 | 原因 | 替代 |
|---|---|---|
| color-mix() | CEF 86 不支持, 静默失效 | 写死 rgba 或 --*-soft token |
| :is() / :where() / :has() | 不支持 | 展开完整选择器 |
| CSS nesting | 不支持 | 平铺规则 |
| @container | 不支持 | 固定 960x540, 不需要容器查询 |
| aspect-ratio | 不支持 | padding-top 百分比或固定高 |
| inset: 0 | 裸写不支持 | top/right/bottom/left |
| mask-image (无前缀) | 不支持 | -webkit-mask-image |
| -webkit-backdrop-filter | 加了前缀反而失效 | 无前缀 backdrop-filter (但默认不用) |
| scrollbar-width / scrollbar-color | Chromium 121 才有 | ::-webkit-scrollbar |
| accent-color | Chromium 93 才有 | 自绘控件 |
| text-wrap: balance | Chromium 114 才有 | 手动换行或 max-width |
| 外部字体 / CDN / ES modules / fetch | asset:// 协议限制 | 系统字体, 内联 SVG, 传统 script |

---

## 22. 反模式 (从网页教程照抄会踩的坑)

1. 用毛玻璃做整块面板: CEF 软件合成下成本高, 而且面板底图往往很花. 用 .glass 假玻璃.
2. 用 box-shadow 动画做光晕: 每帧重绘. 用静态 radial-gradient + opacity.
3. 给每一行加 will-change: transform: 几十个合成层, 内存与合成成本上升. 只给可见行.
4. 用 width / height 动画做进度条或展开: 触发布局. 用 scaleX / clip-path (后者标未验证).
5. 白字放在浅紫强调色上: A 方向只有 2.98:1. 用 --on-accent 深色文字.
6. 深色面板用纯黑 #000 与纯白 #fff: 刺眼且失去层次. 用近黑/近白.
7. 中文用 font-weight: 500/600 做层级: Windows 中文没有真实中间字重, 可能合成发虚. 用 400/700.
8. 中文加 letter-spacing 或负字距: 笔画会散或挤. 中文 0.
9. 用 title 属性当工具提示: 样式不可控, 延迟不可控. 用 .tip + 子元素.
10. 只在 hover 上做交互: 键盘用户无法触发. 所有 hover 状态配 :focus-visible / :focus-within.
11. 主题切换用两套 CSS: 维护成本翻倍. 只换 token.
12. 全屏颜色过渡换主题: 整屏重绘. 直接切换, 120ms 过渡只给单个控件.
13. 用 @import 加载外部字体: asset:// 下失败. 用系统字体.
14. 用 CSS 渐变给正文文字上色: 对比度不可控. 只允许大标题一次性使用, 并检查对比度.
15. 无限循环的呼吸光晕: 抢注意力. 只有加载态可以循环.

---

## 23. demo 落地自检 (给 demo-builder)

浏览器阶段 (Edge/Chromium):
1. 960x540 视口打开 demo, DevTools console 零错误零警告.
2. Network 面板确认没有任何外部请求 (字体/图标/样式全部内联或本地).
3. 键盘 Tab 走一遍: 每个可点元素都有可见焦点环; Esc 关闭浮层; Enter 触发主操作.
4. 模拟 prefers-reduced-motion: reduce (DevTools Rendering 面板), 确认动画停止且界面完整.
5. 手动 data-motion="off", 确认效果与 reduce 一致.
6. 切换 data-theme="light" / "hud": 无错位、无不可读文字; 组件结构不变.
7. 切换 data-density="compact" / "comfortable": 行高与内边距变化, 文本不溢出.
8. 截图 960x540 (fullPage), 对照 02 文档的对比度与间距表抽查 5 个点.
9. 表格 2000 行虚拟滚动: 滚动时无白屏、无 console 错误; 记录 DOM 节点数.

本文件 CSS 的实际解析校验 (2026-10-18):
用 headless Edge (Chromium 内核, 不是 CEF86) 在 960x540 渲染全部 CSS 块, 216 条规则解析成功;
计算样式核对: 按钮高 30px, 开关 30x15, 复选框 15x15, 表头 sticky 且高 25px, 单元格高 30px,
输入框高 30px, 表格宽 756px (780 主面板减内边距/边框), 页面无脚本错误.
截图目视检查: 无错位、无文字溢出、选中行与徽章可辨 (截图: C:/Windows/Temp/gmod_recipe_probe.png).
这项校验只证明语法与布局正确, 不证明 CEF86 支持; CEF86 兼容性仍以探针与本机真机验证为准.

CEF86 兼容性静态检查 (建议作为 demo 的 gate):
- 扫描所有 .css: 禁止出现 color-mix(, :is(, :where(, :has(, @container, aspect-ratio, inset:, 裸 mask-image:, -webkit-backdrop-filter, scrollbar-width, scrollbar-color, accent-color, text-wrap:.
- 扫描所有 CSS 块: 大括号配对, 每个声明以分号结尾.
- 扫描所有 CSS 注释: 必须为 ASCII 英文.
- 检查 CSS 变量引用: 每个 var(--x) 都在 tokens 中定义 (脚本可做字符串匹配).

游戏内阶段 (由 lead 统一执行, 本文件不启动游戏):
- 按 02 文档第 8 节 V1 到 V14 逐项验证; 重点 V1 (dpr), V2 (1px), V3 (字重), V5 (reduce), V11 (透明背景).
- 记录面板帧时间, 填进 bench; 用实测结果回头修 02 文档第 5.6 节的成本等级.

---

## 24. 来源

| 用途 | 来源 | URL / 路径 |
|---|---|---|
| CEF 86 能力实测 (本机, 2026-10-14) | 探针报告 | D:/程序/harness远程/ultra-ulx-4x-体检/design-skills/techniques/gmod-cef-capabilities.md |
| 布局坐标 (960x540 六区域) | 机主既有裁定 | D:/程序/harness远程/ultra-ulx-4x-体检/AGENTS.md |
| 图标规格 (Lucide 24x24 / 2px) | Lucide 官方 | https://lucide.dev/contribute/icons/specification |
| prefers-reduced-motion | MDN | https://developer.mozilla.org/en-US/docs/Web/CSS/@media/prefers-reduced-motion |
| :focus-visible | MDN | https://developer.mozilla.org/en-US/docs/Web/CSS/:focus-visible |
| ::-webkit-scrollbar | MDN | https://developer.mozilla.org/en-US/docs/Web/CSS/::-webkit-scrollbar |
| scrollbar-width 版本 | MDN | https://developer.mozilla.org/en-US/docs/Web/CSS/scrollbar-width |
| accent-color 版本 | MDN | https://developer.mozilla.org/en-US/docs/Web/CSS/accent-color |
| color-scheme 版本 | MDN | https://developer.mozilla.org/en-US/docs/Web/CSS/color-scheme |
| WCAG 对比度 | W3C WAI | https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum.html |
| WCAG 非文本对比度 | W3C WAI | https://www.w3.org/WAI/WCAG21/Understanding/non-text-contrast.html |
| 视觉语言与 token 来源 | 本项目 | research/02-modern-visual-language.md |

说明:
- 标注 [C86-INF] 的条目 (focus-visible, contain, ::-webkit-scrollbar, :focus-within, 动画等) 未进探针, 但都是 Chromium 86 时代已稳定的特性; 仍需真机面板确认.
- 本文件所有 CSS 均为手写并逐段自查, 未从任何框架复制; 因此不引入框架运行时与额外依赖.



