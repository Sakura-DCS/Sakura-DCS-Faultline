# Faultline 开发与测试

## 构建与运行

[清单](../campaign.json) 的模块顺序决定 Lua 局部变量的可见范围。Rust 打包器调用 [assemble.lua](../build/assemble.lua)，将机场、机位、天气和阵营数据放在脚本开头，再依次拼接各模块。任务内部保留 `l10n/DEFAULT/Coastline.lua`，主机选位脚本识别 `Caucasus-Faultline.miz`。修改文件布局时同步更新清单，保持这两个名称不变。

| 修改内容 | 入口 |
| --- | --- |
| 进攻目标、占领半径与计时、双方守军和防空车型 | [Rules.lua](../config/Rules.lua) |
| 机场初始归属、布局、机库重建和跑道修复 | [fields.lua](../data/fields.lua)、[SiteLayout.lua](../src/core/SiteLayout.lua)、[Airfields.lua](../src/core/Airfields.lua) |
| 出生机场、阵营限制与名额 | [Players.lua](../src/core/Players.lua) 提供任务内查询，[FaultlineSlots.lua](../hooks/FaultlineSlots.lua) 在主机执行 |
| 编队配额、挂载、巡逻、预警和加油 | [air](../src/air/) |
| 跑道与机库受损判定 | [Runway.lua](../src/atc/Runway.lua) |
| 地面交战、车队和机场易手 | [ground](../src/ground/) |
| 航母 | [Carrier.lua](../src/naval/Carrier.lua) |
| 初始化、事件注册和定时更新 | [Campaign.lua](../src/core/Campaign.lua) |

主循环先更新支援单位和玩家状态，再逐场处理设施、守军、车队和巡逻。[Capture.lua](../src/ground/Capture.lua) 根据当前机场归属选取进攻方，独立计时并处理反攻。红方目标为瓦兹亚尼，蓝方目标为阿纳帕。占领敌方核心后写入胜负标志。

## 离线回归

在战役目录使用 Python 3 与带 Lua 5.1 的 Lupa。仅有战役仓库时可运行源码模拟。

```sh
python -m pip install lupa
python tests/run.py --source-only
```

具备[配套构建环境](../README.md#主机安装)时，运行 `python tests/run.py` 会在临时目录构建任务，核对内嵌脚本并用该脚本重跑双方攻防。退出时清理临时文件。已有同一工作区生成的任务时，可用 `python tests/run.py --miz 文件路径` 代替本地构建。

从工作区根目录运行 `lua services/server/hooks/tests/shared_radar.lua` 可联测 Iron Coast 和 Faultline 的共享雷达。测试需要两个战役仓库和 Services。离线模拟使用模拟对象，真实联机选位、滑行、交战和重启仍需在 DCS 验证。
