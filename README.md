# 对抗·高加索分界线

[源码构建与安装](#主机安装) · [任务简报与频率](data/brief.lua) · [开发与测试](docs/DEVELOPMENT.md)

| 阵营 | 开局 | 防守核心 | 进攻目标 |
| --- | --- | --- | --- |
| 红方 | 西部 10 场 | 阿纳帕-维迪泽瓦 | 瓦兹亚尼（Vaziani） |
| 蓝方 | 东部 11 场 | 瓦兹亚尼 | 阿纳帕-维迪泽瓦（Anapa-Vityazevo） |

双方均可从己方开放机场动态出生，支持冷、热启动。西部包括苏呼米、古达乌塔、索契、迈科普及更西面的机场。东部包括巴统、科布列季、塞纳基、库塔伊西、矿水城、纳尔奇克、莫兹多克、别斯兰和第比利斯周边三场。

清除防空、守军、进入 6 公里范围的援军和本场巡逻机后，进攻方至少一架玩家飞机须在场中心 6 公里内连续停留 60 秒。全部离开或援军进场会重置计时。普通机场可反复易手。先占领敌方核心即胜，可直接突袭。炸毁跑道只会封场。

## 设施耐久

跑道 1200 点，每座机库 250 点。按游戏弹头装药量累计扣血。跑道归零才封场，最后一次有效命中 15 分钟后恢复满血。机库各自计伤，归零才扣 1 个出动名额，占领后重置。已升空的飞机可继续飞行。

[Runway.lua](src/atc/Runway.lua) 读取炸弹、火箭和导弹的游戏字段 explosiveMass，缺失或为零时取 shapedExplosiveMass。每单位扣 1 点，缺少有效数据时只记录日志。跑道按机场共享耐久，落点须位于跑道内。机库按命中事件或距模型中心 30 米内的落点计伤，同一弹药对同一设施只结算一次。DCS 模型提前被毁时在空位重建，沿用剩余耐久和出动名额。以上数值仅用于游戏平衡。

[Airfields.lua](src/core/Airfields.lua) 中的 runwayHP、hangarHP 和 repairTime 控制耐久及跑道修复时间。

## 主机安装

仓库仅提供源码。构建任务需要 Rust 工具链和配套的私有服务端仓库。将本仓库放在 `missions/Faultline/`，将服务端仓库放在 `services/`，从两个目录的共同父目录运行以下命令。

```sh
cargo run --locked --manifest-path services/backend/Cargo.toml --bin pack -- missions/Faultline services/server/config ./Caucasus-Faultline.miz
```

将生成的 `Caucasus-Faultline.miz` 放到主机 Saved Games 对应实例的 `Missions/` 下，保留文件名以便脚本识别。将 [FaultlineSlots.lua](hooks/FaultlineSlots.lua) 放入同一实例的 `Scripts/Hooks/`，用于检查双方出生机场、封场和名额。它可与 CoastlineSlots.lua 共存。玩家无需安装脚本。

配套的天气和重启脚本位于 `services/server/hooks/`，分别为 `IronWeather.lua` 和 `SakuraRestart.lua`，兼容两套任务，自动天气、胜利后重启需要项目配套服务。蓝胜设置 900=1、910=1，红胜设置 900=2、920=1。单独加载任务可使用离线天气。

## 验证

安装 Python 和 Lupa 后，在本目录运行 `python tests/run.py --source-only` 可一次完成全部模拟。也可用 Lua 5.1 分别运行以下命令。测试用模拟对象代替 DCS。

```sh
lua tests/slots.lua
lua -e "attacker=1" tests/free_flight.lua
lua -e "attacker=2" tests/free_flight.lua
lua tests/air_ops.lua
```

## 共享雷达

双方调度器与网站共用在空飞机、舰艇和地面防空雷达的当前探测结果，按阵营去重，失联不保留。网站需配套更新 SakuraTelemetry.lua 和 Rust API。

## 空战与对地航迹

进攻和增援拦截编队从出发航点启用 Fighter Sweep，持续搜索，优先交战固定翼飞机，禁止对地攻击。进攻机采用 DCS 最大射程发射策略，拦截机采用最大射程与不可逃逸区间的中间值。实际开火由 DCS 判断。日志中的 [IronAir] missile launch 和 kill 分别记录发射和击杀。地面雷达航迹同时提供给 AI 调度和战术地图，丢失即移除。
