# A-Joke 实时战斗演出与角色资产

主要运行环境为 Godot 4.7.2、GL Compatibility。战场保留原有 2.5D 路线。角色在镜头前使用二维原画、变形网格和三维骨架，脚底、武器、阴影、弹道与场地在同一空间内求解。

[逐角色动作及技能表](combat-catalog.md)　[美术资源与绘制记录](prompts.md)　[尺寸及 SHA-256](art-manifest.json)

## 覆盖范围

19 个可选角色、八门形态、15 个尖塔敌人合计 35 套。每套有八格基础动作、四格补画和独立胜姿。9 页胜姿图使用裁区复用纹理。新增或修正 74 张 PNG。对照测试按角色与技能的组合计数，同名技能可出现在多名角色的表中。

| 分级 | 主动组合 | 使用四格补画 | 使用基础图集 |
|---|---:|---:|---:|
| 普攻 | 32 | 14 | 18 |
| 常规 | 40 | 18 | 22 |
| 标志 | 19 | 19 | 0 |
| 奥义和限定 | 12 | 10 | 2 |
| 合计 | 103 | 61 | 42 |

标志和奥义的镜头、特写、能量层与关键姿势在实时场景中组合。回春、斩魂是持有者不固定的尖塔奖励。现有 11 幅宽幅特写覆盖 12 个奥义组合。另有 41 个阶段及被动项目。完整三维侧背模型与可选写实比例立绘仍未制作。

## 调整入口

| 任务 | 对应文件 |
|---|---|
| 基础图集、骨骼状态、关键帧时序 | [sky_actor.gd](../../ui/sky_actor.gd)、[actor_rig.gd](../../ui/actor_rig.gd)、[actor_motion.gd](../../ui/actor_motion.gd) |
| 图集裁框、手脚定位、独立剑杖 | [key_art.gd](../../ui/court/key_art.gd)、[held_item.gd](../../ui/court/held_item.gd)、[figure.gd](../../ui/court/figure.gd) |
| 技能分级、队列、附伤与浮字 | [arena_fx.gd](../../ui/arena_fx.gd)、[sky_arena.gd](../../ui/sky_arena.gd)、[game_ui.gd](../../ui/game_ui.gd) |
| 摄像机、特写与终结复位 | [stage.gd](../../ui/court/stage.gd)、[framing.gd](../../ui/court/framing.gd)、[skill_cutin.gd](../../ui/skill_cutin.gd)、[finale.gd](../../ui/court/finale.gd) |
| 能量、形体、残影与环境受光 | [impact.gd](../../ui/court/impact.gd)、[forms.gd](../../ui/court/forms.gd)、[hero.gdshader](../../ui/court/hero.gdshader)、[garden.gd](../../ui/court/garden.gd) |
| Web 客户端及导出 | [court_motion.gd](../../tools/court_motion.gd)、[actors.js](../../browser/actors.js)、[build_browser.py](../../tools/build_browser.py)、[build_web.py](../../tools/build_web.py) |

- 16 骨链在 525 个顶点、960 个三角形的网格上使用 9 种权重分区，分别处理俯身、伸掌、高举、横过膝盖的短刃及低位持物等动作。头发、衣摆、前后手和脚底有独立控制。
- 破败王者的待机为身侧单手低握、剑尖贴地、另一手松开。出剑时短暂换握，回腰后转回原侧。复核左右朝向时，检查剑尖、接触影、名牌和下方操作区。医疗兵与术师后手持杖、前手引导能量。
- 0.38 秒为原轨参考触点。普通首击 274 毫秒，标志技与奥义按技能单独定时。主动防御在护盾生效时保持承力，被打到盾上时使用格挡动作。跳过、变速和简化模式均需复核，避免修改全局时间倍率。
- 伤害数字和显示血条延迟到实际命中，权威状态照常接收。附伤与吸血走已有行动通道，多段、反击、免疫、复活和回合末延迟伤害分开确认。终结镜头仅在判胜后进入，桌面版预读胜者图页，避免切镜瞬间才解码。

## 复测

先在已导入的项目运行 [回归工具](../../tools/regression.py)。集成环境还需 Node.js 与 FFmpeg。角色动作、骨架、技能分层、时序、终结和输入各有对应测试。浏览器动作文件可用 [web_actor_motion.mjs](../../tests/web_actor_motion.mjs) 读取构建目录复核。

实机对照可从 [combat_capture.tscn](../../tools/combat_capture.tscn) 进入正式主场景，使用固定 60 Hz 和独立输出目录。代表性参数为 `ruin ruin4 win_ruined_king guard rush heal gate crowd`。脚本设置气、生命、技能解锁和目标，使用正式手势与战斗结算。统计帧率请单独运行 [court_benchmark.tscn](../../tools/court_benchmark.tscn)，关闭垂直同步，不使用录像、固定步长或无窗口模式。安装包、临时截图、原始日志和个人签名只保存在本地。

## 待完善

- [目录末表](combat-catalog.md) 列出仍使用基础帧的 42 个组合。优先核对火球、治疗、投掷、弓击与恢复的发力位置和姿势过渡。
- 在窄屏复核两阶段宙斯的靴底、四人局破败王者的剑尖，以及远射终结时手指边缘的色散。
- Web Lite 已按特效分组减少一次编译的工作量，首次进入新效果组仍可能卡顿。目标手机、显存受限设备和公网房间需分别验证。
- 当前用作开发与试玩。角色设定、图像、语音和其他第三方内容的来源记录不代表已取得对外发行授权。
