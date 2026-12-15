## HGW2Config — 圣杯大逃杀（HGW2）全部可调参数
## 调参只改这个文件；v0 初始值，等 200 局模拟校准后再动。
class_name HGW2Config

# ── 时间刻度：1 轮 = 1 小时 ───
const ROUNDS_PER_DAY := 24
const HOUR_GUARDIAN_SPAWN := 12        # 每日 12:00 刷守护怪
const DAY_ENDGAME_TRIGGER := 10        # 第 10 天兜底开圣杯
const DAY_HARD_CAP := 15               # 硬上限：判和

# ── 终局触发与圣杯 ───
const ENDGAME_ALIVE_TRIGGER := 3       # 存活 ≤3 开圣杯
const GRAIL_HP := 100
const GRAIL_ATTACK_RADIUS := 5         # ≤5 格（曼哈顿）可攻击圣杯
const GRAIL_DOT_RADIUS := 5            # >5 格每轮掉血
const GRAIL_DOT_DAMAGE := 1
const GRAIL_HIT_MP_RESTORE := 2        # 对圣杯造成伤害回魔
const GRAIL_IDLE_ROUNDS := 3           # 连续 3 轮未伤圣杯…
const GRAIL_IDLE_MP_MAX_DRAIN := 1     # …其后每轮扣 1 魔力上限

# ── 守护怪与符咒 ───
const GUARDIAN_HP := 10
const GUARDIAN_TURNS := 12             # 无人击杀则消失（避免堆积）
const TALISMAN_KINDS := ["move", "mana", "health", "range"]
const TALISMAN_DURATION := 24          # 轮（=1天）
const TALISMAN_MOVE_BONUS := 2         # 移动符：MOV+
const TALISMAN_MANA_REGEN := 2         # 魔力符：每轮回复+
const TALISMAN_HEALTH_HEAL := 5        # 生命符：立即回血
const TALISMAN_RANGE_BONUS := 1        # 射程符：射程+

# ── 灵脉 ───
const LEY_FILL_PER_ROUND := 1          # 站在圈内每轮 +1 采集度
const LEY_RADIUS := 2                  # 采集/争夺半径（曼哈顿）
const LEY_REWARD_CHOICES := 3          # 奖励三选一
# 两个可能区域：西岸·幽灵洋馆 / 东岸·教会。同一时间只有一个灵脉存在。
# 每波（第 N 天 1 点生成，提前 24 轮公告）roll 一侧生成，tier 越晚越高；新波开启时旧波作废。
const LEY_WEST_POS := [4, 12]
const LEY_EAST_POS := [17, 12]
const LEY_WAVES := {2: 1, 4: 2, 6: 3, 8: 4}   # 天 -> tier（完成奖励为大量圣晶石）
const LEY_TIER_FILL := {1: 3, 2: 4, 3: 5, 4: 6}
const LEY_ANNOUNCE_AHEAD := 24         # 轮（提前 1 天广播点位）

# ── 击杀 ───
const KILL_HEAL_RATIO := 0.3           # 击杀回复 30% 最大生命（第三方泄压阀）
const CLASS_BUFF_CAP := 2              # 职阶增益上限

# ── 圣晶石与等级（肉鸽式成长：拾取晶石升级，每级三选一） ───
const LOOT_SPAWN_EVERY := 12           # 每 12 轮（半天）刷一波物资（圣晶石）格
const LOOT_PER_WAVE := 3               # 每波 3 个，随机可行走格
const LOOT_INVENTORY_CAP := 2          # 道具背包上限
const QUARTZ_PER_CRATE := 3            # 每个物资格拾取的圣晶石
const QUARTZ_LEY_BASE := 3             # 灵脉完成 = BASE + PER_TIER*tier
const QUARTZ_LEY_PER_TIER := 2
const QUARTZ_LEVEL_BASE_COST := 4      # 升级费用 = BASE + 当前等级（L1→2 花5，L2→3 花6…）
# 升级三选一：各档保证一项——道具 / 属性加成 / 技能强化
const LOOT_POOL := ["decoy", "scan", "mana", "heal"]
const LOOT_NAMES := {"decoy": "替死分身", "scan": "全局扫描", "mana": "魔力涌泉", "heal": "急救针"}
const LOOT_SCAN_ROUNDS := 2            # 全局扫描持续轮数（无视距离与隐身）
const LOOT_MANA_AMOUNT := 5
const LOOT_HEAL_AMOUNT := 5
const STAT_POOL := [
	{"kind": "atk", "v": 1}, {"kind": "hp_max", "v": 2}, {"kind": "mp_max", "v": 2},
	{"kind": "regen", "v": 1}, {"kind": "speed", "v": 1}, {"kind": "mov", "v": 1},
	{"kind": "range", "v": 1},
]
# 杀对应职阶获得的增益（同职阶不叠加，超过上限不再获得）
const CLASS_KILL_BUFFS := {
	"saber": {"kind": "hp_max", "v": 2},
	"lancer": {"kind": "speed", "v": 1},
	"archer": {"kind": "range", "v": 1},
	"rider": {"kind": "mov", "v": 1},
	"caster": {"kind": "mp_max", "v": 2},
	"assassin": {"kind": "speed", "v": 1},
	"berserker": {"kind": "atk", "v": 1},
}

# ── 模拟与验证 ───
const MAX_ROUNDS := DAY_HARD_CAP * ROUNDS_PER_DAY + 1  # 防死循环护栏
