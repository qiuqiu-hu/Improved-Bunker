# Working Bunker Generator Systems

**Project Zomboid Build 42 mod**

**更好的地堡**

让没用的发电机房变的有用

## Features

- Storage tanks `64-71` accept petrol from fuel containers.
- Working tanks `72-75` are replenished automatically from the storage tanks.
- Master switch `176` opens a control panel with fuel, condition, runtime, load, ventilation, and power status.
- Underground facilities power their complete building footprint and all relevant floors.
- Surface facilities use a configured radius.
- Facilities with ventilation can suppress or enable generator exhaust toxicity.
- PS Delilah uses built-in exhaust and powers the ship without bunker toxicity.
- A sandbox option toggles the improved bunker gas system.
- Unknown modded maps are detected when the player first interacts with a matching master switch.
- Map authors can register facilities explicitly through `BunkerGeneratorMarchRidge.RegisterFacility`.

## Supported Facilities

| Facility | Master switch |
|---|---|
| Basement of Hebin Town School | `6485,5449,z=-1` |
| Rosewood Northwest Industrial Facility | `7961,11274,z=0` |
| Bunker of Sanyue Ridge School | `9949,12615,z=-4` |
| PS Delilah Inland Waterway Vessel | `2058,5684,z=-1` |
| Underground warehouse in Anruisi Town | `12569,11564,z=-10` |

## Installation

1. Copy `BunkerGeneratorMarchRidge` into:

   `%USERPROFILE%\Zomboid\mods\`

2. Enable **Bunker Generator Systems** in the in-game Mods menu.
3. Restart Project Zomboid after adding or updating the mod.

## Compatibility

- Does not replace Project Zomboid `.class` files.
- Uses isolated hidden generator backends on an unreachable state layer.
- Does not remove or modify vanilla context-menu entries.
- Includes an API and external registration table for map mods.
- Multiplayer server authority is not yet fully validated.

See [Compatibility](docs/COMPATIBILITY_CN.md) and [Workshop Upload](docs/WORKSHOP_UPLOAD_CN.md).

## License

This mod is licensed under **CC BY-NC 4.0**.
https://creativecommons.org/licenses/by-nc/4.0/

中文简述：
允许自由查看、学习、修改、分发本模组；**严禁任何商用行为**。
仅禁止倒卖、付费售卖、盈利相关行为。
如果需要商用，必须单独向作者秋秋申请授权。
