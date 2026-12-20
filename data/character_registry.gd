class_name CharacterRegistry
extends Node

## 角色唯一数据源：经典/联机/慈悲尖塔/圣杯战争全部从此取角色。
## 新增角色只需在 ENTRIES 追加一条：
##   - display 字段（name/sub/hp/role/skills/tags/color/bg_color）供列表 UI 使用
##   - resource 为 CharacterData 资源
##   - hgw 标记该角色是否可用于圣杯战争模式（要求所有主动技仅依赖
##     DAMAGE/DELAYED_DAMAGE/SHIELD/HEAL/CLONE_SHIELD 结算，不依赖经典模式专属机制）

## 名牌只容纳约六个汉字，保留决定技能组的角色版本。
const SHORT_NAMES := {
	"漩涡鸣人（疾风传）":"疾风鸣人","春野樱（疾风传）":"疾风小樱","宇智波佐助（疾风传）":"疾风佐助",
	"千手柱间（秽土转生）":"秽土柱间","宇智波止水（须佐能乎）":"须佐止水","阿尔托莉雅·卡斯特":"卡斯特"
}

static func short_name(cd: CharacterData) -> String:
	return SHORT_NAMES.get(cd.character_name,cd.character_name.get_slice("（",0))

const ENTRIES: Array[Dictionary] = [
	{
		"id": "naruto",
		"name": "漩涡鸣人",
		"sub": "NARUTO",
		"hp": 6,
		"role": "战士",
		"skills": "螺旋丸 · 影分身",
		"tags": ["近战", "机动性强"],
		"color": "#c8860a",
		"bg_color": "#fdf6e8",
		"hgw": true,
		"resource": preload("res://resources/characters/漩涡鸣人.tres"),
	},
	{
		"id": "sasuke",
		"name": "宇智波佐助",
		"sub": "SASUKE",
		"hp": 6,
		"role": "法师",
		"skills": "豪火球 · 千鸟",
		"tags": ["远程", "爆发"],
		"color": "#2a6ab0",
		"bg_color": "#eef4fb",
		"hgw": true,
		"resource": preload("res://resources/characters/宇智波佐助.tres"),
	},
	{
		"id": "sasuke2",
		"name": "宇智波佐助（疾风传）",
		"sub": "SASUKE II",
		"hp": 6,
		"role": "刺客",
		"skills": "火遁 · 铁锤",
		"tags": ["近战", "范围技"],
		"color": "#0f6e56",
		"bg_color": "#edf8f4",
		"hgw": true,
		"resource": preload("res://resources/characters/宇智波佐助（疾风传）.tres"),
	},
	{
		"id": "sakura",
		"name": "春野樱",
		"sub": "SAKURA",
		"hp": 8,
		"role": "坦克",
		"skills": "蓄力拳 · 治疗",
		"tags": ["坦克", "治疗"],
		"color": "#993556",
		"bg_color": "#fbeff4",
		"hgw": true,
		"resource": preload("res://resources/characters/春野樱.tres"),
	},
	{
		"id": "hashirama",
		"name": "千手柱间（侠影江湖）",
		"sub": "HASHIRAMA",
		"hp": 10,
		"role": "坦克/法师",
		"skills": "砸钟 · 招架 · 木龙之术·豪",
		"tags": ["坦克", "法师"],
		"color": "#6B3A2A",
		"bg_color": "#FBF0EB",
		"hgw": false,
		"resource": preload("res://resources/characters/千手柱间.tres"),
	},
	{
		"id": "mightgai",
		"name": "迈特凯（夏日限定）",
		"sub": "MIGHT GAI",
		"hp": 16,
		"role": "战士",
		"skills": "八门遁甲 · 昼虎 · 夜凯 · 夕象 · 分身",
		"tags": ["战士"],
		"color": "#1B7A3D",
		"bg_color": "#EDF8F0",
		"hgw": false,
		"resource": preload("res://resources/characters/迈特凯.tres"),
	},
	{
		"id": "minato",
		"name": "波风水门（漂泊寻者）",
		"sub": "MINATO",
		"hp": 8,
		"role": "刺客",
		"skills": "飞雷神 · 飞雷神聚 · 飞雷神拔除 · 螺旋丸 · 漂泊九尾",
		"tags": ["刺客"],
		"color": "#C8860A",
		"bg_color": "#FDF6E8",
		"hgw": false,
		"resource": preload("res://resources/characters/波风水门.tres"),
	},
	{
		"id": "xiye",
		"name": "希耶尔",
		"sub": "XIYE",
		"hp": 6,
		"role": "战士/刺客",
		"skills": "普攻 · 代行者 · 相位滑剑 · 断头台 · 断罪死",
		"tags": ["战士", "刺客"],
		"color": "#5B2D8E",
		"bg_color": "#F3ECFA",
		"hgw": false,
		"resource": preload("res://resources/characters/希耶尔.tres"),
	},
	{
		"id": "edohashirama",
		"name": "千手柱间（秽土转生）",
		"sub": "EDO HASHIRAMA",
		"hp": 8,
		"role": "战士/法师",
		"skills": "仙人之力 · 树界降诞 · 木人之术 · 真数千手 · 明神门",
		"tags": ["战士", "法师", "秽土转生"],
		"color": "#2A5A3A",
		"bg_color": "#EAF5ED",
		"hgw": false,
		"resource": preload("res://resources/characters/千手柱间（秽土转生）.tres"),
	},
	{
		"id": "emiya",
		"name": "卫宫",
		"sub": "EMIYA",
		"hp": 7,
		"role": "射手",
		"skills": "投影 · 伪·螺旋剑 · 无限剑制",
		"tags": ["射手"],
		"color": "#8B4513",
		"bg_color": "#FDF0E6",
		"hgw": false,
		"resource": preload("res://resources/characters/卫宫.tres"),
	},
	{
		"id": "izuna",
		"name": "宇智波泉奈",
		"sub": "IZUNA",
		"hp": 6,
		"role": "刺客/法师",
		"skills": "火遁·豪火球 · 宇智波流 · 宇智波的荣耀",
		"tags": ["刺客", "法师"],
		"color": "#8B1E3F",
		"bg_color": "#FDF0F3",
		"hgw": false,
		"resource": preload("res://resources/characters/宇智波泉奈.tres"),
	},
	{
		"id": "shisui",
		"name": "宇智波止水（须佐能乎）",
		"sub": "SHISUI",
		"hp": 6,
		"role": "刺客/法师",
		"skills": "日晕舞 · 须佐能乎斩 · 须佐能乎螺旋 · 须佐能乎九十九 · 别天神·夺舍",
		"tags": ["刺客", "法师"],
		"color": "#2E8B57",
		"bg_color": "#EDF8F0",
		"hgw": false,
		"resource": preload("res://resources/characters/宇智波止水（须佐能）.tres"),
	},
	{
		"id": "shisui_new",
		"name": "宇智波止水",
		"sub": "SHISUI NEW",
		"hp": 6,
		"role": "刺客",
		"skills": "幻影瞬身 · 日影舞 · 别天神（回溯）",
		"tags": ["刺客"],
		"color": "#1E5B8B",
		"bg_color": "#EAF3FB",
		"hgw": false,
		"resource": preload("res://resources/characters/宇智波止水（天劫）.tres"),
	},
	{
		"id": "sakura_fy",
		"name": "春野樱（疾风传）",
		"sub": "SAKURA FY",
		"hp": 8,
		"role": "战士/坦克",
		"skills": "怪力 · 恢复",
		"tags": ["战士", "坦克"],
		"color": "#D4537E",
		"bg_color": "#fbeff4",
		"hgw": true,
		"resource": preload("res://resources/characters/春野樱（疾风传）.tres"),
	},
	{
		"id": "naruto_fy",
		"name": "漩涡鸣人（疾风传）",
		"sub": "NARUTO FY",
		"hp": 8,
		"role": "法师/刺客",
		"skills": "螺旋丸 · 螺旋手里剑 · 影分身",
		"tags": ["法师", "刺客"],
		"color": "#c8860a",
		"bg_color": "#fdf6e8",
		"hgw": true,
		"resource": preload("res://resources/characters/漩涡鸣人（疾风传）.tres"),
	},
	{
		"id": "herta",
		"name": "黑塔",
		"sub": "HERTA",
		"hp": 6,
		"role": "法师",
		"skills": "普攻 · 送你砖石 · genjutsu",
		"tags": ["法师"],
		"color": "#8E44AD",
		"bg_color": "#F5EEFA",
		"hgw": true,
		"resource": preload("res://resources/characters/黑塔.tres"),
	},
	{
		"id": "big_herta",
		"name": "大黑塔",
		"sub": "BIG HERTA",
		"hp": 8,
		"role": "法师",
		"skills": "普攻 · 解读 · 格局打开 · 魔法",
		"tags": ["法师"],
		"color": "#B03A2E",
		"bg_color": "#FDF1F0",
		"hgw": true,
		"resource": preload("res://resources/characters/大黑塔.tres"),
	},
	{
		"id": "oberon",
		"name": "奥伯龙",
		"sub": "OBERON",
		"hp": 8,
		"role": "法师",
		"skills": "夜之帷幕 · 梦之终结 · 仲夏夜之梦 · 于彼方点缀的梦之童话",
		"tags": ["法师"],
		"color": "#2E4057",
		"bg_color": "#ECEFF1",
		"hgw": true,
		"resource": preload("res://resources/characters/奥伯龙.tres"),
	},
	{
		"id": "caster",
		"name": "阿尔托莉雅·卡斯特",
		"sub": "CASTER",
		"hp": 6,
		"role": "法师",
		"skills": "乐园妖精 · 巡礼 · Around Caliburn · 湖之加护 · 圣剑锻造",
		"tags": ["法师"],
		"color": "#534AB7",
		"bg_color": "#EEEDFE",
		"hgw": true,
		"resource": preload("res://resources/characters/阿尔托莉雅·卡斯特.tres"),
	},
]

