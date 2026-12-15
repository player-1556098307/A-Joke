## HGWMaps — 冬木战棋地图注册表（固定地图 + 随机）
## 固定地图：地形由固定 seed 的生成肌理 + 手作地标/河桥/出生点覆盖，每局完全一致。
class_name HGWMaps
extends RefCounted

const MAPS: Array[Dictionary] = [
	{
		"id": "fuyuki",
		"name": "冬木市",
		"desc": "正史布局：未远川斜穿市区，三桥咽喉。教会在西北高地，柳洞寺雄踞东北（最强龙脉），远坂宅与卫宫宅分列西陲南境，大圣杯台座居于城中。",
		"fixed": true,
		"radius": 10,
		"seed": 20260901,
	},
	{
		"id": "random",
		"name": "冬木郊野 · 随机",
		"desc": "程序生成的城镇郊野，每局地形不同。适合熟悉规则后的变化对局。",
		"fixed": false,
	},
]

static func by_id(id: String) -> Dictionary:
	for m in MAPS:
		if m.get("id", "") == id:
			return m
	return {}

static func default_map() -> String:
	return "fuyuki"
