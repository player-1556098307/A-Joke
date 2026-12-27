## 战场铺满视口。浮动显示当前阶段与操作，日志按需展开。
class_name BattleHud
extends RefCounted

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/battle_print.gd")
const INPUT_MODES := ["手动", "自动出拳", "半自动", "全自动"]
var menu: Button
var mode: Button
var toggle: Button
var speed: Button
var blessings: Button
var log_filter := OptionButton.new()
var _close_log := Button.new()
var hint: Label
var waiting: Label
var location: Label
var trim := BattleTrim.new()
var arena: SkyArena
var _ui: Control
var _log_open := false
var _reading_status := false
var _tower := false
var _log_nodes: Array[Control] = []
var _face: Button
var _stock: Button

func build(ui: Control, board: SkyArena) -> void:
	_ui = ui
	arena = board
	ui.get_node("Background").color = S.NIGHT
	ui.get_node("Background").set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.move_child(arena,1)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(trim)
	trim.court = arena.court
	trim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ui.move_child(trim,2)
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var log_bg:Panel=ui.get_node("LogPanelBg")
	var surface:=S.flat(Color("#10182d"),Color.TRANSPARENT,0,0)
	surface.shadow_color=Color("#03071473")
	surface.shadow_offset=Vector2(1,4)
	surface.shadow_size=6
	log_bg.add_theme_stylebox_override("panel",surface)
	log_bg.draw.connect(_log_frame.bind(log_bg))
	var heading: Label = ui.get_node("LogHeaderLabel")
	heading.text = "战报"
	heading.clip_text = true
	heading.add_theme_font_override("font",S.font(900,true))
	heading.add_theme_font_size_override("font_size",23)
	heading.add_theme_color_override("font_color",Color("#fff5dd"))
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var config := SceneManager.last_game_config
	var title := "四人演练" if config.get("rehearsal",false) else "经典对战"
	if config.get("is_network",false):
		title = "联机 2v2" if config.get("mode")=="2v2" else "联机对战"
	location = S.label(ui,title,15,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	menu = _tool("MenuButton","菜单")
	menu.pressed.connect(ui._on_menu_pressed)
	speed = _tool("Speed","切换演出速度")
	speed.text = _speed_text()
	speed.pressed.connect(_speed)
	mode = S.button(ui,"手动",false,13)
	mode.name = "AutoMode"
	mode.tooltip_text = "切换操作方式"
	mode.pressed.connect(ui._on_auto_rps_toggled)
	toggle = _tool("ToggleLog","展开战报")
	toggle.pressed.connect(_toggle)
	log_filter.name = "LogFilter"
	log_filter.accessibility_name = "按角色筛选战报"
	log_filter.clip_text = true
	log_filter.fit_to_longest_item = false
	log_filter.add_theme_font_override("font",S.font(800))
	log_filter.add_theme_font_size_override("font_size",14)
	var chosen:=S.flat(Color("#2b4163"),Color.TRANSPARENT,0,1)
	chosen.set_content_margin(SIDE_LEFT,11)
	for state in ["normal","pressed","focus","hover"]:log_filter.add_theme_stylebox_override(state,chosen)
	ui.add_child(log_filter)
	_close_log.name = "CloseLog"
	_close_log.accessibility_name = "收起战报"
	_close_log.text = "×"
	_close_log.focus_mode = Control.FOCUS_NONE
	_close_log.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	S.clear_button_surface(_close_log)
	_close_log.add_theme_font_override("font",S.font(650))
	_close_log.add_theme_font_size_override("font_size",25)
	_close_log.pressed.connect(_toggle)
	ui.add_child(_close_log)
	S.scroll_skin(ui.get_node("LogScroll"))
	ui.log_vbox.add_theme_constant_override("separation",0)
	var entries := log_filter.get_popup()
	entries.add_theme_font_override("font",S.font(550))
	entries.add_theme_font_size_override("font_size",14)
	entries.add_theme_stylebox_override("panel",S.inset(S.Plate.Kind.COVER,10))
	entries.add_theme_stylebox_override("hover",S.plate(S.Plate.Kind.ROW,true,true))
	entries.add_theme_constant_override("v_separation",16)
	log_filter.item_selected.connect(func(i: int): ui._on_filter_button_pressed(log_filter.get_item_metadata(i)))
	for key in ["LogPanelBg","LogHeaderLabel","LogScroll"]:
		_log_nodes.append(ui.get_node(key))
	_log_nodes.append(log_filter)
	_log_nodes.append(_close_log)
	ui.get_node("LogPanelBg").mouse_filter = Control.MOUSE_FILTER_STOP
	for c in _log_nodes:
		c.visible = false
		c.z_index = 10
		ui.move_child(c,-1)
	hint = _caption("石头胜剪刀  ·  剪刀胜布  ·  布胜石头",12)
	waiting = _caption("",15)
	waiting.hide()
	ui.target_panel.visibility_changed.connect(func():
		if ui.target_panel.visible:
			_print_button(ui.target_panel.find_child("ConfirmCast",true,false))
			_print_button(ui.target_panel.find_child("CancelTarget",true,false)))
	_build_controls()
	ui.resized.connect(layout)
	layout()

func _tool(id: String, help: String) -> Button:
	var b := S.button(_ui,"")
	b.name = id
	b.tooltip_text = help
	return b

func _caption(text: String, points: int) -> Label:
	var label := S.label(_ui,text,points,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_constant_override("outline_size",4)
	label.add_theme_color_override("font_outline_color",Color("#0b1c33ea"))
	return label

func _speed_text() -> String:
	return str(SettingsManager.anim_speed).trim_suffix(".0") + "×"

func _speed() -> void:
	var rate := SettingsManager.anim_speed
	SettingsManager.anim_speed = 1.5 if rate < 1.5 else (2.0 if rate < 2 else 1.0)
	speed.text = _speed_text()
	SettingsManager.save_settings()

func _log_frame(panel:Panel) -> void:
	var width:=panel.size.x
	panel.draw_rect(Rect2(0,0,width,53),Color("#182945"))
	panel.draw_colored_polygon(Print.slant(Rect2(14,14,9,24),4),Color("#ffcf62"))
	panel.draw_line(Vector2(12,52),Vector2(width-12,52),Color("#576884"))
	panel.draw_line(Vector2(0,panel.size.y-1),Vector2(width,panel.size.y-1),Color("#e1c893"),2)

func _toggle() -> void:
	_log_open = not _log_open
	toggle.tooltip_text = "收起战报" if _log_open else "展开战报"
	for c in _log_nodes:
		c.visible = _log_open
		if _log_open and not SettingsManager.reduced_fx:
			var dest := c.position.x
			c.position.x -= 15
			c.modulate.a = 0.0
			var tw := c.create_tween().set_parallel()
			tw.tween_property(c,"position:x",dest,0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(c,"modulate:a",1.0,0.18)
	if _log_open:
		_ui._rebuild_log_display()

func set_tower() -> void:
	_tower = true
	trim.tower = true
	arena.tower = true
	arena.queue_redraw()
	location.text = "慈悲尖塔"
	blessings = S.button(_ui,"祝福")
	blessings.hide()
	_print_button(blessings)
	layout()

func set_mode_text(player: PlayerState) -> void:
	trim.player = player
	mode.text = "手动" if player == null else INPUT_MODES[player.control_mode]
	var away := player and player.is_ai_controlled
	if away:
		mode.text = "取回操作"
	if _tower and _ui.get_parent().get("tower_mgr") != null:
		location.text = "尖塔 · 第 %d 层" % maxi(1,_ui.get_parent().tower_mgr.get_current_floor())
	_face.visible = player!=null and player.is_alive
	_stock.visible = _face.visible and CharacterRegistry.id_for(player.character)=="minato"
	if _stock.visible:_stock.accessibility_name = "查看苦无余量，剩 %d 枚"%player.ftg_marks
	mode.accessibility_name = mode.text
	mode.queue_redraw()

func set_hint(message := "") -> void:
	waiting.text = message
	waiting.visible = message != ""
	var choosing: bool = _ui._odd_even_panel.visible
	hint.text = "人数少的一方晋级，平分或全同则重选" if choosing else "石头胜剪刀  ·  剪刀胜布  ·  布胜石头"
	hint.visible = (choosing or _ui.gesture_panel.visible) and not waiting.visible
	trim.queue_redraw()
	mode.queue_redraw()

func layout() -> void:
	if not is_instance_valid(_ui) or _ui.size.x < 1:
		return
	var r := S.safe_area(_ui.size)
	trim.safe = r
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var right := r.end.x
	var bottom := r.end.y
	var center := r.get_center().x
	S.place(_ui.get_node("RoundLabel"),x+17,y+17,56,46)
	S.place(location,x+85,y+22,99,36)
	S.place(_ui.get_node("PhaseLabel"),center-137,y+13,217,35)
	S.place(_ui.get_node("TimerLabel"),center+76,y+13,58,35)
	var log_width := clampf(w*.45,424,450)
	S.place(_ui.get_node("LogPanelBg"),x+14,y+67,log_width,h-204)
	S.place(_ui.get_node("LogHeaderLabel"),x+39,y+74,58,38)
	S.place(log_filter,x+log_width-202,y+77,160,32)
	S.place(_close_log,x+log_width-31,y+73,39,40)
	S.place(_ui.get_node("LogScroll"),x+26,y+123,log_width-20,h-267)
	var inset := 31 if r.size.aspect()>=2 else 19
	S.place(menu,right-61,y+11,44,44)
	S.place(toggle,right-109,y+11,44,44)
	S.place(speed,right-157,y+11,44,44)
	if _tower: S.place(blessings,right-227,y+11,66,44)
	_layout_ticket()
	S.place(_ui.gesture_panel,right-inset-343,bottom-132,343,102)
	for i in 3:
		S.place(_ui.gesture_panel.get_child(i),i*116,0,111,102)
	S.place(_ui._odd_even_panel,right-inset-305,bottom-132,267,102)
	S.place(hint,right-inset-343,bottom-30,343,24)
	S.place(waiting,right-378,bottom-64,356,38)
	_layout_actions()
	var info:=minf(w-408,672.)
	S.place(_ui.target_panel,right-info-26,bottom-115,info,98)
	arena.arrange()
	trim.queue_redraw()

func skin_card(card: SkillCard) -> void:
	card.court = arena.court

func _build_controls() -> void:
	# 原标签仍接收战斗事件和计时更新，由 BattleTrim 按实际宽度统一排印。
	for item in [_ui.round_label,_ui.phase_label,_ui.timer_label,location,waiting]:
		item.self_modulate = Color.TRANSPARENT
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in [menu,speed,toggle,mode]:
		_print_button(b)
	for orb in _ui.gesture_panel.get_children()+_ui._odd_even_panel.get_children():
		orb.printed = true
	skin_card(_ui.btn_charge)
	_ui.action_panel.visibility_changed.connect(_layout_actions)
	_ui.gesture_panel.visibility_changed.connect(func(): hint.visible=_ui.gesture_panel.visible)
	_face = Button.new()
	_face.name = "PlayerPortrait"
	_face.hide()
	_face.accessibility_name = "查看自身详情"
	_face.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_face.flat = true
	_face.pressed.connect(func():
		if trim.player and not _ui._has_modal(): _ui._inspect_seat(trim.player.player_id))
	_ui.add_child(_face)
	_print_button(_face)
	_stock=Button.new()
	_stock.name="KunaiStock"
	_stock.hide()
	_stock.accessibility_name="查看苦无余量"
	_stock.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	_stock.pressed.connect(_ui._inspect_stock)
	_ui.add_child(_stock)
	_print_button(_stock)

func read_status(on:bool) -> void:
	if _reading_status==on:return
	_reading_status=on
	_layout_ticket()
	_layout_actions()

# 读状态期间保留完整技能与瞄准说明，只收起左侧人物票。
func _layout_ticket() -> void:
	trim.compact=_reading_status and (_ui.target_panel.visible or _ui.action_panel.visible)
	var origin:=trim.ticket_origin()
	if trim.compact:
		S.place(_face,origin.x,origin.y+1,60,60)
		S.place(_stock,origin.x+49,origin.y+59,86,27)
		S.place(mode,origin.x+27,origin.y+86,82,26)
	else:
		S.place(mode,origin.x+275,origin.y+55,61,39)
		S.place(_face,origin.x,origin.y+3,104,105)
		S.place(_stock,origin.x+162,origin.y+55,110,39)
	trim.queue_redraw()

func _layout_actions() -> void:
	var r := trim.safe
	var cards: int = _ui.skills_container.get_child_count()
	var width := minf(r.size.x-401,maxi(238,104+112*cards))
	# 飞雷神拔除会额外加入第六张技能卡。先回收翻页按钮的占位，再让容器排一次完整宽度。
	var short_charge:=trim.compact and cards==6 and width>=554. and width<586.
	_ui.btn_charge.custom_minimum_size.x=72. if short_charge else 104.
	if short_charge:
		_ui.btn_charge.size.x=72.
		_ui._more_skills.hide()
	S.place(_ui.action_panel,r.end.x-width-19,r.end.y-133,width,105)
	# 宽屏收窄时容器还保留上一帧的卡片最小宽度，待 HBox 完成排版后再测一次。
	if _ui.action_panel.visible and cards>0:
		_ui._fit_skill_cards.call_deferred()
	trim.queue_redraw()

func _print_button(b: Button) -> void:
	if b==null or b.has_meta("battle_print"): return
	b.set_meta("battle_print",true)
	S.clear_button_surface(b)
	if not b.text.is_empty(): S.custom_caption(b)
	elif b.accessibility_name.is_empty(): b.accessibility_name=b.tooltip_text
	b.draw.connect(_draw_button.bind(b))

func _draw_button(b: Button) -> void:
	var gold := Print.accent(arena.court.scene_id)
	var fill := Print.pigment(arena.court.scene_id)
	var hot := b.is_hovered() or b.has_focus()
	var key := b.name
	var w := b.size.x
	var y := b.size.y*.5
	var box := Rect2(0,2,w,2*y-4)
	if key=="PlayerPortrait":
		if hot: b.draw_arc(Vector2(30,30) if trim.compact else Vector2(54,51),27 if trim.compact else 48,-.85,2.85,48,Print.PAPER,2,true)
		return
	if b==_stock or b==mode:
		if hot:b.draw_line(Vector2(3,b.size.y-4),Vector2(w-3,b.size.y-6),Print.PAPER,1.5,true)
		if b==mode:
			var arrows:=b.text.length()<=3
			var grid:=BattleTrim.Ink.new(b,Vector2.ZERO)
			grid.label(b.text,Rect2(0,0,w-19 if arrows else w,2*y),14,BattleTrim.Ink.names)
			grid.finish()
			if arrows:
				var mid:=Vector2(w-10,y)
				for d in [-1,1]:
					b.draw_polyline(PackedVector2Array([mid+Vector2(-6,2)*d,mid+Vector2(6,2)*d,mid+Vector2(2,6)*d]),BattleTrim.Ink.GOLD,1.6,true)
		return
	var primary := key=="ConfirmCast"
	var bg := gold if primary else (fill if hot else Color(Print.INK,.92))
	var ink := Print.INK if primary else Print.PAPER
	var shape := Print.slant(box)
	b.draw_colored_polygon(shape,bg)
	b.draw_line(shape[3],shape[2],gold if hot else Color(Print.PAPER,.56),1.5,true)
	if b.has_focus():
		shape.append(shape[0])
		b.draw_polyline(shape,Print.PAPER,1.5,true)
	if b==menu:
		b.draw_multiline(PackedVector2Array([Vector2(14,y-6),Vector2(30,y-6),Vector2(14,y),Vector2(30,y),Vector2(14,y+6),Vector2(30,y+6)]),ink,2,true)
	elif b==toggle:
		b.draw_rect(Rect2(15,y-8,14,16),ink,false,1.8,true)
		b.draw_polyline(PackedVector2Array([Vector2(15,y+8),Vector2(12,y+8),Vector2(12,y-5)]),ink,1.6,true)
		b.draw_multiline(PackedVector2Array([Vector2(18,y-4),Vector2(26,y-4),Vector2(18,y),Vector2(26,y),Vector2(18,y+4),Vector2(26,y+4)]),ink,1.5,true)
	else:
		Print.label(b,b.text,box,15,ink)
