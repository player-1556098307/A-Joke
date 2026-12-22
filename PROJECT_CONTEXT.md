---
AIGC:
  ContentProducer: '001191110102MAD55U9H0F10002'
  ContentPropagator: '001191110102MAD55U9H0F10002'
  Label: '1'
  ProduceID: 'f19792d1-c91d-400a-ba7e-78f7154b5055'
  PropagateID: 'f19792d1-c91d-400a-ba7e-78f7154b5055'
  ReservedCode1: '6d60113f-3b7d-47eb-9a6a-f521e8675d68'
  ReservedCode2: '6d60113f-3b7d-47eb-9a6a-f521e8675d68'
---

# A-Joke Test 项目上下文

> 本文件供 AI Agent 快速理解项目全貌，无需重复探索即可开始开发/测试/运维。
> 最后更新于 2026-12-21。运行入口、规则和测试以仓库内可执行文件为准。

---

## 1. 项目概况

- A-Joke 是回合制猜拳与技能对战游戏。当前版本号由 `project.godot` 的 `config/version` 定义。
- 工程使用 Godot 4.7 的 GL Compatibility 渲染器，回归环境为 Godot 4.7.2。下文命令从含 `project.godot` 的仓库根目录运行，Godot 路径由环境变量 `GODOT` 提供。
- **Git 远端**: `https://github.com/player-1556098307/A-Joke.git`（main 分支）
- 主菜单由 `scenes/main_menu.gd` 的 `MODES` 定义，包含经典对战、联机对战和慈悲尖塔。HGW 与冬木战棋保留测试，正式导出排除这些资源。
- **UI 设计进度**见 [全部 UI 拆解清单](UI-拆解清单.md) 和 [可交互白模总览](prototype/ui_map_prototype.html#overview)。[本轮变更](prototype/ui_map_prototype.html#updates) 覆盖原生 M01 启动、M02 主菜单、M03 设置及 M04–M06、M08 四个分类和 M09 退出确认。设置采用 B 版左侧目录，外层跟随主题，取消底部提示。独立网页设置仍是 M07。
- 原生封面由 `ui/menu/cover_stage.gd` 供主菜单和设置预览共用。`SettingsManager.menu_theme` 跨启动保存，`SceneManager.cover_pair` 仅保留本次启动的左右人物。进入设置或返回菜单时不要重新抽选。
- **IP**: 不限于火影忍者（线下版多 IP），当前线上版以火影角色为主
- **设计理念**: 灵感来源于三国杀（座位距离机制）+ 石头剪刀布 + 角色技能对战

---

## 2. 目录结构

```
A-Joke/
├── project.godot              # Godot 项目配置（autoload 定义在此）
├── CLAUDE.md                  # 通用编码准则（非项目特定）
├── PROJECT_CONTEXT.md         # ← 本文件
├── icon.svg
├── export_presets.cfg         # 导出预设
├── deploy_server.py           # 先校验 Linux 导出，再按需切换服务
├── proxy.ps1                  # 网络代理脚本
├── test_rpc.py                # RPC 测试脚本
│
├── core/                      # 核心逻辑（所有autoload单例+游戏机制）
│   ├── game_manager.gd        # BattleSession 阶段驱动和战斗结算
│   ├── action_rules.gd        # 技能变招、代价、目标和可执行条件
│   ├── battle_control.gd      # 手动、辅助和自动控制
│   ├── battle_backtrack.gd    # 成员、离场记录及座位快照
│   ├── damage_hit.gd          # 防御和首次致死归属
│   ├── player_state.gd        # 玩家状态、夺舍体及原身快照
│   ├── round_resolver.gd      # 手势结算 + 技能效果执行
│   ├── ai_controller.gd       # AI 决策
│   ├── distance_system.gd     # 环形座位距离计算
│   ├── action_log.gd          # 行动日志
│   ├── match_record.gd        # 对局记录
│   ├── player_match_stats.gd  # 玩家对局统计
│   ├── skill_use_log.gd       # 技能使用日志
│   ├── round_snapshot.gd      # 回合快照
│   ├── player_state_snapshot.gd # 玩家状态快照
│   ├── scene_manager.gd       # 跨场景数据传递（autoload）
│   ├── settings_manager.gd    # 设置持久化（autoload）
│   ├── net/                   # 联机层
│   │   ├── NetworkManager.gd  # Nakama 认证 + ENet 连接（autoload）
│   │   ├── NetworkProtocol.gd # 协议 2 与公开玩家字段
│   │   ├── room_turns.gd      # 输入票号与服务端截止时间
│   │   ├── NetworkGameHost.gd # 主机：GameManager 信号→RPC 广播
│   │   ├── NetworkGameClient.gd # 客户端：RPC→信号映射
│   │   ├── ClientStateSync.gd # 状态同步
│   │   ├── RoomManager.gd     # 房间生命周期（autoload）
│   │   └── LatencyMonitor.gd  # 延迟监控
│   └── hgw/                   # HGW 大逃杀模式（独立子系统）
│       ├── hgw_game_manager.gd
│       ├── hgw_player_state.gd
│       ├── combat_manager.gd
│       ├── damage_resolver.gd
│       ├── energy_manager.gd
│       ├── event_table.gd
│       ├── grail_manager.gd
│       ├── seal_manager.gd
│       ├── shrink_ring.gd
│       ├── terrain_effect.gd
│       ├── map_generator.gd
│       ├── boss_ai.gd
│       └── hgw_ai_controller.gd
│
├── data/
│   └── characters.gd          # 角色数据表（autoload，硬编码 LIST + get_by_id）
│
├── resources/                 # 资源文件（.tres）
│   ├── character_data.gd      # CharacterData 类定义
│   ├── skill_data.gd          # SkillData 类定义
│   ├── skill_effect.gd        # SkillEffect 类定义（含 EffectType 枚举）
│   ├── characters/            # 19 个可选角色及独立尖塔模板
│   │   ├── 漩涡鸣人.tres / 宇智波佐助.tres / 宇智波佐助（疾风传）.tres
│   │   ├── 春野樱.tres / 春野樱（疾风传）.tres / 漩涡鸣人（疾风传）.tres
│   │   ├── 千手柱间.tres / 千手柱间（秽土转生）.tres / 迈特凯.tres
│   │   ├── 希耶尔.tres / 卫宫.tres / 宇智波泉奈.tres
│   │   ├── 宇智波止水（须佐能）.tres / 宇智波止水（天劫）.tres
│   │   ├── 波风水门.tres      # minato
│   │   ├── 黑塔.tres / 大黑塔.tres
│   │   ├── 奥伯龙.tres / 阿尔托莉雅·卡斯特.tres
│   │   ├── portraits/         # 角色立绘图片
│   │   └── skills/            # 止水技能独立资源文件
│   └── portraits/             # 其他立绘
│
├── ui/
│   ├── game_ui.gd             # 展示已还原的状态及输入窗口
│   └── references/            # UI 参考资源
│
├── scenes/                    # 场景文件
│   ├── main.tscn              # 主场景入口
│   ├── main_menu.tscn         # 主菜单
│   ├── character_select.gd/.tscn # 角色选择
│   ├── game_ui.tscn           # 游戏界面场景
│   ├── game_over.gd/.tscn     # 游戏结束
│   ├── settings.gd/.tscn      # 设置
│   ├── tower/                 # 慈悲尖塔，详见第 16 节
│   ├── net/                   # 联机场景
│   └── hgw/                   # HGW 场景
│
├── tests/                     # 场景、联机、网页和部署测试
│   ├── *.gd                   # 测试脚本（extends Node）
│   └── *.tscn                 # 测试场景
│
├── browser/                   # 网页前端
├── server/
│   ├── browser_session.gd     # 网页会话与消息桥接
│   ├── browser_solo.gd        # 网页单机对战和尖塔存档
│   └── server_main.gd/.tscn   # 服务端入口（导出为二进制部署）
│
├── addons/
│   ├── com.heroiclabs.nakama/ # Nakama SDK（联机后端）
│   └── character_wizard/      # 角色创建向导插件
│
├── assets/                    # 美术/音效资源
└── tools/                     # 工具脚本
```

---

## 3. Autoload 单例（9 个）

在 `project.godot` 的 `[autoload]` 段定义，全局可直接用类名访问：

| 单例名 | 脚本 | 职责 |
|---|---|---|
| `GameManager` | `core/game_manager.gd` | 本地战斗和联机镜像，独立房间各有自己的 BattleSession |
| `SceneManager` | `core/scene_manager.gd` | 跨场景数据传递 |
| `SettingsManager` | `core/settings_manager.gd` | 设置持久化（ConfigFile → user://settings.cfg） |
| `Soundscape` | `core/soundscape.gd` | 场景音乐与战况反馈 |
| `SFXManager` | `core/sfx_manager.gd` | 音效与网络事件 |
| `NetworkManager` | `core/net/NetworkManager.gd` | 连接和重连生命周期 |
| `Nakama` | `addons/com.heroiclabs.nakama/Nakama.gd` | 在线后端 SDK |
| `Characters` | `data/characters.gd` | 保留 LIST 和 get_by_id，数据来自 CharacterRegistry |
| `RoomManager` | `core/net/RoomManager.gd` | 房间生命周期管理 |

独立战斗测试可创建 `BattleSession.new()`。只有测试全局场景和原生客户端镜像时才需要使用 `GameManager`。

---

## 4. 游戏阶段状态机

```
SETUP → GESTURE_INPUT → RESOLVING → [TIEBREAK_INPUT → TIEBREAK_RESOLVING] →
  PREPARATION → ACTION_INPUT → APPLYING → ELIMINATION → END_PHASE → ROUND_END →
  GESTURE_INPUT（下一回合）... → GAME_OVER
```

| 阶段 | 说明 |
|---|---|
| `SETUP` | 初始化 |
| `GESTURE_INPUT` | 等待所有玩家出拳（麻痹玩家自动 SKIP） |
| `RESOLVING` | 手势结算（0.5秒延时后执行 `_resolve_round`） |
| `TIEBREAK_INPUT` | 多人胜出时加赛出拳 |
| `TIEBREAK_RESOLVING` | 加赛结算 |
| `PREPARATION` | 准备阶段：有准备技能的玩家按逆时针轮询释放（泉奈荣耀/卫宫投影/新止水回溯） |
| `ACTION_INPUT` | 胜者选择行动（聚气/使用技能） |
| `APPLYING` | 执行行动效果 |
| `ELIMINATION` | 淘汰检测（HP<=0 判定） |
| `END_PHASE` | 回合结束前：钟结算 + 招架决策 |
| `ROUND_END` | 回合结束：延迟伤害/九尾推进/状态递减 |
| `GAME_OVER` | 游戏结束 |

### 阶段流转关键规则

1. **GESTURE_INPUT 进入时**：若 `_prev_phase` 不是 RESOLVING/TIEBREAK_RESOLVING（新回合而非平局重出），则 `_current_round_number += 1`，并调用 `_apply_paralyze()`
2. **_resolve_round**：单胜者 → 设 `_sole_winner_id` → 拍快照 → 进入 PREPARATION；多人胜出 → TIEBREAK_INPUT；平局 → 清手势回 GESTURE_INPUT
3. **RESOLVING 延时**：`_resolve_timer.wait_time = 0.5`（非2秒），动画与流程解耦
4. **END_PHASE → 招架决策**：有钟机制的胜者被询问是否招架；人类玩家发 `end_phase_bell_decision_required` 信号等待 UI 回复，**测试中必须连接此信号并回复，否则流程挂起**

---

## 5. 核心数据模型

### 5.1 PlayerState（`core/player_state.gd`）

存储单个玩家一局完整状态。`class_name PlayerState extends RefCounted`。

**枚举**:
- `Gesture { NONE, ROCK, SCISSORS, PAPER, SKIP }`
- `ActionType { NONE, CHARGE, USE_SKILL }`

**基础字段**:
- `player_id: int` — 玩家ID（0-based）
- `player_name: String`
- `character: CharacterData`
- `hp: float` — 当前生命值
- `energy: int` — 当前能量
- `is_alive: bool` / `is_human: bool`
- `current_gesture: Gesture` — **本回合手势（字段名是 `current_gesture`，不是 `current_round`）**
- `pending_action: ActionType` / `pending_skill_index: int` / `skill_target_id: int`

**跨回合持续状态字段**（按角色/机制分组）:

| 字段 | 类型 | 适用角色/机制 | 说明 |
|---|---|---|---|
| `shield` | int | 通用 | -1=全挡, >0=数值, 0=无 |
| `paralyze_turns` | int | 通用 | 麻痹剩余回合（自动SKIP出拳，不可用任何技能） |
| `knockdown_turns` | int | 通用 | 击飞剩余回合（可猜拳但强制聚气） |
| `knockdown_consumed_this_round` | bool | 通用 | 击飞本回合是否已生效 |
| `clone_count` | int | 通用 | 影分身数量 |
| `delayed_damages` | Array[Dictionary] | 通用 | 延迟伤害队列 [{damage, trigger_in, attacker_id}] |
| `unlocked_skills` | Array[SkillData] | 通用 | 运行时解锁技能 |
| `skill_disabled_turns` | int | 通用 | 失去技能剩余回合 |
| `limited_skills_used` | Array[String] | 通用 | 已用限定技列表 |
| `dealt_damage_this_round` | bool | 通用 | 本回合是否造成伤害（钟获取判定） |
| `took_damage_this_round` | bool | 通用 | 本回合是否受伤（狂战士判定） |
| `bell_count` / `counter_stance` | int / bool | 柱间 | 钟/防反 |
| `gate_count` / `invincible_turns` / `burning` / `berserker` / `consecutive_rounds` / `lost_skills` | - | 迈特凯 | 八门/无敌/燃烧/狂战/连胜/永久失去技能 |
| `pending_hp_payment` | - | 迈特凯 | 血付待定 |
| `ftg_marks` / `ftg_marked_by` / `nine_tails_stage` / `nine_tails_invincible` | - | 水门 | 飞雷神标记/九尾 |
| `can_crit_next` / `crit_checked_this_round` | - | 希耶尔 | 暴击 |
| `max_energy` / `stomp_active` / `force_win_next_round` | - | 秽土柱间 | 气上限/跺脚/强制判胜 |
| `projected_skill` / `projected_used_this_round` / `binding_field_turns` / `binding_field_targets` / `binding_field_skills` / `binding_field_force_win` | - | 卫宫 | 投影/无限剑制 |
| `glory_unlocked` / `glory_used_this_round` / `untargetable_turns` / `uchiha_stance` | - | 泉奈 | 荣耀/招架/不可选 |
| `susanoo_spiral_unlocked` / `has_kotoamatsukami_skill` / `kotoamatsukami_used` / `takeover_active` / `koto_awaiting_confirm` / `last_hit_by_id` | - | 止水(须佐) | 须佐链/夺舍 |
| `phantom_count` / `backtrack_snapshot` | - | 止水(天劫) | 幻影/回溯快照 |
| `damage_bonus_basic` / `charge_bonus` / `damage_reduction` / `regen_per_round` | - | 慈悲尖塔buff | 层间奖励持久化：增伤/聚气+/减伤/每回合回血 |

**关键方法**:
- `capture_backtrack_snapshot() -> Dictionary` — 新止水回溯用全体快照（~40字段）
- `restore_from_backtrack_snapshot(snap: Dictionary)` — 从快照恢复全部字段
- `save_pre_takeover_snapshot()` / `restore_pre_takeover_snapshot()` — 旧止水夺舍前后状态
- `reset_round_data()` — 每回合开始重置临时数据（手势/行动/伤害标记等）
- `get_all_skills() -> Array[SkillData]` — 返回角色固有技能 + 解锁技能，过滤禁用/限定/被动等

### 5.2 CharacterData（`resources/character_data.gd`）

```
character_name: String
max_hp: float
basic_attack_cost: int = 1
portrait: Texture2D
alternate_portrait: Texture2D = null
avatar_emoji: String = ""
skills: Array[SkillData]
tags: Array[String] = []     # 战士/法师/坦克/刺客（可多个）
grade: String = "C"          # C/B/A/S（角色选择界面筛选）
```

### 5.3 SkillData（`resources/skill_data.gd`）

```
skill_name: String
description: String
energy_cost: int
min_range: int
max_range: int              # 999=无限
effects: Array[SkillEffect]
bell_cost: int = 0          # 钟消耗
is_limited: bool = false    # 限定技
bonus_if_paralyzed: int = 0 # 禁锢增伤
is_passive: bool = false    # 被动技
can_pay_with_hp: bool = false
ftg_cost: int = 0           # 飞雷神标记消耗
```

### 5.4 SkillEffect（`resources/skill_effect.gd`）

```
effect_type: EffectType
value: float
target: EffectTarget        # ENEMY_SINGLE / ENEMY_ALL / SELF / ENEMY_SPLASH
duration: int = 1           # DELAYED_DAMAGE用
unlock_skill: SkillData     # UNLOCK_SKILL用
splash_range: int = 1       # ENEMY_SPLASH用
bonus_if_paralyzed: int = 0
lose_skill_name: String = ""# LOSE_SKILL用
```

### 5.5 EffectType 完整枚举（57种）

| 值 | 枚举名 | 说明 |
|---|---|---|
| 0 | DAMAGE | 直接伤害，value=伤害量 |
| 1 | SHIELD | 护盾，value=-1全挡/>0数值 |
| 2 | PARALYZE | 麻痹，value=回合数 |
| 3 | CHANGE_DISTANCE | 改变距离，value=偏移量 |
| 4 | HEAL | 治疗，value=回复量 |
| 5 | DELAYED_DAMAGE | 延迟伤害，duration回合后触发 |
| 6 | UNLOCK_SKILL | 永久解锁技能 |
| 7 | CLONE_SHIELD | 鸣人影分身可叠加，每个抵挡一次伤害，聚气时每个额外提供1气 |
| 8 | DISABLE_SKILL | 失去技能，value=回合数 |
| 9 | COUNTER_STANCE | 防反姿态 |
| 10 | TRUE_DAMAGE | 绕过数值盾与圣盾，仍受无敌、分身、招架和单次免疫影响 |
| 11 | LOSE_SKILL | 永久移除指定技能 |
| 12 | FTG_MARK | 飞雷神标记（value=0.5伤害+标记） |
| 13 | FTG_CHARGE | 飞雷神聚气（自身+1标记） |
| 14 | FTG_REMOVE | 飞雷神拔除 |
| 15 | NINE_TAILS | 漂泊九尾（三段延迟攻击） |
| 16 | PIERCE_DAMAGE | 穿透伤害（无视盾/无敌/圣盾） |
| 17 | DEATH_SENTENCE | 断罪死（7次猜拳，赢≥4即死） |
| 18 | PROJECT_SKILL | 投影消耗1气，复制其他存活玩家的一个可选主动技能，按原消耗使用一次 |
| 19 | BINDING_FIELD | 无限剑制锁定距离1以内的敌人，仅复制主动技能。持续施放当轮及之后5轮，下次猜拳必赢，当轮不追加行动 |
| 20 | UNTARGETABLE | 无法选择，value=回合数 |
| 21 | GLORY_TAKEOVER | 荣耀夺取 |
| 22 | UCHIHA_STANCE | 宇智波流招架 |
| 23 | HIANO_KAGEROHI | 日晕舞（旧止水，多段可中断） |
| 24 | SUSANOO_SLASH | 须佐能乎·斩（本回合无敌+延迟2伤） |
| 25 | SUSANOO_SPIRAL | 须佐能乎·螺旋（3段+无敌+封技+解锁九十九） |
| 26 | SUSANOO_NINETY_NINE | 须佐能乎·九十九（4段+无敌） |
| 27 | KOTOAMATSUKAMI | 别天神·夺舍（旧止水限定技） |
| 28 | KNOCKDOWN | 击飞，value=回合数 |
| 29 | BACKTRACK | 天劫·回溯（新止水，全体快照回滚） |
| 30 | HIROARI | 日影舞（新止水，4段2伤跨目标分配） |
| 31 | PHANTOM_BODY | 幻影瞬身（新止水被动，获幻影+闪避） |
| 32 | GIFT_DIAMOND | 送你钻石（黑塔被动：目标血量<50%时对范围1敌人造成1伤） |
| 33 | GENJUTSU | genjutsu（黑塔被动：伤害后目标与大黑塔距离-1） |
| 34 | JIEDU | 解读（大黑塔被动：伤害后标记【解】，【解】玩家与大黑塔距离-1且受伤+1） |
| 35 | OPEN_MIND | 格局打开（大黑塔被动：【解】玩家受伤后大黑塔+1气） |
| 36 | MAGIC | 魔法（大黑塔主动：3气对目标2伤+对全体【解】1伤） |
| 37 | TOWER_BLESSING | 尖塔祝福（塔敌通用被动：开局2气） |
| 38 | BLADE_OF_THE_FALLEN | 破败王者之刃（破败王者锁定技） |
| 39 | HEARTBREAK | 悲痛（破败王者被动） |
| 40 | SAGE_STRENGTH | 仙人之力（仙人鸣人被动） |
| 41 | FROG_KATA | 蛙组手（仙人鸣人主动：2耗必中2真伤） |
| 42 | FURY | 反馈（司马懿被动） |
| 43 | GENIUS | 鬼才（司马懿被动） |
| 44 | STRATEGY | 谋略（司马懿被动：免疫控制） |
| 45 | PERCENT_DAMAGE | 百分比伤害（塔一次性祝福斩魂） |
| 46 | ZEUS_JUDGEMENT | 神大罚（宙斯限定技：HP降至1+麻痹3回合） |
| 47 | ZEUS_SUMMON_MUTANT | 变异军团（宙斯召唤异种） |
| 48 | ZEUS_SUMMON_CLODIA | 变异军团升级（宙斯二阶段召唤克罗狄亚） |
| 49 | NIGHT_CURTAIN | 夜之帷幕（奥伯龙准备阶段被动：夜幕状态） |
| 50 | DREAM_END | 梦之终结（奥伯龙结束阶段：取消夜幕+下次伤害x2） |
| 51 | MIDSUMMER_DREAM | 仲夏夜之梦（奥伯龙：1气3护盾不可叠加） |
| 52 | FAIRY_TALE | 于彼方点缀的梦之童话（奥伯龙5气限定技） |
| 53 | FAIRY_PARADISE | 乐园妖精（卡斯特被动：开局5气） |
| 54 | PILGRIMAGE | 巡礼（卡斯特被动：耗气获圣盾，4次后升级圣剑锻造） |
| 55 | LAKE_BLESSING | 湖之加护（卡斯特结束阶段：目标+1气） |
| 56 | SWORD_FORGE | 圣剑锻造（卡斯特3气：目标无消耗释放技能） |

> **新增效果类型时**：在 `skill_effect.gd` 的 enum 末尾追加，编号自动递增。同步更新 `game_manager.gd` 中所有匹配该枚举的处理逻辑。

---

## 6. 信号驱动架构

GameManager 通过信号驱动界面。`ui/game_ui.gd` 读取玩家状态，联机完整帧与增量由 `ClientStateSync` 先还原再展示。

**信号分类**:
- **通用**: `phase_changed`, `round_resolved`, `action_required`, `skill_applied`, `player_charged`, `player_eliminated`, `game_over`, `player_skipped`, `player_paralyzed`, `player_knocked_down`, `player_shielded`, `distance_changed`, `delayed_damage_triggered`, `clone_destroyed`, `skill_unlocked`, `skill_disabled`
- **钟机制**: `bell_gained`, `counter_stance_entered/triggered/ended`, `end_phase_bell_decision_required/made`
- **迈特凯**: `player_invincible`, `player_burning`, `player_berserker`, `gate_changed`, `eighth_gate_opened`, `skill_lost`, `hp_payment_made`, `burn_damage_triggered`
- **波风水门**: `ftg_marks_changed`, `ftg_mark_applied/removed`, `ftg_swap_triggered`, `ftg_dodge_triggered`, `ftg_intercept_required/made`, `rasengan_counter_required/made`, `nine_tails_*`
- **卫宫**: `project_skill_required/made`, `binding_field_started/ended`, `projected_skill_gained/lost`
- **泉奈**: `glory_unlocked_changed`, `glory_takeover`, `glory_required`, `uchiha_stance_entered`, `uchiha_counter_triggered`
- **止水(须佐)**: `hiano_interrupt_required/made`, `susanoo_*`, `kotoamatsukami_required/made/takeover`, `takeover_reverted`
- **止水(天劫)**: `backtrack_required/made/performed`, `phantom_changed`, `phantom_dodge_triggered/required/made`, `hiroari_used`, `hiroari_targets_required/made`

**信号回调模式**: GameManager 在 `_ready()` 中 `connect` 所有决策信号到对应的 `_on_xxx_made` 处理函数。UI 通过 `submit_xxx()` 方法提交决策。

---

## 7. 角色列表（19 个）

| ID | 角色名 | HP | 定位 | grade | 核心技能 |
|---|---|---|---|---|---|
| naruto | 漩涡鸣人 | 6 | 战士 | - | 螺旋丸·影分身 |
| sasuke | 宇智波佐助 | 6 | 法师 | - | 豪火球·千鸟 |
| sasuke2 | 宇智波佐助（疾风传） | 6 | 刺客 | - | 火遁·豪龙火、千鸟锐枪、麒麟 |
| sakura | 春野樱 | 8 | 坦克 | - | 铁锤、治疗 |
| hashirama | 千手柱间（侠影江湖） | 10 | 坦克/法师 | S | 砸钟·招架·木龙之术 |
| mightgai | 迈特凯（夏日限定） | 16 | 战士 | - | 八门遁甲·昼虎·夜凯·夕象 |
| xiye | 希耶尔 | 6 | 战士/刺客 | - | 代行者·相位滑剑·断头台·断罪死 |
| edohashirama | 千手柱间（秽土转生） | 8 | 战士/法师 | - | 仙人之力·树界降诞·木人之术·真数千手 |
| emiya | 卫宫 | 7 | 射手 | - | 投影·伪·螺旋剑·无限剑制 |
| izuna | 宇智波泉奈 | 6 | 刺客/法师 | - | 火遁·宇智波流·宇智波的荣耀 |
| shisui | 宇智波止水（须佐能） | 6 | 刺客/法师 | - | 日晕舞·须佐链·别天神·夺舍 |
| shisui_new | 宇智波止水（天劫） | 6 | 刺客 | A | 幻影瞬身·日影舞·别天神(回溯) |
| sakura_fy | 春野樱（疾风传） | 8 | 战士/坦克 | - | 怪力·恢复 |
| naruto_fy | 漩涡鸣人（疾风传） | 8 | 法师/刺客 | - | 螺旋丸·螺旋手里剑·影分身 |
| minato | 波风水门（漂泊寻者） | 8 | 刺客 | - | 飞雷神、飞雷神聚、飞雷神拔除、螺旋丸、漂泊九尾 |
| herta | 黑塔 | 6 | 法师 | B | 普攻·送你钻石(被动)·genjutsu(被动) — EffectType 32/33 |
| big_herta | 大黑塔 | 8 | 法师 | A | 普攻·解读(被动)·格局打开(被动)·魔法 — EffectType 34/35/36 |
| oberon | 奥伯龙 | 8 | 法师 | S | 夜之帷幕(被动)·梦之终结·仲夏夜之梦·于彼方点缀的梦之童话 — EffectType 49/50/51/52 |
| caster | 阿尔托莉雅·卡斯特 | 6 | 法师 | S | 乐园妖精(被动)·巡礼(被动)·Around Caliburn·湖之加护·圣剑锻造 — EffectType 53/54/55/56 |

> 慈悲尖塔在 `resources/characters/tower/` 下另有 15 个模板。
> - 司马懿（狂）、漩涡鸣人（仙人模式）、破败王者（怒）— Boss/特殊敌人
> - 医疗兵、影刃、术师、爆破手、狂战士、石像鬼、训练兵、铁盾兵 — 8种小怪
> - 宙斯（幻象）一、二阶段各一份，异种和克罗狄亚各一份。

### 角色注册（唯一数据源 CharacterRegistry）

新增角色只需在 `data/character_registry.gd` 的 `ENTRIES` 追加一条（display 字段 + resource 预载 + `hgw` 兼容标记）：
1. `data/characters.gd` — 旧 API 兼容层，`LIST`/`get_by_id` 自动从 CharacterRegistry 派生（含 res_path），无需手改
2. `scenes/character_select.gd` / `scenes/hgw/hgw_character_select.gd` — 均从 CharacterRegistry 取角色，无需手改
3. `hgw: true` 的角色才会进入圣杯战争选人池（要求主动技仅依赖 DAMAGE/DELAYED_DAMAGE/SHIELD/HEAL/CLONE_SHIELD）

---

## 8. 关键机制设计规则（易错点）

### 8.1 麻痹 vs 击飞（独立机制，不可混用）

| | 麻痹 (paralyze) | 击飞 (knockdown) |
|---|---|---|
| 猜拳 | 自动SKIP，不参与 | 正常猜拳，可获胜获得回合 |
| 行动 | 无回合 | 有回合但强制只能聚气 |
| 技能 | **不可使用任何技能**（含幻影闪避等被动） | 仅强制聚气，技能不受额外限制 |
| 递减 | `_end_round` 中递减 | 施加当轮不递减，之后每个全局回合结束时递减，无须获得行动权 |

> **易错**: 麻痹状态下不可使用任何技能——包括新止水的幻影闪避。所有检查技能可用性的地方都要加 `paralyze_turns > 0` 校验。

麻痹期间无法发动荣耀、飞雷神拦截或螺旋丸反击。跺脚与无限剑制的必赢保留至恢复后的下一次判胜。飞雷神聚只增加标记。

### 8.2 钟机制（仅千手柱间·侠影江湖）

- **钟获取**: 回合结束时，本回合造成过伤害（`dealt_damage_this_round == true`）且有钟机制的角色 +1 钟
- **钟消耗技能**: 砸钟（`bell_cost=1`）和招架（`bell_cost=1`）
- 消耗钟的技能不回钟。结算使用 `bell_cost` 与实际伤害判断。
- **招架**在结束阶段消耗1个钟，触发一次或到自己下次行动开始时解除。首段减伤、回气和反击各一次，免疫同次攻击附带的控制，不受效果排列顺序影响。纯控制不触发也不消耗招架，受控期间不触发防反。

### 8.3 命中与统计

- `DamageHit` 处理招架、盾吸收和首次致死来源。招架伤害减半后向上取整，最高为原伤。无敌挡住直接反击。荣耀独立夺权并封技，目标无敌时保留分身与盾。神大罚是设血，穿透有自身的防御规则。
- `_process_hit_effects` 与 `_on_damage_taken` 按有效命中触发跺脚和格局打开。独立多段逐段结算，同一群攻或主伤与溅射因换位重复覆盖时只命中一次。群攻可波及队友。
- `MatchRecord` 分别写入攻击方与受击方。召唤物没有独立战报行，受击玩家仍计承伤。授盾不直接累计格挡，只有数值盾或圣盾实际吸收才计一次。回复按实际增加的生命记录。

### 8.4 新旧止水区分

| | 新止水（天劫） | 旧止水（须佐能） |
|---|---|---|
| 角色名 | `宇智波止水（天劫）` | `宇智波止水（须佐能）` |
| ID | `shisui_new` | `shisui` |
| 判断依据 | CharacterRegistry 的 shisui_new | CharacterRegistry 的 shisui |
| 别天神 | "别天神"（回溯） | "别天神·夺舍" |
| 核心机制 | 幻影瞬身+日影舞+回溯 | 日晕舞+须佐能乎链+夺舍 |

### 8.5 回溯机制（新止水·别天神）

- **触发时机**: 准备阶段（PREPARATION），新止水回合开始时
- **条件**: 有1气 + 上回合不是自己回合（`_prev_round_winner_id != 自己`）+ 上回合快照存在
- **快照滚动**: `_capture_round_pre_snapshot()` 在每次唯一胜者确定后调用，`_prev_round_pre_snapshot = _last_round_pre_snapshot`（旧快照滚动为"上回合快照"），新快照存入 `_last_round_pre_snapshot`
- `BattleBacktrack.capture/restore` 保存成员、距离和当前离场轮次及原因。恢复 `PlayerState.BACKTRACK_FIELDS` 时包含延迟队列、限定技与夺舍前快照，继续保留历史行为、累计统计和当前控制权。
- 先恢复上轮开始状态，再扣回溯的 1 气。回溯撤销免死金牌、涅槃消耗时，同步按原席位更新跨层记录。跳过回溯不扣气。
- 原版止水在双亡时无法从零血夺舍。夺舍体按新角色重建可用技能与气上限。原身技能冻结至回退，塔内道具和整局限定消耗跟随席位。

### 8.6 幻影瞬身（新止水被动）

- 普攻命中 +1 幻影（至多3）
- 每个幻影使普攻伤害 +0.5（浮点）
- 受击时可消耗 1气 + 1幻影 闪避（完全免疫伤害）
- 闪避可在一回合内多次触发（受资源限制）
- 闪避是可选的（人类弹窗决策，AI自动判断）
- **麻痹时不可闪避**（3处校验：`_check_phantom_dodge_intercept` / `_on_phantom_dodge_made` / `_apply_phantom_dodge`）

### 8.7 无敌机制

- `invincible_turns > 0` 时无视所有伤害和控制
- 递减：`_end_round` 中递减

### 8.8 距离系统（环形座位）

- 玩家按入座顺序围成环形
- 距离 = min(顺时针, 逆时针) + 永久偏移量，最小1
- 技能射程校验：`min_range <= dist <= max_range`
- 死亡玩家从距离系统移除（`remove_player`）
- `modify_distance(from, to, delta)` 修改永久偏移
- `swap_seats(a, b)` 交换座位（飞雷神换位）

---

## 9. 联机架构

| 层 | 文件 | 职责 |
|---|---|---|
| 顶层 | `NetworkManager.gd` | Nakama认证 + ENet连接 |
| 协议 | `NetworkProtocol.gd` | 保留版本 2 的回合摘要，完整帧包含玩家、座次与距离偏移 |
| 服务器 | `NetworkGameHost.gd` | 包装GameManager→RPC广播 |
| 客户端 | `NetworkGameClient.gd` | 接收RPC→映射同名信号 |
| 状态同步 | `ClientStateSync.gd` | 恢复完整帧并逐字段核对，再派发阶段和展示事件 |
| 房间 | `RoomManager.gd` | lobby+game生命周期 |

房间的 `RoomTurns` 维护输入票号与截止时间。服务端的已提交消息只包含席位和票号。原生和网页切换控制模式时保留已提交状态，重复绘制不延长输入时间。

新连接收到席位暂忙时在原 9 秒窗口内重试，过期凭据直接失败。终局重放按尖塔楼层、完整战斗帧、结算顺序发送。增加公开状态时同步更新序列化、还原和 `tests/client_state_sync_test.gd`。

---

## 10. 冬木战棋（HGW 历史模块，仅保留开发与回归资料）

`core/hgw/` 是独立的圣杯战争**双单位战棋**模式，规则权威文档：`.md/冬木战棋玩法设计_v1.0.md`
- **双单位**：每名玩家 = 御主（**固定模板**：4血/移动3/不可攻击，注魔+2·侦察·入教会；**阵亡=整队败北**）+ 从者（按 kit 改编的主力=所选角色）。六边形城镇地图移动作战，攻击需**猜拳攻门**（同手势=擦伤半伤；普攻**免费**2伤，Miss 只浪费行动；技能2-3伤耗魔）
- **角色适配**：`data/grail_war_kits.gd` 唯一数据表，`mode: "grail_war"` 标注 + `diff` 差异说明，原版 .tres 不受影响。P0 六角色（鸣人/佐助/柱间/水门/止水须佐/卡斯特），从者血量下限 7
- **地图系统（2026-09-01）**：`data/hgw_maps.gd` 注册表——**「冬木市」固定地图**（正史FSN布局，`map_generator.gd` 末尾 `_apply_fuyuki()`：未远川 q∈{-2,-1} **南北纵贯偏西**+北/中/南三桥、西岸旧宅区（柳洞寺(-8,2)兼龙脉/卫宫宅/远坂宅）、东岸新都（站前/建筑群/北部港区）、教会(3,2)**东岸南部山丘**（正史位，距台座5格）、台座(0,0)东岸近河、8出生点两岸各4）+「冬木郊野·随机」（旧生成器）。选人界面（hgw模式）底部选战场，`config["map"]` 传入 GM；**地图seed与对局seed分离**（对局RNG=hash("hgw-run-N")，猜拳每局不同）
- **魔力经济**：玩家级共享池，回合开始+2（御主存活），龙脉/教会加成；后手玩家开局+1魔补偿
- **令咒**：3 划公开（必胜之证【第1夜禁用】/急召回还/魔力供给），每夜限 1 划；出局者令咒沉淀教会可被继承
- **胜负闭环**：小圣杯现世（第 clamp(1+人数,3,6) 夜 **或首次出局后提前**）于教会→御主取得（公开标记/移动-1/被命中掉落）→携至中央台座即胜；或歼灭。**携带小圣杯的御主不受教会中立区庇护**（圣杯暴露于神前）；第 10 夜后按 御主hp×2+从者hp×0.5+携杯2 硬性裁定
- **教会中立区**：真停战区——攻方3格内不可发起、区内目标不可被选
- **职阶相性**：五职环（Saber→Caster→Assassin→Berserker→Archer→Saber）克制方命中+1；职阶公开、真名隐藏至首次用技（**己方真名对自己始终可见**）
- **历史入口已下架**　原路径为「冬木战棋」→ character_select（hgw 模式的角色池和战场选择）→ hgw_battle.tscn。见 [H01–H02 归档](prototype/ui_map_prototype.html#H01)。
- **UI（2026-09-01 重设计「冬木夜战」主题）**：`scenes/hgw/hgw_theme.gd` 统一色板/样式工厂（圣杯金×令咒红×夜蓝，全 HGW 界面共用）。`hgw_battle.gd` 分层渲染——BgLayer(夜空渐变/星/月/雾/暗角) + MapSpace(pan/zoom/shake 仅改 transform) ├ TerrainLayer(静态地形+装饰，脏标记) ├ OverlayLayer(龙脉脉冲/教会中立圈/台座光柱/高亮) └ UnitLayer(棋子插值动画/受击闪白)；弹窗居中必须 `reset_size()` 后再 `set_anchors_and_offsets_preset(PRESET_CENTER)`（size 未定时设 preset 会向右下偏移）。引导与指示：开局战术简报（胜利路线/编制/地标图例）、「你的回合」横幅、从者/御主待动指示、目标追踪条（现世倒计时/护送/截杀）、hover 信息卡+攻击预检（含相性/阵地减伤）、右键/Esc 取消、空格结束移动、结算可再来一局
- **AI**（`hgw_ai_controller.gd`）：斩首优先+低血急召（40%血）+斩杀/斩首时必胜令咒+龙脉驻留+增益技能兜底+注魔攒魔；终局：敌方携杯→从者**台座蹲守**，己方携杯→从者贴身护航
- **模拟器**：`res://tests/hgw_sim.tscn` headless AI 全自动对局（`-- --map fuyuki --players 4 --seed 1 --games 10 [--verbose] [--scale 8]`），输出 SIM_RESULT/SIM_SUMMARY JSON（时长/命中率/令咒/结局分布/护送率）。2026-09-01 校准数据（42局）：0死锁，2人局速决(~3.7夜)、4人局护送率50%三结局混合、6人局夜限为主
- **测试**：`res://tests/grail_war_test.tscn`（51 断言：kit/移动/攻门相性/令咒/教会/阵地/小圣杯终局/AI 冒烟）

---

## 11. 测试规范

### 11.1 本地回归

从仓库根目录运行。将环境变量 `GODOT` 设为本机 Godot 4.7.2 可执行文件的路径。运行器还使用 Python 3 和带 WebSocket 的 Node.js。

```powershell
python -B tools/regression.py "$env:GODOT"
```

脚本创建独立工程副本和用户目录，启动仅限本机的房间与网页测试。默认输出在 `.temp/regression/` 的新子目录。用 `--out` 指定新目录，用 `--baseline` 指向一次已通过的输出目录以追加结构化差异检查。

### 11.2 单独复现

```powershell
& $env:GODOT --headless --path . res://tests/reaudit_rules_test.tscn
node tests/browser_events.mjs
python -B -m unittest discover -s tests -p test_deploy_server.py
```

### 11.3 通过条件

Godot 的退出码可能为 0 但日志中有脚本错误。检查标准输出及引擎日志里的 `SCRIPT ERROR`、`ERROR`、失败断言和同步差异，还要校验每个场景的结束标志及模拟局数。以运行器的 `REGRESSION_OK` 和 `summary.json` 中的 `ok` 为准。布局故障注入需要对应的失败原因和非零退出码。


### 11.4 测试编写规范

每个测试套件由两个文件组成：
- `tests/xxx_test.gd` — 测试脚本（extends Node）
- `tests/xxx_test.tscn` — 场景文件

**.tscn 模板**:
```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://tests/xxx_test.gd" id="1_test"]

[node name="XxxTest" type="Node"]
script = ExtResource("1_test")
```

**测试编写关键规则**:

| 规则 | 说明 |
|---|---|
| `is_human=true` | 所有玩家设为人类，避免AI自动行动干扰 |
| `current_gesture` | **字段名是 `current_gesture`，不是 `current_round`** |
| `gm.call("_resolve_round")` | 直接调用 `_resolve_round` 跳过0.5秒延时 |
| `await get_tree().process_frame` | `setup_game` 后必须等一帧，让 `call_deferred` 执行 |
| 能量手动设置 | `_resolve_round` 后手动 `p.energy = N`，不依赖聚气 |
| 钟机制信号 | 有钟机制角色参与时，**必须连接 `end_phase_bell_decision_required` 并自动回复**，否则流程挂起 |
| 弹窗信号 | 新止水闪避/回溯/日影舞、水门拦截等弹窗需连接对应信号并提交决策 |
| `_process_end_phase` | **不要手动调用**，END_PHASE阶段会自动执行。手动调用可能触发招架弹窗导致挂起 |
| 多段伤害 | 日影舞等多段技能需逐段提交目标 |

### 11.5 常用回归入口

`tools/regression.py` 自动发现 `tests/` 顶层的场景。运行结果中的 `scenes` 列表给出本次实际范围。另有独立的终局重连、房间服务、客户端、网页、布局故障和部署检查。

| 文件 | 验证内容 |
|---|---|
| `tests/reaudit_rules_test.gd` | 双亡、夺舍、反击归属、真实换形后的控制、投影、换位、回溯与受击统计 |
| `tests/damage_accounting_test.gd` | 分段伤害、格挡、治疗及设血的统计口径 |
| `tests/tower_run_flow_test.gd` | 16 层推进、选奖冲突、保命祝福回溯和跨层统计 |
| `tests/reconnect_lifecycle_test.gd` | 建房取消、连接重叠、重入和终局回放 |
| `tests/client_state_sync_test.gd` | 无界面还原、逐字段对比、原生与网页镜像 |
| `tests/presentation_state_test.gd`、`tests/browser_events.mjs` | 票号、迟到事件、计时、小数血量和日志筛选 |
| `tests/test_deploy_server.py` | 隔离测试本地校验、上传、服务切换和失败回退 |


### 11.6 常见测试问题排查

| 症状 | 可能原因 | 解决 |
|---|---|---|
| 测试超时（120s无响应） | 流程挂起等待信号 | 检查是否有未连接的弹窗信号（招架/闪避/回溯等） |
| `Invalid assignment of property 'current_round'` | 字段名误用 | 改为 `current_gesture` |
| `--script` 运行挂起 | autoload冲突 | 改用场景运行 `res://tests/xxx.tscn` |
| Nakama认证日志干扰 | 网络模块初始化 | 正常现象，不影响测试结果 |
| 中文乱码 | PowerShell编码 | 不影响断言判断，看 PASS/FAIL 计数即可 |

---

## 12. Git 提交规范

提交前用 `git status --short` 和 `git diff --cached --check` 复核范围与空白错误。按具体文件暂存源代码、资源、测试和文档。个人配置、密钥、缓存、临时证明文件和导出包留在本地。实际分支与提交记录以 Git 为准。

---

## 13. 部署规范

### 13.1 发布检查

`export_presets.cfg` 的 Linux Headless 预设导出 `builds/A-Joke-2.0/server/ajoke.x86_64` 和 `ajoke.pck`。完整打包后用 `python -B tools/verify_game_packages.py` 核对三端资源并生成校验清单。单独使用 `python -B deploy_server.py --check-only` 会校验 Linux 文件、包内容及可用的校验清单，全程离线。

### 13.2 服务更新

提交 Git 不会执行线上更新。部署工具在核对本地文件后才连接主机，要求已验证的 SSH 主机密钥。可交互输入密码或使用 `AJOKE_SSH_PASSWORD`。先上传到独立目录并比对校验值，保留已安装的 `game_server.x86_64` 和 `game_server.pck`，再切换和检查服务状态。更新失败时尝试恢复原文件和服务，首次安装没有旧版本可恢复。

本地辅助代理 `proxy.ps1` 通过 `AJOKE_PROXY_API_KEY` 获取密钥。密钥缺失时启动失败。发现历史凭据时由持有人在服务商处撤销或轮换，避免将值写入脚本、日志或提交。

---

## 13.5 Android 打包（调试版 APK）

当前 Android 预设输出 `builds/A-Joke-2.0/A-Joke-Android.apk`。使用与引擎版本匹配的导出模板及本机 Android SDK、JDK 和调试签名配置。

```powershell
& $env:GODOT --headless --path . --import
& $env:GODOT --headless --path . --export-debug "Android"
```

**三个关键修复（必做）**:
1. **非 Gradle 模式不能设置 min/target SDK**：`export_presets.cfg` 中 `gradle_build/min_sdk` 与 `gradle_build/target_sdk` **必须清空为空字符串**，否则报错 `"Min SDK" can only be overridden when "Use Gradle Build" is enabled`
2. **ETC2 纹理压缩属性路径**：正确路径是 `rendering/textures/vram_compression/import_etc2_astc=true`（旧路径 `rendering/vram_compression/...` 无效），写入 `project.godot` 的 `[rendering]` 段
3. **导出前必须 `--import`**：修改 ETC2 设置后先 `godot --headless --path 项目 --import` 重新导入资源，再 `--export-debug` 才能生效

**日志警告（无害）**: `Could not find version of build tools that matches Target SDK, using 35.0.1` 可忽略。

---

## 14. 高频易错点速查

| 易错点 | 正确做法 |
|---|---|
| 字段名 `current_round` | 正确为 `current_gesture` |
| `--script` 运行测试 | 必须用场景 `res://tests/xxx.tscn` |
| 测试卡死 | 钟机制角色需连接 `end_phase_bell_decision_required` 信号 |
| 砸钟回钟 | 4处伤害标记都加 `if skill.bell_cost <= 0` |
| 麻痹可用技能 | 麻痹状态不可使用任何技能（含被动），所有触发点加 `paralyze_turns > 0` |
| 新旧止水混淆 | 按 CharacterRegistry 的角色 ID 判断，不能根据投影或解锁的技能推断身份 |
| 角色不显示 | `data/character_registry.gd` ENTRIES 追加条目（唯一数据源，自动同步所有选择界面） |
| `setup_game` 后直接测试 | 需 `await get_tree().process_frame` 等 `call_deferred` 执行 |
| 手动调 `_process_end_phase` | 不要手动调用，END_PHASE会自动执行，手动调用可能触发招架弹窗挂起 |
| 回溯扣气顺序 | 扣气在快照恢复**之后**，不会被快照覆盖 |
| 连续回溯离场错误 | 检查 `BattleBacktrack` 的成员与离场记录，以及 `BACKTRACK_FIELDS` 中的延迟队列 |
| Android 非 Gradle 模式设置 min/target SDK | 报错 `"Min SDK" can only be overridden when "Use Gradle Build" is enabled`；将 `export_presets.cfg` 的 `gradle_build/min_sdk`、`gradle_build/target_sdk` 清空为空字符串 |
| ETC2 纹理压缩路径 | 正确路径 `rendering/textures/vram_compression/import_etc2_astc=true`；旧路径 `rendering/vram_compression/...` 无效 |
| 修改 ETC2 后未重新导入 | 必须先 `--import` 再 `--export-debug`，否则 APK 不含新纹理设置 |
| Android 导出模板缺失 | 检查 `editor_data\export_templates\4.7.2.stable\` 是否存在 android_debug.apk/android_release.apk；缺则报 missing template 需下载 |

---

## 15. 新角色开发流程

1. **创建角色资源**: `resources/characters/角色名.tres`（基于 CharacterData）
2. **创建技能资源**: 在角色 .tres 中内联或 `resources/characters/skills/` 下独立 .tres（基于 SkillData + SkillEffect）
3. **注册 CharacterRegistry**: `data/character_registry.gd` ENTRIES 追加条目（唯一数据源，两个选择界面与 Characters.LIST 自动同步；按需标 `hgw: true`）
4. **导入立绘**: 复制到 `resources/characters/portraits/`，用 Godot `--import` 导入并回填 uid
5. **AI 策略**: 如需特殊 AI 逻辑，在 `core/ai_controller.gd` 中添加角色专用策略
6. **GameManager 适配**: 新机制需在 `game_manager.gd` 中添加处理逻辑
7. **网络适配**: 新增 SrvOp/CliOp + Host/Client 信号映射 + 状态同步
8. **专项测试**: 编写 `tests/xxx_test.gd + .tscn`
9. 运行 `tools/regression.py`，额外核对新角色能否通过正式选择和战斗入口。
10. **Git 提交推送**: `git add → commit → push origin main`

---

## 16. 慈悲尖塔模式（Roguelike PvE）

慈悲尖塔支持单人和组队。组队房主选角后可开始，未选角的队友随机分配角色，保留已选角色。

**目录结构**:
```
scenes/tower/
├── tower_manager.gd          # 塔模式主管理器（层推进/存档/重开）
├── tower_gate.gd/.tscn       # 塔门交互（神官·梅塔特隆对话）
├── tower_select.gd/.tscn     # 角色选择
├── tower_battle.gd/.tscn     # 塔内战斗（buff查看按钮+浮窗）
├── tower_reward_ui.gd        # 层间选择
├── tower_rewards.gd          # 奖励资格、抽取和授予
├── tower_buffs.gd            # 祝福注入及消耗状态
├── tower_match_host.gd       # 联机楼层和选奖
├── tower_checkpoint.gd       # 单人存档
├── tower_floor_transition.gd # 层间过渡动画
├── tower_result.gd/.tscn     # 通关/失败结算
└── dialogue_box.gd/.tscn     # 剧情对话（进场/退场/战斗中）

resources/characters/tower/   # 塔模式专属敌人（8种小怪）
├── 司马懿（狂）.tres / 漩涡鸣人（仙人模式）.tres / 破败王者（怒）.tres
├── 医疗兵.tres / 影刃.tres / 术师.tres / 爆破手.tres
├── 狂战士.tres / 石像鬼.tres / 训练兵.tres / 铁盾兵.tres
├── 宙斯（幻象）.tres / 宙斯（幻象·二阶段）.tres / 异种.tres / 克罗狄亚.tres
```

奖励定义以 `TowerRewards.POOL` 为准。`tower_buffs_per_player` 使用原始席位保存队员祝福。每次确认要复核候选与唯一性，冲突重抽沿用原截止时间。选奖定时器只负责唤醒，到达服务端单调时钟截止点才可代选。
单人模式按挑战种子与楼层确定敌人强化，网页和原生读档保持一致。组队使用服务端随机流，重连直接还原权威快照。

**战斗中 buff 查看**（tower_battle.gd）:
- 右下角"✦ 祝福"按钮（有祝福且在战斗阶段时显示）→ 点击弹出浮窗面板
- 面板显示：已获祝福列表（图标+名称+效果）+ "再次点击关闭"提示
- 面板位置：左侧 (204,200,250×270)，避开右侧手势选择区 (774,88)-(946,532)
- 布局规范：**Panel 非容器，子控件必须包 VBoxContainer 才自动排布**（直接 add_child 会全叠 0,0）

**关卡结构**: 16 层关卡，精英层（4/8/12）有对话+Boss；后期小怪 HP+数量双强化

**文案**：神官·梅塔特隆（原创角色，神话锚点=犹太教天书记官）开场白+死亡对话已设计，见长期记忆。

---

## 17. 关于本文件

本文件由 AI Agent（星辰超级智能体 TeleAgent）根据项目源码自动生成和维护，用于跨会话/跨 Agent 传递项目上下文。如需更新，可直接编辑本文件。

更新说明时请与 `project.godot`、`export_presets.cfg`、角色注册表和回归脚本核对。
