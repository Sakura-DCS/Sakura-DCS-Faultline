# 对抗·高加索分界线

[English](README.md) · **简体中文**

[任务简报与频率](data/brief.lua) · [主机安装](#主机安装) · [验证](#验证) · [战术地图](https://dcs.romimax.com/tactical)

这是 DCS World 高加索地图上的红蓝对抗战役。玩家可以选边，双方都有 AI 支援。谁先拿下对方的主基地谁就赢。第一趟就可以直奔主基地，也可以沿途占几座机场，下次从离前线更近的地方起飞。

| 阵营 | 开局机场 | 己方主基地 | 获胜目标 |
| --- | --- | --- | --- |
| 红方 | 西部 10 座 | 阿纳帕-维迪泽瓦 | 瓦兹亚尼（Vaziani） |
| 蓝方 | 东部 11 座 | 瓦兹亚尼 | 阿纳帕-维迪泽瓦（Anapa-Vityazevo） |

选一座开放且有空位的己方机场动态出生，冷启动、热启动都行。红方有苏呼米、古达乌塔、索契、迈科普和更西边的机场。蓝方有巴统、科布列季、塞纳基、库塔伊西、矿水城、纳尔奇克、莫兹多克、别斯兰和第比利斯周边三座机场。

## 怎么占领机场

先清掉机场的防空车、地面守军和本场巡逻机。增援车辆一旦进入机场中心 6 公里范围，也算守军。

接下来，进攻方要始终有至少一架玩家飞机留在**机场中心 6 公里内，连续 60 秒**。可以在空中盘旋，也可以落地。所有玩家都飞出圈，或守军重新进场，计时就会归零。只要主基地还没丢，其他机场就能反复争夺。

## 设施耐久

炸毁跑道会暂停起飞。要让机场易主，仍得满足占领条件。

| 设施 | 耐久 | 归零后 |
| --- | --- | --- |
| 跑道 | 同一机场共用 1,200 点 | 机场关闭。最后一次有效命中 15 分钟后，跑道恢复全部耐久。 |
| 机库 | 每座 250 点 | 玩家和 AI 共用的出动名额减少 1 个。已经升空的飞机可以继续飞。 |

机场易主后，跑道重新开放，机库名额恢复。如果 DCS 提前摧毁了还有耐久的机库模型，脚本会找空位重建模型，保留剩余耐久和名额。

[Runway.lua](src/atc/Runway.lua) 读取 DCS 里炸弹、火箭和导弹的弹头字段 `explosiveMass`。字段缺失或为零时，改用 `shapedExplosiveMass`。每单位扣 1 点耐久，两项都无有效值时只记日志。

落点在跑道内才算命中跑道。机库按直接命中事件或距模型中心 30 米内的落点计伤。同一枚弹药对同一设施只算一次。要调整游戏里的耐久和修复时间，修改 [Airfields.lua](src/core/Airfields.lua) 中的 `runwayHP`、`hangarHP` 和 `repairTime`。

## 共享雷达

飞机升空后，机载雷达与舰艇、地面防空雷达一起为 AI 调度器和[战术地图](https://dcs.romimax.com/tactical)提供空中和地面目标。同一阵营的多个雷达发现同一目标时，只保留一条航迹。最后一部雷达跟丢目标后，这条航迹就会消失。网站需要配套版本的 `SakuraTelemetry.lua` 和 Rust API。

## AI 空战

对空进攻和增援拦截编队从出发航点开始执行 DCS 的 `Fighter Sweep` 任务。它们持续搜索，优先交战固定翼飞机，不攻击地面目标。进攻机使用最大射程设置，拦截机取最大射程与不可逃逸区之间的中间值。实际开火时机由 DCS 决定。在 `[IronAir]` 日志里，`missile launch` 表示发射，`kill` 表示击杀。

## 主机安装

玩家进服不用装脚本。本仓库只发布任务源码。主机打包需要 Rust，以及私有服务端仓库中的打包器和配置。

将本仓库放在 `missions/Faultline/`，服务端仓库放在 `services/`，从包含 `missions/` 和 `services/` 的目录运行以下命令。

```sh
cargo run --locked --manifest-path services/backend/Cargo.toml --bin pack -- missions/Faultline services/server/config ./Caucasus-Faultline.miz
```

1. 将 `Caucasus-Faultline.miz` 放入 `Saved Games/<server>/Missions/`。保留文件名，主机脚本靠它识别任务。
2. 将 [FaultlineSlots.lua](hooks/FaultlineSlots.lua) 放入同一实例的 `Saved Games/<server>/Scripts/Hooks/`。脚本会检查双方机场归属、封场状态和剩余名额。已装的 `CoastlineSlots.lua` 可以保留。

单独运行任务时可以用离线天气。实况天气和胜利后自动重启需要配套服务，以及 `services/server/hooks/` 下的 `IronWeather.lua` 和 `SakuraRestart.lua`。这两个脚本也适用于 Iron Coast。

| 胜方 | DCS 任务标志 |
| --- | --- |
| 蓝方 | `900=1` 和 `910=1` |
| 红方 | `900=2` 和 `920=1` |

## 验证

在本仓库根目录用 Python 3 和 Lupa 的 Lua 5.1 运行环境执行源码模拟。测试用模拟对象代替 DCS，无需私有打包器。

```sh
python -m pip install lupa
python tests/run.py --source-only
```

也可以用 Lua 5.1 分别跑以下测试。

```sh
lua tests/slots.lua
lua -e "attacker=1" tests/free_flight.lua
lua -e "attacker=2" tests/free_flight.lua
lua tests/air_ops.lua
```

源码目录和打包后的任务验证方法见[开发与测试](docs/DEVELOPMENT.md)。
