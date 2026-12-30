# Caucasus Faultline

**English** · [简体中文](README.zh-CN.md)

[Mission briefing and frequencies (Chinese)](data/brief.lua) · [Server setup](#server-setup) · [Tests](#tests) · [Tactical map](https://dcs.romimax.com/tactical)

Faultline is a DCS World PvP campaign with AI support on both sides. Capture the other team's home base to win. You can go straight for it on your first sortie or take airfields along the way so you can start closer to the front next time.

| Side | Starting airfields | Defend | Capture to win |
| --- | --- | --- | --- |
| Red | 10 in the west | Anapa-Vityazevo | Vaziani |
| Blue | 11 in the east | Vaziani | Anapa-Vityazevo |

Use dynamic spawn at any open friendly airfield with a free slot. You can start cold or hot. Red holds Sukhumi, Gudauta, Sochi, Maykop and the fields farther west. Blue holds Batumi, Kobuleti, Senaki, Kutaisi, Mineralnye Vody, Nalchik, Mozdok, Beslan and the three fields around Tbilisi.

## Taking an airfield

Clear the air defences, ground troops and local fighter patrol. Reinforcements count as defenders once they come within 6 km of the airfield centre.

Keep at least one player aircraft from your side within **6 km for 60 consecutive seconds**. You can orbit or land. If everyone leaves the circle or the defenders return, the timer resets. Either side can retake a field until a home base falls.

## Runways and hangars

Closing a runway stops departures. The airfield stays with its current owner until the capture timer runs out.

| Facility | Hit points | What happens at zero |
| --- | --- | --- |
| Runways | 1,200 shared per airfield | The field closes. Runways recover fully 15 minutes after the last valid hit. |
| Hangar | 250 each | The field loses one slot from the total shared by players and AI. Aircraft already airborne can keep flying. |

Capturing a field reopens its runways and restores hangar capacity. If DCS destroys a hangar model before its hit points reach zero, the script replaces the model at a free spot and keeps the remaining points and slot.

[Runway.lua](src/atc/Runway.lua) reads `explosiveMass` from the DCS warhead data for bombs, rockets and missiles. It falls back to `shapedExplosiveMass` if the first value is missing or zero. Each unit costs one hit point. With no valid value, the script logs the event and applies no damage.

Runway impacts must fall on the runway surface. A hangar takes damage from a direct hit or an impact within 30 m of its centre. Each weapon counts only once per facility. To change the campaign values, edit `runwayHP`, `hangarHP` and `repairTime` in [Airfields.lua](src/core/Airfields.lua).

## Radar and AI flights

The AI dispatchers and the [tactical map](https://dcs.romimax.com/tactical) share radar contacts from aircraft in flight, ships and ground-based air defences. Each side gets one track per contact. Air and ground tracks disappear when the last sensor loses contact. The map needs matching versions of `SakuraTelemetry.lua` and the Rust API.

Sweep and intercept flights start the DCS `Fighter Sweep` task at departure. They search continuously, give fixed-wing aircraft priority and leave ground targets to other flights. Sweeps use the maximum-range setting. Interceptors use the midpoint between maximum range and the no-escape zone. DCS decides when to fire. Look for `missile launch` and `kill` in the `[IronAir]` log entries.

<a name="主机安装"></a>

## Server setup

Players don't need to install scripts. To host Faultline, you'll need Rust and access to the packer and configuration in our private server repository. This repository contains the mission source only.

Check out Faultline in `missions/Faultline/` and the server repository in `services/`. Run this command from the directory containing both `missions/` and `services/`.

```sh
cargo run --locked --manifest-path services/backend/Cargo.toml --bin pack -- missions/Faultline services/server/config ./Caucasus-Faultline.miz
```

1. Copy `Caucasus-Faultline.miz` to `Saved Games/<server>/Missions/`. Keep the filename so the hook recognises the mission.
2. Put [FaultlineSlots.lua](hooks/FaultlineSlots.lua) in `Saved Games/<server>/Scripts/Hooks/` for the same instance. It checks field ownership, closures and free slots for both sides. You can leave `CoastlineSlots.lua` installed.

The mission can use offline weather. Live weather and automatic restarts after a win require the server services and the `IronWeather.lua` and `SakuraRestart.lua` hooks in `services/server/hooks/`. Both hooks also work with Iron Coast.

| Winner | DCS mission flags |
| --- | --- |
| Blue | `900=1` and `910=1` |
| Red | `900=2` and `920=1` |

## Tests

From the Faultline repository root, run the simulations with Python 3 and Lupa's Lua 5.1 runtime. The tests use mock DCS objects and don't need the private packer.

```sh
python -m pip install lupa
python tests/run.py --source-only
```

To run the individual scenarios with Lua 5.1, use these commands.

```sh
lua tests/slots.lua
lua -e "attacker=1" tests/free_flight.lua
lua -e "attacker=2" tests/free_flight.lua
lua tests/air_ops.lua
```

The [development notes (Chinese)](docs/DEVELOPMENT.md) cover the source layout and tests for a packed mission.
