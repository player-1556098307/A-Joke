## 主菜单保留模式入口和系统按钮。封面主题由设置页管理。
extends Control

const S = preload("res://ui/sky_theme.gd")
const Cover = preload("res://ui/menu/cover_stage.gd")
const RailButton = preload("res://ui/menu/rail_button.gd")
const MODES := [
	["BtnPvE", "duel", "经典对战", "1–7 名 AI 对手", "res://scenes/character_select.tscn"],
	["BtnPvP", "party", "联机对战", "自由混战  /  2 对 2", "res://scenes/net/lobby.tscn"],
	["BtnTower", "tower", "慈悲尖塔", "单人或组队闯关", "res://scenes/tower/tower_select.tscn"]
]

var _cover: Cover
var _bar: ColorRect
var _trim: ColorRect
var _stack: Control
var _buttons: Array[Button] = []
var _rail: Array[Button] = []
var _dialog: ColorRect
var _quitting := false

func _ready() -> void:
	if OS.has_feature("dedicated_server") or "--server" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://server/server_main.tscn")
		return
	S.menu_gamepad(self)
	clip_contents = true
	# 直接启动主场景时没有切场事件，首次封面抽人前记录启动状态。
	var first_cover := SceneManager.cover_pair.is_empty()
	_cover = Cover.new()
	_cover.name = "Cover"
	add_child(_cover)
	_bar = ColorRect.new()
	_trim = ColorRect.new()
	_stack = Control.new()
	_bar.name = "Footer"
	_bar.color = ModePortal.INK
	_trim.name = "Keyline"
	_trim.color = ModePortal.PAPER
	_stack.name = "Actions"
	for item in [_bar,_stack]:
		item.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(item)
	_trim.mouse_filter = MOUSE_FILTER_IGNORE
	_stack.add_child(_trim)
	_stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in MODES.size():
		var b := ModePortal.new()
		b.name = MODES[i][0]
		b.configure(i,MODES[i][2],MODES[i][3])
		_buttons.append(b)
		_stack.add_child(b)
		b.mouse_entered.connect(_hover_entry.bind(i))
		b.focus_entered.connect(_highlight.bind(i))
		b.pressed.connect(SceneManager.go_to.bind(MODES[i][4]))
	_tool(RailButton.Icon.GEAR,"BtnSettings","设置").pressed.connect(SceneManager.go_to.bind("res://scenes/settings.tscn"))
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		_tool(RailButton.Icon.QUIT,"BtnQuit","退出").pressed.connect(_confirm_quit)
	_neighbors(_buttons,_rail)
	_neighbors(_rail,_buttons)
	resized.connect(_layout)
	_layout()
	if first_cover and not OS.has_feature("web") and DisplayServer.get_name()!="headless" and not SettingsManager.reduced_fx:
		_reveal_boot()
	if not OS.has_feature("mobile"):
		_buttons[0].grab_focus()
	if OS.has_feature("web") and OS.has_feature("web_packs"):
		var selected := int(JavaScriptBridge.get_interface("window").ajoke.takeMode())
		if selected >= 0 and selected < MODES.size():
			SceneManager.go_to.call_deferred(MODES[selected][4])

func _tool(icon: int, key: String, caption: String) -> Button:
	var b := RailButton.new()
	b.name = key
	b.configure(icon,caption)
	_stack.add_child(b)
	_rail.append(b)
	return b

func _neighbors(row: Array[Button], other: Array[Button]) -> void:
	for i in row.size():
		var button := row[i]
		button.focus_neighbor_left = button.get_path_to(row[i-1])
		button.focus_neighbor_right = button.get_path_to(row[(i+1)%row.size()])
		var matching := floori((i+.5)*other.size()/row.size())
		button.focus_neighbor_top = button.get_path_to(other[matching])
		button.focus_neighbor_bottom = button.focus_neighbor_top

func _highlight(index: int) -> void:
	for i in _buttons.size():
		(_buttons[i] as ModePortal).active = i==index

