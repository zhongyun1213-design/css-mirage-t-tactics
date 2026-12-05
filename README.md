<div align="center">

# Mirage · T 方战术训练

**在 Counter-Strike: Source 的本地 BOT 房里，选一套打法，和队友一起进点。**

![Version](https://img.shields.io/badge/version-0.1.8--dev-d59b38)
![Game](https://img.shields.io/badge/game-CS%3ASource-384a5c)
![Runtime](https://img.shields.io/badge/runtime-SourceMod%201.12-527e61)

[三套打法](#三套打法) · [开始游戏](#开始游戏) · [编译安装](#编译安装) · [验证记录](#验证记录)

</div>

---

给 **de_mirage_rc1** 做的 T 方战术插件。开局选择 A 坡与二楼夹 A、B 二楼快攻，或中路转 B 小夹 B，BOT 按路线分工移动、集合、投烟和进点。

> 当前为 **0.1.8-dev 开发版**。B 二楼和中路夹 B 已接入战术烟雾。A 坡与 A 二楼已接入行进路线，链接烟、警家烟和进点闪光仍待实现。

## 能做什么

- **开局选打法** — T 方真人玩家通过菜单选择本回合路线，也可以让 BOT 自由行动。
- **两路夹击** — 中路组走 B 小，二楼组走 B 公寓。B 小组先等烟，二楼组完成超市门烟后，两边再发起进攻。
- **真实投掷** — BOT 走到投掷位、切出烟雾弹、瞄准并出手，插件检查实际起烟位置。
- **烟到再进** — 关键烟落错、投掷失败或超时会中止对应流程，烟生效后才放行队友。
- **逐个跳窗** — B 二楼出口按次序通行，减少多人挤在窗边的情况。
- **避让投掷位** — 开局过点烟的位置被玩家或队友占住时，尝试已校准的备用位。
- **降低运行开销** — 转向与路线更新共用每 0.05 秒一次的导航查询，减少多 BOT 同时执行时的重复计算。

## 三套打法

| 菜单 | 打法 | BOT 行进安排 | 已接入的固定道具 | 当前进度 |
|---|---|---|---|---|
| 1 | A 坡＋A 二楼夹 A | 分成 A 坡和 A 二楼两组 | 待实现 | 路线已接入 |
| 2 | B 二楼快攻 | 从出生点集合，经公寓逐个跳窗进 B | 超市门烟 | 已做四 BOT 路线与烟雾测试 |
| 3 | 中路转 B 小夹 B | 中路组经 B 小，二楼组经公寓 | 中路过点烟、VIP 窗口烟、超市门烟 | 已做同步进点与开启交火测试 |
| 4 | 自由行动 | 交回原生 BOT AI | 由原生 AI 决定 | 可从菜单选择 |

表中列的是插件安排的固定投掷。BOT 原生 AI 也可能自行使用道具。

### 中路夹 B 怎么执行

~~~mermaid
flowchart TD
    A[开局选择第 3 套] --> B[确认过点烟落点并等待起烟]
    B --> C[中路组准备 VIP 烟]
    C --> D[确认 VIP 烟后过中路]
    D --> E[B 小组在进点前等待]
    A --> F[二楼组向 B 公寓集合]
    F --> G[投掷超市门烟]
    D --> G
    E --> H{超市门烟已生效}
    G --> H
    H --> I[B 小前压与二楼跳窗]
~~~

执行期间，BOT 正常移动到目标位置。校准工具中的传送命令用于单独测试点位。

## 开始游戏

安装完成后，在 Steam 的 CSS 启动选项中加入：

~~~text
-insecure
~~~

1. 从 Steam 启动 CSS，建立本地 <code>de_mirage_rc1</code> BOT 房。
2. 加入 **T 方**，让 T 方有队友 BOT。
3. 开局菜单按 **1 / 2 / 3** 选择打法，按 **4** 自由行动。
4. 需要重新打开菜单时，在控制台输入：

~~~text
sm_mirage_plan
~~~

插件当前面向 **本地 listen server、单真人、T 方**。使用 <code>-insecure</code> 启动时，游戏会拒绝加入 VAC 安全服务器。

## 编译安装

需要 Python 3、SourceMod 1.12、SDKTools，以及相应的游戏扩展和 gamedata。以下命令在仓库根目录执行。

### 1. 准备地图

把仓库 <code>maps/</code> 中的 BSP 和 NAV 复制到游戏 <code>cstrike/maps/</code>。

地图版本和哈希可在 [地图清单](maps/manifest.json) 核对。当前路线基于这套地图文件。

### 2. 生成导航表并编译

~~~powershell
python tools/mirage_nav.py maps/de_mirage_rc1.nav
& '你的SourceMod目录/scripting/spcomp64.exe' src/mirage_tactics.sp '-obuild/mirage-tactics/mirage_tactics.smx'
~~~

### 3. 放入游戏目录

~~~text
cstrike/
└─ addons/
   └─ sourcemod/
      ├─ configs/
      │  └─ mirage_nav.txt      ← build/mirage-tactics/mirage_nav.txt
      └─ plugins/
         └─ mirage_tactics.smx  ← 编译生成的 SMX
~~~

重启游戏、建立地图后，在控制台输入 <code>sm_mirage_status</code> 检查状态。正常加载会显示 <code>ready=1</code> 和 <code>areas=625</code>。

## 验证记录

| 检查项目 | 已记录的结果 | 验证范围 |
|---|---|---|
| 中路夹 B | 三颗烟确认落点，四 BOT 到达 B | 已跑受控流程与开启双方移动、射击的场景 |
| 出生点被占 | 使用备用位投出过点烟，后续 VIP 烟和超市烟完成 | 真人被放到原投掷位模拟占位，BOT 从出生点执行 |
| B 二楼快攻 | 四 BOT 在烟生效后依次出窗并到点 | 受控回归测试 |
| 导航性能 | 固定 VIP 视角的旧查询采样为 6 / 6 / 6 FPS，新查询为 59 / 57 / 59 FPS | 开局短时 HUD 读数，帧率随机器和场景变化 |

[查看验证资料](evidence/README.md) · [查看占位修复记录](evidence/vip-smoke-fix-018.json)

<details>
<summary>展开导航优化的游戏内帧率截图</summary>

上三行是旧导航查询，下三行是优化后的查询。

![固定视角的帧率对比](evidence/perf-hud-samples.jpg)

</details>

## 还在完善什么

- **A 点道具** — 链接烟、警家烟与进点闪光。
- **烟雾覆盖** — 继续核查边缘视角、不同出生位与实战干扰。
- **战斗衔接** — 继续完善交火中接管、携包下包与不同人数下的执行。
- **经济体系** — 当前实验逻辑会通过 GivePlayerItem 补充战术烟，需要进一步接入购买与经济。
- **运行验收** — 增加跨回合、不同出生位和完整比赛的重复测试。

目前菜单与路线仅覆盖 Mirage 的 T 方。

## 开发与点位校准

| 文件 | 用途 |
|---|---|
| [src/mirage_tactics.sp](src/mirage_tactics.sp) | 战术菜单、导航、投掷及进点控制 |
| [src/mirage_probe.sp](src/mirage_probe.sp) | 本地点位、观察位置与真实投掷测试 |
| [tools/mirage_nav.py](tools/mirage_nav.py) | 从 NAV 生成路线查询表 |
| [tools/mirage_probe_batch.py](tools/mirage_probe_batch.py) | 批量记录投掷落点 |
| [maps/manifest.json](maps/manifest.json) | 测试用地图与 NAV 的哈希 |
| [evidence/](evidence/) | 测试记录、截图与验证说明 |

批量校准时额外编译并载入 probe，开启本地 <code>sv_cheats 1</code>，设置 <code>CSS_RCON_PASSWORD</code> 与 <code>CSS_SM_LOG</code> 环境变量，再运行：

~~~powershell
python tools/mirage_probe_batch.py cases.json
~~~

每个 case 包含 <code>id</code> 与 <code>parameters: [x,y,z,pitch,yaw,jump,sidevelocity]</code>。源码保留 <code>mirage_test_*</code> 调试入口，测试时应记录是否使用传送。

## 参考与地图归属

道具点位参考用户指定的 Mirage 教学视频，投法需按 CSS 地图几何重新校准。[Bilibili 道具教学](https://www.bilibili.com/video/BV1ip4y1d76S/)

测试使用的第三方地图保留原作者归属，分发说明见 [验证资料](evidence/README.md) 与 [地图清单](maps/manifest.json)。

---

本地比赛统计可以搭配 [CSS 换边与 Rating 插件](https://github.com/zhongyun1213-design/css-halftime-rating) 使用。
