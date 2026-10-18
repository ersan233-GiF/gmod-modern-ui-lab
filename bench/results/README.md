# bench/results 运行记录

每次运行一个 `run_<时间戳>/`，包含 results.json、process_samples.csv、console.log、chromium.log、machine.json、shots/。

## 有效性分级（2026-10-18 最终）

| 运行 | 模式 | 结论 |
|---|---|---|
| run_20261018_011527 | 无边框 2560x1600，18 用例，ULX 移出 addons（该版 env 未记录 ulx_loaded） | **主证据**：4.1/4.2/4.4 的数字来源；18/18 通过，截图 2560x1600 非空白 |
| run_20261018_013636 | 无边框 2560x1600，22 用例，env 记录 ulx_loaded=false | 控制用例来源；早期用例受失焦污染（static p95 到 48 ms），只用同批控制用例作方向性参考 |
| run_20261018_014231 | 无边框 2560x1600，22 用例，20/22 后中止 | 未用：hidden_anim 因失焦卡住，无 baseline_end/showcase |
| run_20261018_011320 | 无边框 2560x1600，smoke | 配置与截图链路验证通过 |
| run_20261018_011003 | 原生全屏 2560x1600，smoke | 分辨率正确；PrintWindow 对独占全屏返回黑图，仅验证分辨率 |
| run_20261018_011150 | 无边框窗口 1463x914 | 中止：engine 报 1463x914，分辨率门禁拦截 |
| run_20261018_010818 | 被非 DPI-aware 进程 SetWindowPos 放大 | **作废**：engine 报 4480x2800，画面被拉伸 |
| run_20261018_010541 | 未加窗口参数，沿用上次视频设置 | **作废**：实际 1280x720；其 backdrop_full 的 29 ms 是失焦异常样本 |
| run_20261018_010209 | 1280x720 窗口 | 探索性：成本排序可用，不代表真实全屏场景 |
| run_20261018_005659 | 原生全屏 2560x1600，ULX 未禁用 | 探索性：基线含 ULX MOTD 面板 |

## 分辨率与截图门禁

- runner 在所有临时文件写完后、启动游戏前清空 console.log 与 chromium.log，保证日志属于本轮。
- results.json 出现后读取 env.scrw/scrh，不等于 2560x1600（或 -Windowed 时的 1280x720）立即中止并杀进程。
- showcase 截图必须 2560x1600、与主屏尺寸一致、非空白；否则本轮判失败并中止。
- 每次运行写 machine.json（CPU/GPU/驱动/刷新率/RAM/OS/启动模式）与 UTF-8 的 summary.json。

## 已知事故

2026-10-18 第一次 2560x1600 窗口化尝试失败：runner（非 DPI-aware）调用 SetWindowPos(2560x1600)，
在 175% 缩放下被系统放大成 4480x2800 物理像素，engine 内部分辨率随之变成 4480x2800，画面被压缩。
修正：runner 先 SetProcessDPIAware；不主动 resize；用 `-windowed -noborder -w 2560 -h 1600` 让引擎自己建窗口；
并以 engine 自报分辨率 + 截图尺寸双重门禁。
