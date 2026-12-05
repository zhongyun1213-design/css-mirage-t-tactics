# Mirage RC1 T BOT Tactics — 未完成开发版

Counter-Strike: Source / SourceMod 的 `de_mirage_rc1` T方战术原型。不是已完成的战术包，不适合直接当正式版本安装。

## 已有源码

- `src/mirage_tactics.sp`：导航移动、A坡/A二楼夹A、B二楼进攻、中路/B小夹B菜单及真实BOT投掷超市烟的执行状态机。
- `src/mirage_probe.sp`：本地 sv_cheats 校准工具，提供位置读取、观察点、真实BOT烟雾投掷实验。包含传送，仅供校准，不能把结果作为从出生点完整执行的证据。
- `tools/nav_reader.py` 和 `tools/mirage_nav.py`：从用户自备地图NAV生成625区域、10目标的导航表。
- `tools/mirage_probe_batch.py`：通过本地RCON批量记录实际投掷落点。

## 构建

所用 BSP/NAV 已放在 `maps/`（见哈希清单），复制到游戏 `cstrike/maps/`。另需 Python 3、SourceMod 1.12 + SDKTools/CS:Source扩展和gamedata，不分发参考视频或第三方运行库。地图保留原作者归属，本项目不为第三方地图另授许可证。

```powershell
python tools/mirage_nav.py maps/de_mirage_rc1.nav
& '路径/spcomp64.exe' src/mirage_tactics.sp '-obuild/mirage-tactics/mirage_tactics.smx'
```

将生成 `build/mirage-tactics/mirage_nav.txt` 放入游戏 `addons/sourcemod/configs/`，SMX放入 `addons/sourcemod/plugins/`。Steam用 `-insecure`，建立本地该地图BOT房，T方用 `sm_mirage_plan` 菜单。只建议隔离测试环境；插件校验listen server和唯一真人。调试入口 `mirage_test_*` 仍保留，正式发布前应移除。

批量校准需要额外编译probe并载入，设置环境变量 `CSS_RCON_PASSWORD` 和 `CSS_SM_LOG`（当前SourceMod日志绝对路径），再运行 `python tools/mirage_probe_batch.py cases.json`。本地RCON端口27028，测试sv_lan 1 / sv_cheats 1；请自行配置凭据，勿提交。case包含 `id` 和 `parameters: [x,y,z,pitch,yaw,jump,sidevelocity]`。

## 已观察到的进展

- A/B/中路路线曾在无战斗测试中到达目标；不代表实战通过。
- 2026-12-02 19:23:45—19:25:03：4名BOT从出生点执行B路线、集合、真实投烟、逐一出窗并到B；最后出窗只剩约0.79秒估计烟期余量。另有局部传送集合测试，不能与完整路线测试混淆。
- 已处理斜坡导航面的四角高度判断、部分窗口堵塞、投烟手断开连接后的处理。

## 未完成

1. VIP烟、中路过点烟、A链接烟、A警家烟尚未集成验证；中路夹B的超市烟也未完整接入。
2. B烟覆盖边缘、四人时序余量、不同出生位与有CT对抗的重复测试。
3. A二楼及B通道速度/卡点、战斗中控制权交接、经济/购买、携包下包流程及Steam正常入口完整验收。
4. 源码包含GivePlayerItem等实验逻辑与测试命令，需要在正式模式处理经济并剥离测试入口。

原状态文件中的早期“最新全流程未完成”描述已被上述19:23测试更新，但整个项目仍未通过验收。本仓库不包含未脱敏的原始游戏日志或本机配置；脱敏测试日志和验证范围见 [evidence/README.md](evidence/README.md)。

参考：用户指定的道具教学 https://www.bilibili.com/video/BV1ip4y1d76S/ ，视频未随源码分发。

### 0.1.7-dev

中路夹 B 已接入中路过点烟、VIP 窗口烟和超市门烟。B 小组等待超市烟起效，再与二楼组一起进点。A 点链接烟和警家烟仍待实现。

导航查询现在由转向和路线更新共用。在同一 VIP 视角测试中，旧查询的三次 HUD 读数为 6、6、6 FPS，新查询为 59、57、59 FPS。这是开局短时采样。见 [游戏截图](evidence/perf-hud-samples.jpg)。

### 0.1.8-dev

Fixed the plan 3 utility approach when a player occupies the fixed T-spawn smoke mark. A second physically calibrated mark is selected when the first is occupied, with its own measured detonation target. Throw arrival tolerance is four map units. The previous 1.8-unit tolerance could leave a thrower waiting only 2.6 units from its mark. Deadline logs now include the phase, VIP flag, owner and position.

In a controlled obstruction test, the human was placed at the primary mark with normal collision. Bots started from their spawn positions, used the alternate mark, confirmed all three smoke detonations and reached B. This test simulates occupancy and does not establish the exact obstruction in older user sessions, whose logs only recorded phase 0 timeouts.