static var _augmented: Array[Dictionary] = []

## 返回 ENTRIES 并派生 res_path（兼容旧 Characters.LIST 消费方的字符串加载方式）
static func list() -> Array[Dictionary]:
	if _augmented.is_empty():
		for entry in ENTRIES:
			var e := entry.duplicate()
			var res := e.get("resource", null) as CharacterData
			e["res_path"] = res.resource_path if res != null else ""
			_augmented.append(e)
	return _augmented

static func get_entry(char_id: String) -> Dictionary:
	for entry in list():
		if entry.get("id", "") == char_id:
			return entry
	return {}

static func get_character(char_id: String) -> CharacterData:
	var entry: Dictionary = get_entry(char_id)
	return entry.get("resource", null)

static func id_for(cd: CharacterData) -> String:
	if cd == null:
		return ""
	var path := cd.source_path()
	for entry in list():
		if entry.resource == cd or entry.res_path == path:
			return entry.id
	return ""

## 塔内强化副本沿用模板文件的标识，不进入可选角色的 ID 空间。
const TOWER_DIR := "res://resources/characters/tower/"

static func tower_id(cd: CharacterData) -> String:
	var path := cd.source_path() if cd else ""
	return path.get_file().get_basename() if path.begins_with(TOWER_DIR) else ""

