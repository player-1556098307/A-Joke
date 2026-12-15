## HGW2Kits — 圣杯大逃杀七职阶 v0 定义
## 属性：hp / atk / range(=视野半径，曼哈顿距离) / mov / speed(出手顺序) / mp / mp_regen
## 技能效果字段：cost 必填；damage_bonus/range_bonus(强化普攻)、damage+aoe(范围)、stealth(隐身)
## 平衡锚点（tests A 组断言）：近战威胁圈 mov+range ≥ 远程射程（风筝红线）
class_name HGW2Kits

const KITS := [
	{
		"id": "saber", "name": "剑士",
		"hp": 14, "atk": 3, "range": 1, "mov": 3, "speed": 5, "mp": 8, "mp_regen": 2,
		"skill": {"id": "mana_burst", "name": "魔力放出", "cost": 3, "damage_bonus": 3},
	},
	{
		"id": "lancer", "name": "枪兵",
		"hp": 12, "atk": 3, "range": 1, "mov": 4, "speed": 8, "mp": 8, "mp_regen": 2,
		"skill": {"id": "thrust", "name": "贯穿突刺", "cost": 2, "damage_bonus": 2, "range_bonus": 1},
	},
	{
		"id": "archer", "name": "弓兵",
		"hp": 9, "atk": 3, "range": 3, "mov": 3, "speed": 5, "mp": 10, "mp_regen": 2,
		"skill": {"id": "snipe", "name": "狙撃", "cost": 4, "damage_bonus": 3, "range_bonus": 1},
	},
	{
		"id": "rider", "name": "骑兵",
		"hp": 11, "atk": 3, "range": 1, "mov": 5, "speed": 6, "mp": 8, "mp_regen": 2,
		"skill": {"id": "charge", "name": "突袭冲锋", "cost": 3, "damage_bonus": 2, "range_bonus": 1},
	},
	{
		"id": "caster", "name": "魔术师",
		"hp": 10, "atk": 2, "range": 3, "mov": 3, "speed": 4, "mp": 14, "mp_regen": 3,
		"skill": {"id": "barrage", "name": "广域弹幕", "cost": 5, "aoe": true, "damage": 2},
	},
	{
		"id": "assassin", "name": "暗匿者",
		"hp": 10, "atk": 3, "range": 1, "mov": 4, "speed": 7, "mp": 8, "mp_regen": 2,
		"skill": {"id": "stealth", "name": "气配遮断", "cost": 2, "stealth": true},
	},
	{
		"id": "berserker", "name": "狂战士",
		"hp": 16, "atk": 4, "range": 1, "mov": 3, "speed": 4, "mp": 4, "mp_regen": 1,
		"skill": {"id": "rage", "name": "怒涛连击", "cost": 2, "damage_bonus": 4},
	},
]


static func all_ids() -> Array:
	return KITS.map(func(k): return k["id"])


static func get_kit(id: String) -> Dictionary:
	for k in KITS:
		if k["id"] == id:
			return k
	push_error("HGW2Kits: 未知职阶 %s" % id)
	return {}


static func get_skill(kit: Dictionary) -> Dictionary:
	return kit.get("skill", {})
