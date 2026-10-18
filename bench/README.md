# 真机基准：GMod DHTML 面板开销

## 它测什么

在真实 GarrysMod 客户端里，逐项测量 DHTML（CEF）面板对游戏帧时间的影响。
每个用例的流程相同：准备页面 -> 等页面桥就绪 -> 预热 120 帧 -> 采样 600 帧 -> 记录统计量（首版为 90/420，历史运行保留原值）。

主指标：每帧耗时（SysTime 差值的 mean / p50 / p95 / p99 / max）。
辅指标：页面自报的 DOM 节点数、rAF 统计、JS 控制台消息；进程采样 CSV 记录 GMod 全部进程的内存与 CPU。

## 用例

| id | 页面做什么 | 想回答的问题 |
|---|---|---|
| baseline_start | 无面板 | 基线帧率 |
| blank | 空白页 | 纯面板 + CEF 常驻的成本 |
| static_small / 2000 / 5000 / 10000 | 静态网格，300 到 10000 节点 | DOM 节点数的成本曲线 |
| anim_transform | 2000 节点 + 40 个 transform 动画 | 合成层动画在 CEF 里的开销 |
| anim_opacity | 同上但动 opacity | 与 transform 的差异 |
| backdrop_small | 240x160 毛玻璃卡 + 动态背景 | 小面积 backdrop-filter 的持续成本 |
| backdrop_static | 同上但背景静态 | 静态模糊是否被缓存 |
| backdrop_full | 全屏 backdrop-filter + 旋转渐变 | 大面积模糊的成本上限 |
| bg_conic_transform | 全屏锥形渐变，transform 旋转 | 变换动画 vs 重绘 |
| bg_conic_paint | 全屏锥形渐变，@property 改角度 | 每帧重绘渐变的成本 |
| filter_blur_anim | 全屏 filter: blur 值动画 | 滤镜动画（重栅格化）成本 |
| list_full_2000 | 2000 行全量 DOM | 列表全渲染 |
| list_virtual_2000 | 2000 行虚拟化（只渲染可视区） | 虚拟化的收益 |
| hidden_anim | 动画页，采样前隐藏面板 | 隐藏面板是否还花钱 |
| baseline_end | 无面板（收尾） | 排除机器漂移 |

## 运行

1. 确保 Steam 在运行，GMod 没有前台会话（脚本会拒绝打断前台会话，除加 -ForceCloseIdle）。
2. 默认以无边框窗口 2560x1600 启动（`-windowed -noborder -w 2560 -h 1600`）。
   启动后 runner 读取 `results.json` 的 `env.scrw/scrh`，不是 2560x1600 就中止并杀进程；
   截图同时校验 2560x1600、与主屏一致、非空白。
2. 运行：

```powershell
powershell -File tools/run-bench.ps1 -ForceCloseIdle
```

3. 结果在 `bench/results/run_<时间戳>/`：
   - `results.json`：逐用例统计
   - `process_samples.csv`：2 秒一次的 GMod 进程内存/CPU 采样
   - `console.log`：游戏控制台（含 `[HTML]` 报错）
   - `shots/ingame-showcase.png`：游戏内截图
   - `summary.json` / `status.json`

冒烟：加 `-Smoke`，只跑 baseline / blank / static_small 三个用例。

## 部署位置

| 仓库文件 | 游戏内位置 |
|---|---|
| `bench/addon/` | `garrysmod/addons/zz_ui_bench/` |
| `bench/pages/index.html` | `garrysmod/html/zz_bench/index.html` |
| `demo/ui/` | `garrysmod/html/zz_bench/demo/`（展示用） |

## 已知边界

- 本机 CEF 渲染进程带 `--disable-gpu-compositing`，CSS 合成/模糊很可能走软件路径；这是本机真实情况，也正是 GMod 玩家的真实情况。
- 帧时间只能归因到"面板开着 vs 关着"的差值，不能拆分 CEF 内部各阶段；需要更细的归因时看 CEF 进程 CPU 与页面 rAF 统计。
- 010209（1280x720 窗口）是探索性运行，不代表真实全屏场景；当前脚本的 `-Windowed` 会按 1280x720 门禁，不再与 2560x1600 门禁冲突。

## 2026-10-18 分辨率事故记录

第一次“2560x1600 窗口化”尝试失败：runner 未声明 DPI 感知，SetWindowPos 在 175% 缩放下被放大成 4480x2800，
engine 内部分辨率随之变成 4480x2800，截图看起来满屏但画面被拉伸。
修正：runner 先 SetProcessDPIAware、不主动 resize、用启动参数让引擎自己建 2560x1600 窗口；
并以 engine 自报分辨率 + 截图尺寸双重门禁。详见 bench/results/README.md。
## 清理游戏目录

基准不会自动清理部署到游戏目录的文件。跑完后如需恢复原状，删除:

    garrysmod/addons/zz_ui_bench
garrysmod/html/zz_bench
garrysmod/data/zz_ui_bench

仓库里的 bench/ 与 demo/ 副本不受影响，下次运行会重新部署。