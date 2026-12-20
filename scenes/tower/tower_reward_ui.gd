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

## 保留旧界面与测试的只读查询入口。
const REWARD_POOL := TowerRewards.POOL

## ---- UI 引用 ----
var _hall: TextureRect
var _title_label: Label
var _subtitle_label: Label
var _card_container := HBoxContainer.new()
var _is_active := false
var _offer_id := 0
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
	start_with_choices(_pick_random_rewards(3,allow_elite,obtained_ids))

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
	return TowerRewards.draw(_rng,count,allow_elite,obtained_ids)

func _show_cards(choices: Array[Dictionary]) -> void:
	_offer_id += 1
	for child in _card_container.get_children():
		_card_container.remove_child(child)
		child.queue_free()
	for i in choices.size():
		var data := choices[i]
		var button := BlessingCard.new()
		button.setup(data,illustration(data.id))
		_card_container.add_child(button)
		button.pressed.connect(_on_card_clicked.bind(i,_offer_id))
		button.reveal(i,choices.size())

func _on_card_clicked(index: int, offer_id: int) -> void:
	if offer_id != _offer_id or not _is_active or index < 0 or index >= _current_choices.size():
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
