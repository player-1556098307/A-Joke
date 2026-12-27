## 行动卡。对角切边保留特写，消耗放在左上角，中文短名始终可见。
class_name SkillCard
extends Button

signal inspected(card: SkillCard)

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/battle_print.gd")
var court: BattleCourt
var _summary := ""
var art: Texture2D
var caption := ""
var price := ""
var _hover := 0.0
var _limited := false
var _charge := false
var _press_time := -1
var _point := Vector2.ZERO
var held := false

func _ready() -> void:
	text = ""
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(104,105)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	S.clear_button_surface(self)
	visibility_changed.connect(func():
		if is_visible_in_tree():
			_press_time = -1
			held = false
			_hover = 0.0
			queue_redraw())

func set_skill(skill: SkillData, actor: PlayerState, active: bool) -> void:
	art = SkillArt.icon(actor.character,skill,actor.gate_count>=8)
	caption = SkillArt.short_name(skill)
	price = SkillArt.cost(actor,skill)
	disabled = not active
	_limited = skill.is_limited
	var reason := ActionRules.cost_issue(actor,skill)
	if not active and reason.is_empty():
		reason = "没有合法目标"
	_summary = price.replace(" + ","+")
	if _summary.length()<5:
		if ActionRules.targets_all(skill): _summary += " · 全体"
		elif ActionRules.needs_target(skill): _summary += " · "+SkillArt.reach(skill,"距")
	if not active:
		_summary = reason if reason.length()<=6 else "条件未满足"
	accessibility_name = caption+" "+_summary
	tooltip_text = skill.skill_name + "\n" + SkillArt.description(actor,skill) + ("\n" + reason if reason else "")
	queue_redraw()

func set_charge(actor: PlayerState, gain: int) -> void:
	_charge = true
	art = SkillArt.icon(actor.character,null,actor.gate_count>=7)
	tooltip_text = "获得 %d 气" % gain
	caption = "聚气" if actor.gate_count!=7 else "开启八门"
	_summary = "+%d 气"%gain
	accessibility_name = caption+" "+_summary
	if actor.gate_count == 7:
		tooltip_text = "聚气后开启第八门，恢复生命并持续燃烧"
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			held = false
			_press_time = Time.get_ticks_msec()
			_point = event.position
		else:
			_press_time = -1
			if disabled and not held and _point.distance_to(event.position) <= 12:
				inspected.emit(self)
	elif event is InputEventMouseMotion and _point.distance_to(event.position) > 12:
		_press_time = -1

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _press_time >= 0 and Time.get_ticks_msec() - _press_time >= ArenaUnit.HOLD_MS:
		_press_time = -1
		held = true
		inspected.emit(self)
	var goal := 1.0 if is_hovered() and not disabled else 0.0
	if _hover!=goal:
		_hover = move_toward(_hover,goal,delta*8.0)
		queue_redraw()

func _draw() -> void:
	if size.x<2 or not court:return
	var lift := (3.0 if button_pressed else -4.0*_hover) if not SettingsManager.reduced_fx else 0.0
	var width := size.x
	var gold := S.MIST if disabled else Print.accent(court.scene_id)
	var tint := Color("#414652") if disabled else Print.pigment(court.scene_id)
	var dark := Color("#212532") if disabled else Print.plate(court.scene_id)
	draw_set_transform(Vector2(0,lift))
	var bounds := Rect2(1,13,width-2,87)
	var shape := Print.slant(bounds,8)
	draw_colored_polygon(Transform2D(0,Vector2(-2,3))*shape,Print.INK)
	draw_polygon(shape,PackedColorArray([tint,dark,dark,tint]))
	draw_line(Vector2(1,99),Vector2(width-9,99),gold,2)
	var center := Vector2(width*.5+3,34)
	if art:
		draw_set_transform(center+Vector2(0,lift),-.07)
		draw_rect(Rect2(-24,-21,45,45),gold)
		draw_texture_rect(art,Rect2(-22,-23,45,45),false,Color("#8b8e99") if disabled else Color.WHITE)
		draw_set_transform(Vector2(0,lift))
	var tag := Rect2(0,15,31 if _charge else 18,18)
	var key := "空格" if _charge else str(get_index()+1)
	if _charge or get_index()<9:
		draw_colored_polygon(Print.slant(tag,2),gold)
		Print.label(self,key,tag,11,Print.INK,900)
	if _limited:
		var badge := Rect2(width-22,14,21,18)
		draw_colored_polygon(Print.slant(badge,3),Color("#af2142"))
		Print.label(self,"限",badge,12,Print.PAPER)
	Print.label(self,caption,Rect2(7,57,width-16,21),14,S.MIST if disabled else Print.PAPER,900)
	# 狭窄卡底优先保留实际消耗和完整距离，省略分隔点。
	var line:=_summary
	var room:=width-16.
	if S.font(800).get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x>room:
		line=line.replace(" · "," ")
		room=width-12.
	Print.label(self,line,Rect2((width-room)*.5-4.,77,room,20),12,S.RUBY if price.contains("血") and not disabled else gold)
	draw_set_transform(Vector2.ZERO)
