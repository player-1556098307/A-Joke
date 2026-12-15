## 战场铺满视口。浮动显示当前阶段与操作，日志按需展开。
class_name BattleHud
extends RefCounted

const S = preload("res://ui/sky_theme.gd")
const INPUT_MODES := ["手动", "自动出拳", "半自动", "全自动"]
var menu: Button
var mode: Button
var toggle: Button
var speed: Button
var log_filter := OptionButton.new()
var hint: Label
var waiting: Label
var location: Label
var trim := BattleTrim.new()
var arena: SkyArena
var _ui: Control
var _log_open := false
var _tower := false
var _log_nodes: Array[Control] = []

func build(ui: Control, board: SkyArena) -> void:
	_ui = ui
	arena = board
	ui.get_node("Background").color = S.NIGHT
	ui.get_node("Background").set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.move_child(arena,1)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(trim)
	ui.move_child(trim,2)
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in ["TopBarBg","BorderFrame","RightHeaderBg","LogHeaderBg","RightPanelBg","RightHeaderLabel","TimerBadge"]:
		ui.get_node(key).hide()
	for key in ["LogPanelBg","RightPanelBg"]:
		ui.get_node(key).add_theme_stylebox_override("panel",S.plate(S.Plate.Kind.COVER))
	for key in ["LogHeaderLabel","RightHeaderLabel","PhaseLabel","TimerLabel","RoundLabel"]:
		var heading: Label = ui.get_node(key)
		heading.clip_text = true
		heading.add_theme_font_override("font", S.font(700))
		heading.add_theme_font_size_override("font_size",16)
		heading.add_theme_color_override("font_color",S.GOLD if key != "PhaseLabel" else S.IVORY)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	location = S.label(ui,"经典对战",15,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	menu = _circle("MenuButton","菜单","menu")
	menu.pressed.connect(ui._on_menu_pressed)
	speed = _circle("Speed","切换演出速度","")
	speed.text = _speed_text()
	speed.pressed.connect(_speed)
	mode = S.button(ui,"手动",false,13)
	mode.name = "AutoMode"
	mode.tooltip_text = "切换操作方式"
	mode.pressed.connect(ui._on_auto_rps_toggled)
	toggle = _circle("ToggleLog","展开战报","log")
	toggle.pressed.connect(_toggle)
	log_filter.name = "LogFilter"
	log_filter.clip_text = true
	log_filter.fit_to_longest_item = false
	S.button_surface(log_filter,S.Plate.Kind.ROW,false,13)
	ui.add_child(log_filter)
	S.scroll_skin(ui.get_node("LogScroll"))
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
	ui.get_node("LogPanelBg").mouse_filter = Control.MOUSE_FILTER_STOP
	for c in _log_nodes:
		c.visible = false
		c.z_index = 10
		ui.move_child(c,-1)
	hint = _caption("石头胜剪刀  ·  剪刀胜布  ·  布胜石头",12)
	waiting = _caption("",15)
	waiting.hide()
	ui.target_panel.visibility_changed.connect(func():
		var on: bool = ui.target_panel.visible
		ui.get_node("RightPanelBg").visible = on
		ui.right_header_label.hide())
	ui.resized.connect(layout)
	layout()

func _circle(id: String, help: String, icon: String) -> Button:
	var b := S.button(_ui,"")
	b.name = id
	b.tooltip_text = help
	S.button_surface(b,S.Plate.Kind.ROUND,false,14)
	if icon:
		SkyGlyph.attach(b,icon,S.IVORY,23).position = Vector2(10,10)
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
	layout()

func set_mode_text(player: PlayerState) -> void:
	trim.player = player
	mode.text = "手动" if player == null else INPUT_MODES[player.control_mode]
	var away := player and player.is_ai_controlled
	if away:
		mode.text = "取回操作"
	if _tower and _ui.get_parent().get("tower_mgr") != null:
		location.text = "尖塔 · 第 %d 层" % maxi(1,_ui.get_parent().tower_mgr.get_current_floor())
	S.button_surface(mode,S.Plate.Kind.GOLD if away else S.Plate.Kind.SLOT,away or (player != null and player.control_mode > 0),13)

func set_hint(message := "") -> void:
	waiting.text = message
	waiting.visible = message != ""
	var choosing: bool = _ui._odd_even_panel.visible
	hint.text = "人数少的一方晋级，平分或全同则重选" if choosing else "石头胜剪刀  ·  剪刀胜布  ·  布胜石头"
	hint.visible = (choosing or _ui.gesture_panel.visible) and not waiting.visible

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
	S.place(menu,right-59,y+12,43,43)
	S.place(toggle,right-111,y+12,43,43)
	S.place(speed,right-163,y+12,43,43)
	S.place(mode,x+166,bottom-51,106,42)
	S.place(_ui.get_node("RoundLabel"),x+17,y+17,56,46)
	S.place(location,x+85,y+22,99,36)
	S.place(_ui.get_node("PhaseLabel"),center-137,y+13,217,35)
	S.place(_ui.get_node("TimerLabel"),center+76,y+13,58,35)
	var log_width := clampf(w*.30,252,346)
	S.place(_ui.get_node("LogPanelBg"),x+14,y+84,log_width,h-207)
	S.place(_ui.get_node("LogHeaderLabel"),x+26,y+94,86,32)
	S.place(log_filter,x+114,y+94,log_width-112,32)
	S.place(_ui.get_node("LogScroll"),x+26,y+136,log_width-22,h-273)
	var strip := clampf(w*.322,300,378)
	S.place(_ui.get_node("GesturePanel"),right-strip-16,bottom-146,strip,115)
	for i in 3:
		var b: Control = _ui.gesture_panel.get_child(i)
		var step := strip/3.0
		S.place(b,step*i,0 if i==1 else 11,step-4,105)
	S.place(hint,right-strip-17,bottom-31,strip,25)
	S.place(waiting,center-169,bottom-60,338,47)
	var actions := minf(w-312,684)
	S.place(_ui.action_panel,right-actions-15,bottom-116,actions,112)
	S.place(_ui.get_node("HandsPanel"),right-282,bottom-146,248,116)
	var info_width := minf(w-312,730)
	S.place(_ui.get_node("RightPanelBg"),right-info_width-16,bottom-110,info_width,99)
	S.place(_ui.target_panel,right-info_width-4,bottom-104,info_width-24,87)
	arena.arrange()
	trim.queue_redraw()