const EXTRA_OWNERS := {"夜凯":"mightgai","夕象":"mightgai","双龙戏珠":"mightgai",
	"仙法·花树界降临":"edohashirama","木龙之术":"edohashirama","麒麟":"sasuke2",
	"须佐能乎·螺旋":"shisui","须佐能乎·九十九":"shisui","飞雷神拔除":"minato"}

static func skill_owner(cd: CharacterData, skill: SkillData) -> String:
	if skill:
		var source := skill.template()
		if source in cd.skills:
			return id_for(cd)
		for entry in ENTRIES:
			if source in entry.resource.skills:
				return entry.id
		if source.skill_name in EXTRA_OWNERS:
			return EXTRA_OWNERS[source.skill_name]
	return id_for(cd)

static func get_character_by_path(resource_path: String) -> CharacterData:
	for entry in ENTRIES:
		var character := entry.get("resource", null) as CharacterData
		if character != null and character.resource_path == resource_path:
			return character
	# 战报也包含尖塔敌人，只允许该模板目录下的直接资源。
	if resource_path == TOWER_DIR + resource_path.get_file() and resource_path.ends_with(".tres") and ResourceLoader.exists(resource_path):
		return load(resource_path) as CharacterData
	return null

## 圣杯战争可用角色（主动技仅依赖 HGW 支持的效果类型）
static func hgw_roster() -> Array[CharacterData]:
	var roster: Array[CharacterData] = []
	for entry in ENTRIES:
		if entry.get("hgw", false):
			roster.append(entry.get("resource", null) as CharacterData)
	return roster