func _hover_entry(index: int) -> void:
	if _dialog: return
	if _buttons[index].focus_mode == FOCUS_NONE:
		_highlight(index)
	else:
		_buttons[index].grab_focus()

func _layout() -> void:
	var safe := S.safe_area(size)
	var bottom := safe.end.y
	var mid := safe.get_center().x
	var width := minf(1040,safe.size.x*.88)
	var pitch := width/3.0
	S.place(_cover,0,0,size.x,bottom-108)
	S.place(_bar,0,bottom-108,size.x,size.y-bottom+108)
	S.place(_trim,0,bottom-106,size.x,2)
	for i in MODES.size():
		S.place(_buttons[i],mid-width*.5+pitch*i,bottom-131,pitch-3,86)
	var end := mid+width*.5
	for i in _rail.size():
		S.place(_rail[i],end-(_rail.size()-i)*99,bottom-45,98,45)

func _confirm_quit() -> void:
	if _dialog: return
	_dialog = ColorRect.new()
	_dialog.name = "QuitConfirmation"
	_dialog.color = Color("#0a1221b8")
	add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",S.flat(ModePortal.PAPER,ModePortal.INK,4,0))
	_dialog.add_child(card)
	card.set_anchors_and_offsets_preset(PRESET_CENTER)
	card.size = Vector2(354,150)
	card.position = (size-card.size)*.5
	var title := S.label(card,"退出游戏？",23,ModePortal.INK,800,HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_font_override("font",S.font(900))
	S.place(title,12,17,330,48)
	var cancel := _dialog_action(card,"Cancel","取消",ModePortal.INK)
	var quit := _dialog_action(card,"Confirm","退出游戏",ModePortal.VERMILION)
	S.place(cancel,23,78,146,48)
	S.place(quit,185,78,146,48)
	for btn in [cancel,quit]:
		var target: NodePath = btn.get_path_to(quit if btn==cancel else cancel)
		btn.focus_next = target
		btn.focus_previous = target
		btn.focus_neighbor_left = target
		btn.focus_neighbor_right = target
		btn.focus_neighbor_bottom = NodePath(".")
		btn.focus_neighbor_top = NodePath(".")
	cancel.pressed.connect(_close_quit)
	quit.pressed.connect(_finish_quit.bind(card))
	cancel.grab_focus()

func _finish_quit(card: Control) -> void:
	_quitting = true
	card.hide()
	_stack.process_mode = PROCESS_MODE_DISABLED
	Soundscape.stop_audio()
	SFXManager.stop_audio()
	# 混音线程使用真实时钟，固定帧率录制也要完整留出音频释放时间。
	var finish_at := Time.get_ticks_msec()+180
	if SettingsManager.reduced_fx:
		_dialog.color = ModePortal.INK
	else:
		create_tween().tween_property(_dialog,"color",ModePortal.INK,.15)
	while Time.get_ticks_msec()<finish_at:
		await get_tree().process_frame
	get_tree().quit()

func _dialog_action(card: Control, key: String, caption: String, color: Color) -> Button:
	var b := Button.new()
	b.name = key
	b.text = caption
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font",S.font(800))
	b.add_theme_font_size_override("font_size",17)
	for state in ["normal","hover","pressed"]:
		var fill := color
		if state=="hover": fill = color.lightened(.15)
		if state=="pressed": fill = color.darkened(.15)
		b.add_theme_stylebox_override(state,S.flat(fill,Color.TRANSPARENT,0,0))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,ModePortal.PAPER)
	var focus := S.flat(Color.TRANSPARENT,Color("#ffbf6b"),2,0)
	focus.set_expand_margin_all(-4)
	b.add_theme_stylebox_override("focus",focus)
	card.add_child(b)
	return b

func _close_quit() -> void:
	_dialog.queue_free()
	_dialog = null
	_rail.back().grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if _dialog and not _quitting and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_quit()

func _reveal_boot() -> void:
	var ticket := preload("res://ui/menu/boot_ticket.gd").new()
	ticket.name = "BootTicket"
	add_child(ticket)
	ticket.reveal(_cover.get_node("AJOKE"),_cover.actors,_stack)
