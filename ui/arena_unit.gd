## 每个座位的显示与点按区域。只读取 PlayerState，动作不会改动结算。
class_name ArenaUnit
extends Control

signal activated(pid: int)
signal inspect(pid: int)
signal hovered(pid: int, inside: bool)

const S = preload("res://ui/sky_theme.gd")
const HOLD_MS := 380
const ACTOR_TOP := 31.0
var actor := SkyActor.new()
var player: PlayerState
var self_id := -1
var label: Label
var hp: Label
var energy: Label
var state: Label
var marks: Label
var status_box := Rect2()
var intent: Label
var focus := false
var selection := false
var valid := false
var ally := false
var distance := 0
var _pressed := -1
var _inside := false
var _press_pos := Vector2.ZERO
var _highlight_time := 0.0
var _pose_tween: Tween
var _death_tween: Tween
var _faded := false

func setup(p: PlayerState, local_id: int) -> void:
	player = p
	self_id = local_id
	name = "Player_%d" % p.player_id
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	add_child(actor)
	actor.idle_offset = p.player_id*0.479
	actor.setup(p.character)
	label = S.label(self,"",12,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	label.name = "NameLabel"
	hp = S.label(self,"",10,S.IVORY,600,HORIZONTAL_ALIGNMENT_CENTER)
	hp.name = "HpText"
	energy = S.label(self,"",11,S.INK,700,HORIZONTAL_ALIGNMENT_CENTER)
	state = S.label(self,"",11,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	state.add_theme_stylebox_override("normal",S.flat(Color("#0a1734f2"),Color.TRANSPARENT,0,4))
	state.add_theme_color_override("font_outline_color",S.NIGHT)
	state.add_theme_constant_override("outline_size",3)
	marks = S.label(self,"",12,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	marks.add_theme_stylebox_override("normal",S.flat(Color("#101a2ef5"),Color("#d89f48"),1,5))
	intent = S.label(self,"",10,S.IVORY,600,HORIZONTAL_ALIGNMENT_CENTER)
	intent.add_theme_stylebox_override("normal",S.flat(Color("#0b182ee8"),Color.TRANSPARENT,0,8))
	intent.hide()
	state.hide()
	for widget in [label,energy,hp]:
		widget.add_theme_color_override("font_outline_color",S.NIGHT)
		widget.add_theme_constant_override("outline_size",4)
	energy.add_theme_color_override("font_color", S.GOLD)
	mouse_entered.connect(func():
		_inside = true
		hovered.emit(player.player_id,true)
		queue_redraw())
	mouse_exited.connect(func():
		_inside = false
		_pressed = -1
		hovered.emit(player.player_id,false)
		queue_redraw())
	resized.connect(_arrange)
	refresh()

func _arrange() -> void:
	var w := size.x
	var h := size.y
	pivot_offset = Vector2(w*0.5,h-20)
	S.place(label,-5,-3,w+10,19)
	label.add_theme_font_size_override("font_size",13 if w>=110 else 12)
	S.place(hp,1,14,w-23,14)
	S.place(energy,w-24,11,29,20)
	S.place(actor,0,ACTOR_TOP,w,h-ACTOR_TOP)
	_place_state()
	S.place(intent,0,30,33,16)

func _place_state() -> void:
	var w := clampf(S.font(700).get_string_size(state.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+12,34,83)
	S.place(state,size.x-w*.64, size.y-21, w,18)
	status_box = state.get_rect() if state.visible and not selection else Rect2()
	if marks.visible:
		var width := S.font(700).get_string_size(marks.text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+16
		S.place(marks,(size.x-width)*.5,size.y-(43 if state.visible else 23),width,21)

func _has_point(point: Vector2) -> bool:
	if not player or not player.is_alive: return false
	if status_box.has_point(point): return true
	var offset := point-Vector2(size.x*.5,size.y-3)
	if absf(offset.x)<=size.x*.54 and offset.y>=-size.x*.12 and offset.y<=10: return true
	return Rect2(Vector2.ZERO,size).has_point(point)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = Time.get_ticks_msec()
			_press_pos = event.position
		elif _pressed >= 0:
			_pressed = -1
			if _press_pos.distance_to(event.position) <= 14:
				if status_box.has_point(event.position) or (marks.visible and marks.get_rect().has_point(event.position)):
					inspect.emit(player.player_id)
				else:
					activated.emit(player.player_id)
		accept_event()
	elif event is InputEventMouseMotion and _pressed >= 0 and _press_pos.distance_to(event.position) > 14:
		_pressed = -1

func _process(delta: float) -> void:
	if _pressed >= 0 and Time.get_ticks_msec() - _pressed >= HOLD_MS:
		_pressed = -1
		inspect.emit(player.player_id)
	if focus or (selection and valid) or intent.visible or actor.identity == "mightgai_gate":
		var tick := int(_highlight_time * 24)
		_highlight_time += delta
		if tick != int(_highlight_time * 24):
			queue_redraw()

func _draw() -> void:
	if not player or size.x < 10:
		return
	var w := size.x
	var h := size.y
	var me := player.player_id == self_id
	var ink := S.JADE if me or ally else S.RUBY
	if selection and valid:
		ink = S.GOLD
	elif focus:
		ink = Color("#ffca55")
	var highlighted := focus or (selection and valid) or _inside
	var ground := Vector2(w/2,h-2)
	draw_set_transform(ground,0,Vector2(1,.2))
	draw_circle(Vector2.ZERO,w*.32,Color("#080f262d"),true,-1,true)
	draw_circle(Vector2.ZERO,w*.239,Color("#0d103a58"),true,-1,true)
	if selection and valid:
		draw_arc(Vector2.ZERO,w*.37,0.12,PI-.12,30,Color("#ffbd4a"),5,true)
		draw_arc(Vector2.ZERO,w*.375,.16,PI-.16,30,Color("#fffcdb"),2,true)
	draw_set_transform(Vector2.ZERO)
	if highlighted:
		var pulse := 0.0 if SettingsManager.reduced_fx else sin(_highlight_time*5)*2
		for side in [-1,1]:
			var tip := ground+Vector2(side*(w*.345+pulse),-7)
			var line := PackedVector2Array([tip+Vector2(side*10,-8),tip,tip+Vector2(side*10,5)])
			draw_polyline(line,S.NIGHT,5,true)
			draw_polyline(line,ink,2.4,true)
	if actor.identity == "mightgai_gate" and not SettingsManager.reduced_fx:
		for i in 19:
			var t := fmod(_highlight_time*0.84+i*0.176,1.0)
			var p := ground+Vector2(sin(i*7.4+t)*w*0.34,-t*(h-39))
			var drift := sin(_highlight_time*3+i)*5
			var pts := PackedVector2Array([p+Vector2(-6,5),p+Vector2(drift,-12),p+Vector2(-drift,-30),p+Vector2(5+drift,-11),p+Vector2(5,5)])
			draw_colored_polygon(pts,Color(1,0.09,0.03,sin(t*PI)*0.52))
			draw_line(p,p+Vector2(drift,-12),Color(1,0.68,0.23,sin(PI*t)),1.4,true)
	var bar := StarStyle._cut(Rect2(w*.06,-2,w*.88,18),4)
	draw_colored_polygon(bar,Color("#061632a6"))
	var percent := clampf(player.hp / maxf(player.get_max_hp(),1),0,1)
	var life := S.JADE if me or ally else Color("#ff8065")
	if percent < 0.26: life = Color("#f34342")
	var left := w*0.05
	var right := w-25
	var hull := PackedVector2Array([Vector2(left-3,27),Vector2(left+2,14),Vector2(right+5,14),Vector2(right,27)])
	draw_colored_polygon(hull,Color("#131d32ed"))
	var limit := left+(right-left)*percent
	if limit > left:
		draw_colored_polygon(PackedVector2Array([Vector2(left,26),Vector2(left+3,15),Vector2(limit+3,15),Vector2(limit,26)]),life)
	draw_circle(Vector2(w-10,20),11,S.NIGHT,true,-1,true)
	draw_circle(Vector2(w-10,20),10,S.GOLD,false,1.3,true)
	if intent.visible and intent.text == "":
		for i in 3:
			var pos := Vector2(5+i*5,38+sin(_highlight_time*6-i)*1.6)
			draw_circle(pos,2.3,S.NIGHT)
			draw_circle(pos,1.4,Color.WHITE)
	if highlighted:
		var x := w*0.5
		draw_colored_polygon(PackedVector2Array([Vector2(x-7,-11),Vector2(x+7,-11),Vector2(x,-3)]),ink)

func refresh() -> void:
	var me := GameManager.get_player(self_id)
	ally = me != null and me.team_id != 0 and me.team_id == player.team_id
	if self_id >= 0:
		distance = GameManager.get_distance(self_id, player.player_id)
	var short_name := CharacterRegistry.short_name(player.character)
	var prefix := "我 · " if player.player_id == self_id else ""
	label.text = prefix + short_name
	label.add_theme_color_override("font_color",S.JADE if player.player_id == self_id else S.IVORY)
	hp.text = "HP %s/%s" % [_number(player.hp),_number(player.get_max_hp())]
	energy.text = str(player.energy)
	actor.set_identity(player.character, player.gate_count >= 8)
	var effects := statuses(false)
	marks.text = " · ".join(mark_labels())
	marks.visible = not marks.text.is_empty()
	state.text = effects[0] if not effects.is_empty() else ""
	if effects.size() > 1:
		state.text += "  +%d" % (effects.size()-1)
	if selection:
		state.text = ("自己" if player.player_id == self_id else ("队友 " if ally else "距离 ") + str(distance)) if valid else "不可选"
	state.visible = state.text != ""
	effects.append_array(mark_labels(true))
	accessibility_name = "%s，生命 %s，%s 气，%s" % [label.text,hp.text.trim_prefix("HP "),energy.text,"，".join(effects)]
	_place_state()
	if not player.is_alive:
		intent.hide()
		if not _death_tween: hide()
	elif _faded or _death_tween:
		if _death_tween:
			_death_tween.kill()
			_death_tween = null
		_faded = false
		show()
		mouse_filter = MOUSE_FILTER_STOP
		actor.setup(player.character, actor.left, player.gate_count >= 8)
		scale = Vector2.ONE
		modulate = Color.WHITE
	queue_redraw()

func _number(n: float) -> String:
	return str(n).trim_suffix(".0")

func mark_labels(detailed := false) -> PackedStringArray:
	var result := PackedStringArray()
	for kind in ["飞雷神","解"]:
		var owners := player.ftg_marked_by if kind=="飞雷神" else player.jiedu_by
		if owners.is_empty():
			continue
		if not detailed:
			result.append(kind if owners.size()==1 else "%s×%d" % [kind,owners.size()])
			continue
		var sources := PackedStringArray()
		for id in owners:
			var owner := GameManager.get_player(id)
			var who := "我" if id==self_id else (owner.player_name if owner else "")
			sources.append("%d 号 %s" % [id+1,who])
		result.append(("飞雷神标记" if kind=="飞雷神" else "【解】")+"　来自 "+"、".join(sources))
	return result

func statuses(include_marks := true) -> PackedStringArray:
	var s := PackedStringArray()
	var p := player
	if p.paralyze_turns: s.append("麻痹 ×%d" % p.paralyze_turns)
	if p.knockdown_turns: s.append("击飞 ×%d" % p.knockdown_turns)
	if p.untargetable_turns: s.append("不可选 ×%d" % p.untargetable_turns)
	if p.skill_disabled_turns: s.append("封技 ×%d" % p.skill_disabled_turns)
	if p.invincible_turns: s.append("无敌 ×%d" % p.invincible_turns)
	if p.shield != 0: s.append("圣盾" if p.shield < 0 else "护盾 ×%d" % p.shield)
	if p.night_curtain_active: s.append("夜幕 · 伤害为 0")
	if p.damage_double_next: s.append("伤害翻倍")
	if p.clone_count: s.append("分身 ×%d" % p.clone_count)
	if p.counter_stance: s.append("招架")
	if p.bell_count: s.append("钟 ×%d" % p.bell_count)
	if p.gate_count: s.append("%d 门" % p.gate_count)
	if p.burning: s.append("燃烧")
	if p.berserker: s.append("狂战士")
	if p.ftg_marks: s.append("飞雷神余量 ×%d" % p.ftg_marks)
	if include_marks: s.append_array(mark_labels())
	if p.nine_tails_stage: s.append("九尾 %d 阶" % p.nine_tails_stage)
	if p.stomp_active: s.append("跺脚")
	if p.projected_skill: s.append("投影 · " + p.projected_skill.skill_name)
	if p.binding_field_turns: s.append("结界 ×%d" % p.binding_field_turns)
	if p.uchiha_stance: s.append("宇智波流")
	if p.glory_unlocked: s.append("荣耀")
	if p.phantom_count: s.append("幻影 ×%d" % p.phantom_count)
	if p.immortal_medal: s.append("免死金牌")
	if p.niepan_active: s.append("涅槃")
	if p.bati_active: s.append("霸体")
	if p.is_ai_controlled: s.append("托管")
	for hit in p.delayed_damages:
		s.append("延迟 %s 伤 · %d 回合" % [_number(hit.damage),hit.trigger_in])
	return s

func set_intent(text_: String) -> void:
	intent.text = text_
	intent.visible = not text_.is_empty() and player.is_alive
	if text_ == "思考":
		intent.text = ""
		intent.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	else:
		intent.add_theme_stylebox_override("normal",S.flat(Color("#0b182ee8"),Color.TRANSPARENT,0,8))
	queue_redraw()

func dash(direction: Vector2, speed: float) -> void:
	if _pose_tween:
		_pose_tween.kill()
	actor.position = Vector2(0,ACTOR_TOP)
	_pose_tween = create_tween().set_speed_scale(speed)
	_pose_tween.tween_interval(0.045)
	_pose_tween.tween_property(actor, "position", actor.position + direction,0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(actor,"position",Vector2(0,ACTOR_TOP),0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func fall() -> void:
	if _death_tween: return
	_faded = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_pressed = -1
	focus = false
	selection = false
	intent.hide()
	if SettingsManager.reduced_fx:
		hide()
		return
	show()
	actor.play("fall",SettingsManager.anim_speed)
	_death_tween = create_tween().set_speed_scale(SettingsManager.anim_speed)
	_death_tween.tween_property(self,"modulate",Color("#ff857a"),.11)
	_death_tween.tween_property(self,"scale",Vector2.ONE*1.07,.07)
	_death_tween.tween_property(self,"scale",Vector2.ONE*.52,.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.parallel().tween_property(self,"modulate",Color(.28,.31,.36,0),.38)
	_death_tween.tween_callback(hide)
