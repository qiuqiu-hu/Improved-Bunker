# 可运行地堡发电系统

**《僵尸毁灭工程》42 版模组**
**更好的地堡**
让原本形同虚设的发电机房发挥作用

## 功能特性

- 储油罐（编号`64-71`）可接收燃料容器加注的汽油。
- 工作油罐（编号`72-75`）会自动从储油罐补充油料。
- 总控开关（编号`176`）打开控制面板，可查看燃料量、设备状态、运行时长、负载、通风以及电力状态。
- 地下设施的供电范围覆盖整栋建筑所占区域以及全部相关楼层。
- 地表设施使用可配置的供电半径。
- 带有通风系统的设施可以抑制或开启发电机废气毒性效果。
- 黛莉拉号（PS Delilah）自带废气处理机制，给船只供电且不会产生地堡毒气。
- 沙盒设置里提供开关，用来启用 / 关闭这套改良地堡毒气系统。
- 玩家第一次交互对应总控开关时，模组会识别未登记的其他自制地图模组。
- 地图制作者可以通过 `BunkerGeneratorMarchRidge.RegisterFacility` 函数手动注册新增设施。

## 支持的设施

表格

| 设施名称 | 总控开关坐标 |
| --- | --- |
| 河畔镇学校地下室 | `6485,5449,z=-1` |
| 罗斯伍德西北工业设施 | `7961,11274,z=0` |
| 三月岭学校地堡 | `9949,12615,z=-4` |
| 靠岸河船 | `2058,5684,z=-1` |
| 安瑞斯镇地下仓库 | `12569,11564,z=-10` |

## 安装方法

1. 将 `BunkerGeneratorMarchRidge` 文件夹复制到：
`%USERPROFILE%\Zomboid\mods\`
2. 在游戏模组菜单开启 **Bunker Generator Systems（可运行地堡发电系统）**
3. 添加或更新模组后，请重启《僵尸毁灭工程》

## 兼容性说明

- 不会替换《僵尸毁灭工程》原生 `.class` 文件。
- 在独立的不可访问状态层使用隔离式的隐藏发电机后端逻辑。
- 不会删除或修改游戏原版右键菜单选项。
- 附带开放 API 与外部注册表，供其他地图模组对接。
- 多人服务器的权限校验尚未完全经过测试。

详见文档：[兼容性说明](docs/COMPATIBILITY_CN.md)、[创意工坊上传指南](docs/WORKSHOP_UPLOAD_CN.md)

## 许可协议

本模组采用 **知识共享署名 - 非商业性使用 4.0 国际许可协议（CC BY-NC 4.0）**
[https://creativecommons.org/licenses/by-nc/4.0/](https://creativecommons.org/licenses/by-nc/4.0/)

中文简述：
允许自由查看、学习、修改、分发本模组；**严禁任何商用行为**。
禁止倒卖、付费售卖以及一切盈利相关行为。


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

