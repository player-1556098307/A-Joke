## 卡面索引使用技能的原始资源归属，而非列表位置。投影、结界和同名普攻同样适用。
class_name SkillArt
extends RefCounted

const DIR := "res://assets/sky/arts/"
const ICONS := {
	"mightgai":["普攻","聚气","昼虎","分身","夜凯","夕象","双龙戏珠","八门遁甲","登场"],
	"emiya":["普攻","聚气","投影","伪·螺旋剑","无限剑制","结界","防御","特写","登场"],
	"hashirama":["普攻","聚气","砸钟","招架","木龙之术·豪","仙法·木龙覆花海","明神门","特写","登场"],
	"caster":["普攻","聚气","Around Caliburn","湖之加护","圣剑锻造","乐园妖精","巡礼","特写","登场"]
}
# 同行四格依次对应普攻、聚气和两个本角色动作。
const SETS := {
	"naruto":["leaf",0,"螺旋丸","影分身"],
	"sasuke":["leaf",4,"豪火球之术","千鸟"],
	"sakura":["leaf",8,"铁锤","治疗"],
	"sakura_fy":["leaf",12,"怪力","恢复"],
	"sasuke2":["shadow",0,"火遁·豪龙火","千鸟锐枪"],
	"izuna":["shadow",4,"火遁·豪火球","宇智波流"],
	"shisui":["shadow",8,"宇智波流·日晕舞","须佐能乎·斩"],
	"shisui_new":["shadow",12,"幻影瞬身","日影舞"]
}
const GROUPS := {
	"edohashirama":["awakening",0,"普攻","聚气","仙人之力","仙法·树界降诞","木人之术","仙法·真数千手","明神门","仙法·花树界降临","木龙之术"],
	"minato":["twilight",0,"普攻","聚气","飞雷神","飞雷神聚","飞雷神拔除","螺旋丸","漂泊九尾"],
	"xiye":["twilight",8,"普攻","聚气","代行者","相位滑剑","原理血戒·断头台","第七圣典·断罪死"],
}
const TWINS := {
	"naruto_fy":{"普攻":0,"聚气":1,"螺旋丸":2,"螺旋手里剑":3,"影分身":4},
	"herta":{"普攻":5,"聚气":6,"送你砖石":7,"genjutsu":8}
}
# 尚无人物动作稿的角色使用独立的招式特效图，不重复使用角色头像。
const SIGILS := {
	"big_herta":{"普攻":10,"聚气":11,"解读":12,"格局打开":13,"魔法":14},
	"oberon":{"普攻":15,"聚气":16,"梦之终结":17,"仲夏夜之梦":18,"于彼方点缀的梦之童话":19}
}
const FEATURED := {"怪力":0,"日影舞":1,"飞雷神":2,"夜凯":3}
const RELICS := {"夜之帷幕":0,"回溯":3}
const ITEM_CUTS := {"回春":"spring","斩魂":"soul_slash"}
const SPIRE := [
	"神罚","神盾","神大罚","变异军团",
	"地狱魔杀","壳","暗杀","石化皮肤",
	"麻痹术","举盾","重劈","自爆",
	"仙法·超大玉螺旋丸","蛙组手","破败王者之刃","治疗"
]
const BLESSINGS := [
	"blade_power","charge_bonus","clone","swift",
	"protect","vitality","blade_power_2","shield_wall",
	"regen","regen_2","swift_2","vitality_2",
	"lifesteal","soul_slash","spring","protect_2",
	"immortal_medal","pojun","bati","niepan"
]
const AWAKENED := {"麒麟":9,"宇智波的荣耀":10,"须佐能乎·螺旋":11,"须佐能乎·九十九":12,"别天神·夺舍":13,"别天神":14}
const LABELS := {"genjutsu":"幻术","Around Caliburn":"圣盾加护","伪·螺旋剑":"伪·螺旋剑","仙法·木龙覆花海":"木龙覆花海",
	"于彼方点缀的梦之童话":"梦之童话","火遁·豪龙火":"豪龙火","须佐能乎·螺旋":"须佐·螺旋",
	"须佐能乎·九十九":"须佐·九十九","须佐能乎·斩":"须佐·斩","仙法·花树界降临":"花树界降临",
	"仙法·树界降诞":"树界降诞","宇智波流·日晕舞":"日晕舞","火遁·豪火球":"豪火球",
	"第七圣典·断罪死":"断罪死","原理血戒·断头台":"断头台","别天神·夺舍":"别天神"}
static func short_name(skill: SkillData) -> String:
	return LABELS.get(skill.skill_name,skill.skill_name)

static func reach(skill: SkillData, prefix := "") -> String:
	if skill.max_range >= 999: return "全场"
	var distance := str(skill.max_range) if skill.min_range==skill.max_range else "%d–%d" % [skill.min_range,skill.max_range]
	return prefix+distance

static func description(actor: PlayerState, skill: SkillData) -> String:
	var bonus := actor.damage_bonus_basic
	if bonus > 0:
		for effect in skill.effects:
			if effect.effect_type in [SkillEffect.EffectType.DAMAGE, SkillEffect.EffectType.FTG_MARK]:
				var summary := "尖塔增伤 +%s" % str(bonus).trim_suffix(".0")
				if skill.effects.size() == 1:
					summary += "　·　基础伤害 %s → %s" % [str(effect.value).trim_suffix(".0"), str(effect.value + bonus).trim_suffix(".0")]
				return summary + "\n基础效果　" + skill.description
	return skill.description

