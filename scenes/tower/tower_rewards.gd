## 慈悲尖塔的祝福定义、资格和抽取。调用方持有各自的随机数生成器。
class_name TowerRewards
extends RefCounted

const POOL := [
	# ── 普通祝福（小怪层/精英层均可出）──
	{ "id": "blade_power",  "name": "锋刃之力", "icon": "⚔", "desc": "造成伤害 +1", "value": 1.0, "color": Color("#C83030"), "tier": "normal" },
	{ "id": "charge_bonus", "name": "蓄锐",     "icon": "✦", "desc": "每次聚气额外获得 1 气", "value": 1, "color": Color("#FAC775"), "tier": "normal", "unique": true },
	{ "id": "clone",        "name": "影分身",   "icon": "◆", "desc": "开局获得 1 个影分身", "value": 1, "color": Color("#A060C0"), "tier": "normal", "unique": true },
	{ "id": "swift",        "name": "神速",     "icon": "⚡", "desc": "开局获得 2 点气", "value": 2, "color": Color("#FAC775"), "tier": "normal" },
	{ "id": "protect",      "name": "庇护",     "icon": "❂", "desc": "开局获得 2 点护盾", "value": 2, "color": Color("#C0C0A0"), "tier": "normal" },
	{ "id": "vitality",     "name": "生机",     "icon": "✚", "desc": "生命上限 +1", "value": 1, "color": Color("#60C060"), "tier": "normal" },
	# ── 高级祝福（仅精英层可出）──
	{ "id": "blade_power_2", "name": "锋芒",     "icon": "⚔", "desc": "造成伤害 +2", "value": 2.0, "color": Color("#E04040"), "tier": "elite" },
	{ "id": "shield_wall",  "name": "坚壁",     "icon": "▣", "desc": "受到伤害 -0.5", "value": 0.5, "color": Color("#6080A0"), "tier": "elite", "unique": true },
	{ "id": "regen",        "name": "回生",     "icon": "♥", "desc": "行动开始时回复 1 点生命", "value": 1.0, "color": Color("#60C060"), "tier": "normal", "unique": true },
	{ "id": "regen_2",      "name": "再生",     "icon": "♥", "desc": "行动开始时回复 2 点生命", "value": 2.0, "color": Color("#40A040"), "tier": "elite", "unique": true },
	{ "id": "swift_2",      "name": "疾风",     "icon": "⚡", "desc": "开局获得 5 点气", "value": 5, "color": Color("#FAC775"), "tier": "elite" },
	{ "id": "vitality_2",   "name": "龙血",     "icon": "✚", "desc": "生命上限 +3", "value": 3, "color": Color("#40C060"), "tier": "elite" },
	# ── 趣味性祝福（一次性道具/被动吸血，不可叠加获取）──
	{ "id": "lifesteal",    "name": "嗜血",     "icon": "☘", "desc": "造成伤害时回复 1 点生命", "value": 1.0, "color": Color("#C04060"), "tier": "normal", "unique": true },
	{ "id": "soul_slash",   "name": "斩魂",     "icon": "☠", "desc": "获得一次性技能\n对一名敌人造成 5 点伤害", "value": 5.0, "color": Color("#8040C0"), "tier": "normal", "unique": true },
	{ "id": "spring",       "name": "回春",     "icon": "❀", "desc": "获得一次性技能\n自身回复 5 点生命", "value": 5.0, "color": Color("#40C080"), "tier": "normal", "unique": true },
	{ "id": "protect_2",    "name": "铁壁",     "icon": "❂", "desc": "开局获得 5 点护盾", "value": 5, "color": Color("#90B0C0"), "tier": "elite" },
	# ── 新增：免死金牌（普通层可出，一次性被动，触发后回池）──
	{ "id": "immortal_medal", "name": "免死金牌", "icon": "🛡", "desc": "抵挡一次致命伤害，保留 1 血\n触发后消失，可再次获得", "value": 1.0, "color": Color("#E8C060"), "tier": "normal", "unique": true },
	# ── 新增：破军/霸体/涅槃（高级祝福，仅精英层可出）──
	{ "id": "pojun",       "name": "破军",     "icon": "🔥", "desc": "普攻有 50% 的概率\n造成双倍伤害", "value": 1.0, "color": Color("#E06030"), "tier": "elite", "unique": true },
	{ "id": "bati",        "name": "霸体",     "icon": "⛨", "desc": "免疫麻痹、击飞、封技\n与无法选择效果", "value": 1.0, "color": Color("#6090E0"), "tier": "elite", "unique": true },
	{ "id": "niepan",      "name": "涅槃",     "icon": "♨", "desc": "阵亡时以半血复活\n触发后消失，可再次获得", "value": 1.0, "color": Color("#E06090"), "tier": "elite", "unique": true },
]

static func lookup(id: String, options: Array = POOL) -> Dictionary:
	for reward in options:
		if reward.id == id:
			return reward
	return {}

static func elite_allowed(level: int) -> bool:
	return level > 0 and level < TowerManager.MAX_FLOORS and level % 4 == 0

## 已选定但尚未全队发放的唯一祝福也要排除，未选的手牌不占用名额。
static func collected(per_player: Array, pending: Dictionary = {}) -> Array:
	var ids := []
	for buffs in per_player:
		if buffs is Array:
			for buff in buffs:
				if buff is Dictionary and buff.has("id") and not buff.get("_consumed",false):
					ids.append(buff.id)
	for buff in pending.values():
		if buff.has("id"):
			ids.append(buff.id)
	return ids

static func available(reward: Dictionary, obtained: Array) -> bool:
	return not reward.get("unique",false) or reward.id not in obtained

static func draw(rng: RandomNumberGenerator, count: int, elite: bool, obtained: Array) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for reward in POOL:
		if (elite or reward.tier == "normal") and available(reward,obtained):
			pool.append(reward)
	TowerManager.shuffle_with(pool,rng)
	return pool.slice(0,mini(count,pool.size())).duplicate(true)

static func grant(per_player: Array, seat: int, buff: Dictionary) -> void:
	if buff.is_empty():
		return
	while per_player.size() <= seat:
		per_player.append([])
	if not per_player[seat] is Array:
		per_player[seat] = []
	per_player[seat].append(buff.duplicate(true))

## 第三、四轮的小怪可获得普通强化。抽到零个时也要完成洗牌，保持后续随机流。
static func enemy_rolls(level: int, players: Array[PlayerState], rng: RandomNumberGenerator) -> Array:
	if level < 9 or level % 4 == 0:
		return []
	var normal := POOL.filter(func(b): return b.tier == "normal" and b.id not in ["soul_slash","spring","immortal_medal"])
	var result := []
	for p in players:
		if p.team_id == 2:
			var count := rng.randi_range(0,2)
			var pool := normal.duplicate()
			TowerManager.shuffle_with(pool,rng)
			result.append({"player_id":p.player_id,"buffs":pool.slice(0,count).duplicate(true)})
	return result
