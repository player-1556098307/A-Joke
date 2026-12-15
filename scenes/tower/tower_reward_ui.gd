## TowerRewardUI — 慈悲尖塔层间奖励选择界面
## 单人和联机共用祝福图集，已发出的选择不会因换层重复结算。
## 用法：add_child(TowerRewardUI.new()) → start() → 连接 reward_selected 信号
## 信号参数：reward_selected(buff: Dictionary)，buff 含 id/name/desc/value
class_name TowerRewardUI
extends Control

signal reward_selected(buff: Dictionary)
signal reward_closed

const S = preload("res://ui/sky_theme.gd")

static func illustration(id: String) -> AtlasTexture:
	return SkillArt.blessing(id)

## ---- 奖励池定义 ----
## tier: "normal"=小怪层可出；"elite"=仅精英层可出
const REWARD_POOL := [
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

## ---- UI 引用 ----
var _hall: TextureRect
var _title_label: Label
var _subtitle_label: Label
var _card_container := HBoxContainer.new()
var _is_active := false
var _current_choices: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_hall = S.backdrop(self,"res://assets/sky/interface/cel_chamber.png")
	_title_label = S.label(self,"选择祝福",32,S.GOLD,800,HORIZONTAL_ALIGNMENT_CENTER)
	_subtitle_label = S.label(self,"",16,S.IVORY,600,HORIZONTAL_ALIGNMENT_CENTER)
	for item in [_title_label,_subtitle_label]:
		item.add_theme_color_override("font_outline_color",S.NIGHT)
		item.add_theme_constant_override("outline_size",6)
	add_child(_card_container)
	_card_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_container.add_theme_constant_override("separation",20)
	resized.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	var r := S.safe_area(size).grow(-16)
	# 较矮的屏幕上抬拱顶，给标题上边缘留白。
	_hall.offset_top = clampf((size.y-640)*.42,-50,0)
	var center := r.get_center()+Vector2(0,33)
	var h := clampf(r.size.y-154,284,374)
	S.place(_title_label,r.position.x,center.y-h/2-82,r.size.x,44)
	S.place(_subtitle_label,r.position.x,center.y-h/2-35,r.size.x,33)
	S.place(_card_container,center.x-392,center.y-h/2+11,784,h+12)

## 启动奖励选择：随机 3 种不重复奖励
## allow_elite：true=允许高级祝福（精英层通关后），false=仅普通祝福
## obtained_ids：已获取的奖励 id 列表（unique 奖励已获取后不再出现）
func start(allow_elite: bool = false, obtained_ids: Array = []) -> void:
	_current_choices = _pick_random_rewards(3, allow_elite, obtained_ids)
	_show_cards(_current_choices)
	_is_active = true
	visible = true

## 指定奖励选择（测试用）
func start_with_choices(choices: Array[Dictionary]) -> void:
	_current_choices = choices
	_show_cards(_current_choices)
	_is_active = true
	visible = true

## 随机抽取 n 个不重复奖励
## allow_elite=false：仅从 normal 池抽取；true：从 normal+elite 全池抽取
## obtained_ids：已获取的奖励 id 列表。unique 奖励已获取后不再出现
func _pick_random_rewards(count: int, allow_elite: bool = false, obtained_ids: Array = []) -> Array[Dictionary]:
	var pool: Array = []
	for reward in REWARD_POOL:
		if allow_elite or reward.get("tier", "normal") == "normal":
			# unique 奖励已获取过 → 跳过
			if reward.get("unique", false) and reward.get("id", "") in obtained_ids:
				continue
			pool.append(reward)
	TowerManager.shuffle_with(pool,_rng)
	var result: Array[Dictionary] = []
	for i in range(min(count, pool.size())):
		result.append(pool[i].duplicate(true))
	return result

func _show_cards(choices: Array[Dictionary]) -> void:
	for child in _card_container.get_children():
		_card_container.remove_child(child)
		child.queue_free()
	for i in choices.size():
		var data := choices[i]
		var button := BlessingCard.new()
		button.setup(data,illustration(data.id))
		_card_container.add_child(button)
		button.pressed.connect(_on_card_clicked.bind(i))
		button.reveal(i,choices.size())

func _on_card_clicked(index: int) -> void:
	if not _is_active or index < 0 or index >= _current_choices.size():
		return
	_is_active = false
	hide()
	reward_selected.emit(_current_choices[index].duplicate(true))

## 获取全部奖励池（测试用）
func get_reward_pool() -> Array:
	return REWARD_POOL.duplicate(true)

## 设置副标题文本（用于显示当前选祝福的角色名）
func set_subtitle(text: String) -> void:
	if _subtitle_label != null:
		_subtitle_label.text = text

## 关闭界面（不选择）
func close() -> void:
	_is_active = false
	visible = false
	reward_closed.emit()