static func _cell(path: String, index: int, columns: int, rows: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = load(path) as Texture2D
	var cell := texture.atlas.get_size()/Vector2(columns,rows)
	texture.region = Rect2(cell*Vector2(index % columns,index / columns),cell).grow(-3)
	texture.filter_clip = true
	return texture

static func blessing(id: String) -> AtlasTexture:
	var i := BLESSINGS.find(id)
	if i<0: return null
	return _cell(DIR+("cel_%02d.png" % (1+i/4)),i%4,2,2)

static func icon(cd: CharacterData, skill: SkillData = null, awakened := false) -> Texture2D:
	return named(cd,skill.rule_name() if skill else "聚气",awakened,CharacterRegistry.skill_owner(cd,skill))

static func named(cd: CharacterData, key: String, awakened := false, id := "") -> Texture2D:
	if key in SPIRE and CharacterRegistry.tower_id(cd):
		return _cell(DIR+"spire_skills.png",SPIRE.find(key),4,4)
	if id.is_empty():
		id = CharacterRegistry.id_for(cd)
	if awakened and id == "mightgai" and key in ["普攻","聚气","昼虎","分身"]:
		return _cell(DIR+"gate_skills.png",["普攻","聚气","昼虎","分身"].find(key),2,2)
	if key in FEATURED:
		return _cell(DIR+"featured_skills.png",FEATURED[key],2,2)
	if key in ITEM_CUTS:
		return blessing(ITEM_CUTS[key])
	if key in RELICS:
		return _cell(DIR+"relic_skills.png",RELICS[key],2,2)
	if id in TWINS and key in TWINS[id]:
		return _cell(DIR+"twins_skills.png",TWINS[id][key],3,3)
	if id in SIGILS and key in SIGILS[id]:
		return _cell(DIR+"sigil_skills.png",SIGILS[id][key],4,5)
	if key in AWAKENED:
		return _cell(DIR+"awakening_skills.png",AWAKENED[key],4,4)
	if id in GROUPS:
		var row: Array = GROUPS[id]
		var at := row.find(key)
		if at >= 2:
			return _cell(DIR+row[0]+"_skills.png",row[1]+at-2,4,4)
	if id in SETS:
		var set_: Array = SETS[id]
		var sheet: String = DIR+set_[0]+"_skills.png"
		var idx := ["普攻","聚气",set_[2],set_[3]].find(key)
		if idx >= 0 and ResourceLoader.exists(sheet):
			return _cell(sheet,set_[1]+idx,4,4)
	if id in ICONS:
		var index: int = ICONS[id].find(key)
		if index >= 0:
			return _cell(DIR + id + "_skills.png",index,3,3)
	var source := CharacterRegistry.get_character(id)
	return source.portrait if source and source.portrait else cd.portrait

static func thumbnail(parent: Control, texture: Texture2D, side := 48) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size = Vector2.ONE*side
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

## 图集按实际区域换算 UV。保住原画的中心，四角单独切边，避免圆角框露出方形图片。
class Illustration extends Control:
	var texture: Texture2D

	func _draw() -> void:
		SkillArt._draw_frame(self,texture)

static func framed(parent: Control, texture: Texture2D, side := 52) -> Illustration:
	var art := Illustration.new()
	art.texture = texture
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size = Vector2.ONE*side
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(art)
	return art

static func _draw_frame(art: Control, tex: Texture2D) -> void:
	if not tex: return
	var r := Rect2(Vector2.ZERO,art.size).grow(-1.5)
	var crop := Rect2(Vector2.ZERO,tex.get_size())
	if tex is AtlasTexture:
		crop = tex.region
		tex = tex.atlas
	var scale := minf(crop.size.x/r.size.x,crop.size.y/r.size.y)
	var cut := clampf(r.size.x*.16,5,13)
	var outline := StarStyle._cut(r,cut)
	var uv := PackedVector2Array()
	for p in outline:
		uv.append((crop.get_center()+(p-r.get_center())*scale)/tex.get_size())
	art.draw_colored_polygon(outline,Color.WHITE,uv,tex)
	var id := art.get_canvas_item()
	StarStyle._edge(id,outline,Color("#ecc583d9"))
	StarStyle._edge(id,StarStyle._cut(r.grow(-1.4),cut-.8),Color("#09133199"),1.15)
	for p in [r.position,r.end]:
		var step := 1 if p==r.position else -1
		StarStyle._line(id,p+Vector2.RIGHT*cut*step,p+Vector2.DOWN*cut*step,StarStyle.LIGHT,StarStyle.GILT,2.1)
		StarStyle._jewel(id,p+Vector2.ONE*cut*.33*step,2.65,StarStyle.GILT)

static func cost(actor: PlayerState, skill: SkillData) -> String:
	var parts := PackedStringArray()
	if skill.rule_name()=="夜之帷幕": return "准备 · 可选"
	if skill.rule_name()=="梦之终结": return "夜幕结束"
	if skill.is_passive and skill.rule_name() != "双龙戏珠":
		return "被动"
	var hp := ActionRules.hp_cost(actor,skill) if actor else 0
	if skill.energy_cost > hp:
		parts.append("%d气" % (skill.energy_cost-hp))
	if skill.ftg_cost:
		parts.append("%d标记" % skill.ftg_cost)
	if skill.bell_cost:
		parts.append("%d钟" % skill.bell_cost)
	if skill.phantom_cost:
		parts.append("%d幻影" % skill.phantom_cost)
	if hp:
		parts.append("%d血" % hp)
	return " + ".join(parts) if parts.size() else "免费"
