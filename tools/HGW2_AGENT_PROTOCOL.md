# HGW2 外部 Agent 协议（v1）

外部进程 agent 通过 **stdio 上的 JSON-lines** 与游戏进程（Godot headless 模拟器或 UI 对局）通信。
任何能读 stdin / 写 stdout 的程序（Python、Node、Go…）都可以作为一个从者 agent 参战。

## 拉起方式

Godot 侧用 `HGW2ExternalAgent` 拉起子进程：

```gdscript
var a := HGW2ExternalAgent.new("python", ["-u", "tools/hgw2_llm_agent.py"], "llm-1")
a.start()
# 对局循环里轮到该玩家时：
var act := a.choose_action(game, pid)
a.stop()
```

注意：Windows 下必须 `python -u`（关掉 stdout 缓冲），并保证每行响应后 `flush()`。

## 请求（游戏 → agent，一行 JSON）

```json
{
  "type": "decide",
  "you": 3,
  "snapshot": { ...该玩家视角的完整快照... },
  "legal": { "moves": [[x,y],...], "attacks": [{"player":1},...], "skill": {...}, "skill_targets": [...], "ley_pick": false }
}
```

- `snapshot` 是**唯一观测入口**，已按视野规则过滤（地图物件全亮，敌方从者仅己方射程内可见、隐身不可见）。
- `legal.moves`：本轮可移动的格子（不含原地）。注意攻击目标清单基于**当前位置**枚举，若你先移动再攻击，引擎会在 `apply_action` 里按移动后的位置复核合法性——非法行动会被记为 `illegal_*` 事件并按待机处理，不会崩局。

## 响应（agent → 游戏，一行 JSON）

```json
{ "action": { "move_to": [8, 6], "ley_pick": 0, "action": { "type": "attack", "target": { "grail": true } } } }
```

| 字段 | 类型 | 说明 |
|---|---|---|
| `move_to` | `[x,y]` 或缺省 | 必须取自 `legal.moves`；缺省=原地 |
| `level_pick` | `0..2` 或缺省 | 仅当快照 `you.pending_level` 非空时有效：升级三选一（道具/属性/技能强化各一档，见 `options[].cat`） |
| `action.type` | `attack` / `skill` / `item` / 缺省 | 缺省=待机 |
| `action.target` | 见下 | `{"player":pid}` / `{"guardian":id}` / `{"grail":true}` / `{"cell":[x,y]}`（仅 AoE 技能） |
| `action.item` | String | 仅 type=item：`"scan"` / `"mana"` / `"heal"`（`"decoy"` 为被动不可主动使用） |

## 快照（snapshot）结构速览

```
round / day / hour / over
alive_pids / deaths[{pid,round}]
grail{open,hp,pos}
you{pid,kit,pos,hp,hp_max,mp,mp_max,atk,range,mov,speed,regen,buffs,talisman,stealth,kills,pending_ley{options}}
enemies[{pid,kit,pos,hp,hp_max,buffs}]        # 仅视野内（你开全局扫描时=全部存活敌人，含隐身）
guardians[{id,pos,hp}]
crates[{id,pos}]                               # 物资点全图可见；标记消失=有人拾取（事件不含是谁/拿了什么）
you.items[String]                              # 背包：decoy 替死分身(被动免死) / scan 全局扫描 / mana / heal
leylines[{id,pos,tier,active,depleted,zone,my_progress,fill_need,contested}]
announcements[{round,text}]
recent_events[...]                              # 最近8条公共事件
turn_order[pid...]
```

## 规则速记（agent 作者需要知道的）

- 每轮按速度序行动，速度平手每轮掷骰重排；1 轮 = 1 小时，第 10 天兜底开圣杯。
- 射程 = 视野（曼哈顿距离，四方向移动）。
- 击杀敌人：获得其职阶增益（上限2、同职阶不叠加）并回血 30% 最大生命。
- 守护怪：每日 12:00 学園/新都刷新，10 血，最后一击得限时符（移动/魔力/生命/射程）。
- 灵脉：每波（第 2/4/6/8 天）roll 东西两侧之一生成，同一时间全场只有一个，提前 1 天公告；站圈内每轮+1 个人进度，满且圈内无他人即成功三选一。
- 物资：每半天（12 轮）随机刷 3 个，站上去回合结束自动拾取（背包上限 2）；扫描无视距离与隐身 2 轮，替死分身受致命伤自动挡下一次（留 1 血）。
- 终局：圣杯 100 血居中（未远川大桥）；≤5 格可攻击、>5 格每轮掉血；3 轮未伤圣杯每轮扣 1 魔力上限；打圣杯回魔 2；**最后一击获胜**。

## 参考实现

- `tools/hgw2_random_agent.py` — 随机 agent（协议最小示例，也是桥的连通性测试）
- `tools/hgw2_llm_agent.py` — 智谱 glm-4-flash 驱动的 LLM agent（含快照压缩、输出净化、失败兜底）
- `tests/hgw2_bridge_test.tscn` — 混合对局（5 bot + 2 外部随机 agent）桥通验证
