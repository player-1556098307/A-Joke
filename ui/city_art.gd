## 同一套街景图块用于冬木六角地图和方格地图，地形类型始终来自规则层。
class_name CityArt
extends RefCounted

const TILESET = preload("res://assets/sky/city_tiles.png")
const TILES := {".":0,",":2,"T":3,"B":4,"H":5,"M":6,"~":7}
const LANDMARKS := {"柳洞寺":8,"商店街":9,"公园":10,"新都":11,"学園":12,"学园":12,"港区":13,"幽灵洋馆":14,"教会":15,"大桥":4,"球场":1}
const KITS := ["saber","lancer","archer","rider","caster","assassin","berserker","guardian"]

static func region(tile: int) -> Rect2:
	var cell := TILESET.get_size()/4.0
	return Rect2(Vector2(tile%4,tile/4)*cell,cell).grow(-3)

static func hex(canvas: Control, patch: PackedVector2Array, center: Vector2, radius: float, tile: int, tint: Color) -> void:
	var uv := PackedVector2Array()
	var rect := region(tile)
	for point in patch:
		uv.append((rect.get_center()+(point-center)*rect.size/(2*radius))/TILESET.get_size())
	canvas.draw_colored_polygon(patch,tint,uv,TILESET)

static func portrait(kit: String, casting := false) -> AtlasTexture:
	var index := KITS.find(kit)
	return SkillArt._cell(SkillArt.DIR+("grail_skills.png" if casting else "grail_cast.png"),index if index>=0 else 7,4,2)

static func winter(cd: CharacterData, key: String) -> Texture2D:
	var special := ["仙法·连弹","写轮眼","苦无投掷","雷神二段"]
	if key in special:
		return SkillArt._cell(SkillArt.DIR+"winter_skills.png",special.find(key),2,2)
	var aliases := {"豪火球":"豪火球之术","木龙之术":"木龙之术·豪","日晕舞":"宇智波流·日晕舞",
		"须佐能乎":"须佐能乎·斩","别天神":"别天神·夺舍","圣盾巡礼":"巡礼"}
	return SkillArt.named(cd,aliases.get(key,key))
