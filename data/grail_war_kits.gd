class_name GrailWarKits
extends RefCounted

## 冬木战棋 · 角色适配表（唯一数据源）
## ⚠ mode: "grail_war" —— 本表仅冬木战棋模式生效，原版 CharacterData/.tres 与经典模式不受影响。
## diff 字段标注与原版的数值/效果差异。

const CLASSES := ["Saber", "Caster", "Assassin", "Berserker", "Archer"]

# 五职环形相性：key 克制 value（克制方命中伤害 +1）
const CLASS_COUNTER := {
	"Saber": "Caster",
	"Caster": "Assassin",
	"Assassin": "Berserker",
	"Berserker": "Archer",
	"Archer": "Saber",
}

const KITS := [
	{
		"id": "naruto",
		"mode": "grail_war",
		"name": "漩涡鸣人",
		"char_class": "Saber",
		"servant_hp": 7, "move": 4, "range": 1, "mana_start": 2,
		"skills": [
			{"name": "螺旋丸", "cost": 2, "range": 2, "damage": 2, "knockback": 1},
			{"name": "影分身", "cost": 1, "clone": 1},
			{"name": "仙法·连弹", "cost": 3, "range": 1, "damage": 3},
		],
		"diff": "原版螺旋丸延迟伤害改为直接2伤+击退；删除九尾/飞雷神系；HP6→7",
	},
	{
		"id": "sasuke",
		"mode": "grail_war",
		"name": "宇智波佐助",
		"char_class": "Caster",
		"servant_hp": 7, "move": 3, "range": 2, "mana_start": 2,
		"skills": [
			{"name": "豪火球", "cost": 2, "range": 3, "damage": 2},
			{"name": "千鸟", "cost": 1, "range": 1, "damage": 2},
			{"name": "写轮眼", "cost": 1, "reveal": true},
		],
		"diff": "基本沿用原版数值；写轮眼改为侦察（揭示潜行/真名）",
	},
	{
		"id": "hashirama",
		"mode": "grail_war",
		"name": "千手柱间",
		"char_class": "Berserker",
		"servant_hp": 10, "move": 3, "range": 1, "mana_start": 2,
		"skills": [
			{"name": "砸钟", "cost": 2, "range": 1, "damage": 1, "bell": 1},
			{"name": "招架", "cost": 1, "parry": true, "needs_bell": 1},
			{"name": "木龙之术", "cost": 3, "range": 2, "damage": 2, "knockback": 1},
		],
		"diff": "钟获取简化为砸钟命中+1（上限3）；招架=反制下次命中（无效+反1伤，耗1钟）",
	},
	{
		"id": "minato",
		"mode": "grail_war",
		"name": "波风水门",
		"char_class": "Assassin",
		"servant_hp": 7, "move": 5, "range": 1, "mana_start": 2,
		"skills": [
			{"name": "飞雷神", "cost": 1, "teleport": 2},
			{"name": "苦无投掷", "cost": 1, "range": 3, "damage": 1, "mark": true},
			{"name": "雷神二段", "cost": 2, "range": 3, "damage": 2, "bonus_if_marked": 1},
		],
		"diff": "原版ftg标记链/九尾/拦截全部删除，收敛为瞬移+标记加伤体系；HP8→7",
	},
	{
		"id": "shisui",
		"mode": "grail_war",
		"name": "宇智波止水（须佐能乎）",
		"char_class": "Assassin",
		"servant_hp": 7, "move": 4, "range": 1, "mana_start": 2,
		"skills": [
			{"name": "日晕舞", "cost": 1, "range": 1, "damage": 1},
			{"name": "须佐能乎", "cost": 3, "invincible": 1, "empower": 1},
			{"name": "别天神", "cost": 4, "range": 2, "paralyze": 1},
		],
		"diff": "须佐链收敛为无敌1回合+强化下一击；夺舍改为别天神支配（目标单位下回合不可行动）",
	},
	{
		"id": "caster",
		"mode": "grail_war",
		"name": "阿尔托莉雅·卡斯特",
		"char_class": "Caster",
		"servant_hp": 7, "move": 3, "range": 2, "mana_start": 2,
		"passive": {"mana_start_bonus": 3},
		"skills": [
			{"name": "Around Caliburn", "cost": 3, "range": 2, "damage": 2},
			{"name": "圣盾巡礼", "cost": 2, "infinite_shield": true, "limited": 2},
			{"name": "湖之加护", "cost": 1, "heal": 2},
		],
		"diff": "湖之加护由辅助改为自愈2；巡礼改为无限盾（每场2次）；乐园妖精保留为开局+3魔力",
	},
]

static func get_kit(char_id: String) -> Dictionary:
	for kit in KITS:
		if kit.get("id", "") == char_id:
			return kit
	return {}

## 按 CharacterData 资源实例反查 kit（资源同一性匹配）
static func kit_for_character(cd: CharacterData) -> Dictionary:
	if cd == null:
		return {}
	for kit in KITS:
		var c := CharacterRegistry.get_character(kit.get("id", ""))
		if c != null and c == cd:
			return kit
	return {}

static func has_kit(char_id: String) -> bool:
	return not get_kit(char_id).is_empty()

## 冬木战棋可选从者（有适配 kit 的角色）
static func roster() -> Array[CharacterData]:
	var roster: Array[CharacterData] = []
	for kit in KITS:
		var c := CharacterRegistry.get_character(kit.get("id", ""))
		if c != null:
			roster.append(c)
	return roster

## 相性加成：attacker 职阶克制 defender 时 +1
static func affinity_bonus(atk_class: String, def_class: String) -> int:
	return 1 if CLASS_COUNTER.get(atk_class, "") == def_class else 0
