## RPSModal — 猜拳攻门对决弹窗
## 矢量手势图标（石头/剪刀/布）+ 攻守 VS 演出。由 hgw_battle 驱动显示。
class_name RPSModal
extends PanelContainer

signal gesture_selected(gesture: int)

enum Gesture { ROCK = 0, PAPER = 1, SCISSORS = 2 }

var _info_label: Label
var _vs_atk: Label
var _vs_def: Label
var _btn_box: HBoxContainer
var _wait_box: VBoxContainer
var _wait_icon: GestureIcon
var _buttons: Array[Button] = []

func _init() -> void:
	_setup_ui()

func _setup_ui() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.14, 0.97)
	style.border_color = Color(HGWTheme.GOLD.r, HGWTheme.GOLD.g, HGWTheme.GOLD.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 22.0
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 18
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)

	var title := HGWTheme.make_label("攻  门  对  决", 17, HGWTheme.GOLD_BRT, true, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(title)

	# 攻守 VS 名牌
	var vs_row := HBoxContainer.new()
	vs_row.add_theme_constant_override("separation", 14)
	vs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(vs_row)
	_vs_atk = HGWTheme.make_label("攻方", 14, HGWTheme.TEXT)
	vs_row.add_child(_vs_atk)
	var vs := HGWTheme.make_label("VS", 16, HGWTheme.GOLD)
	vs_row.add_child(vs)
	_vs_def = HGWTheme.make_label("守方", 14, HGWTheme.TEXT)
	vs_row.add_child(_vs_def)

	_info_label = HGWTheme.make_label("出拳获胜命中   ·   平手擦伤   ·   败者落空", 11, HGWTheme.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_info_label)

	_btn_box = HBoxContainer.new()
	_btn_box.add_theme_constant_override("separation", 16)
	_btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(_btn_box)

	var gestures := [
		{"name": "石头", "sub": "破 剪 刀", "gesture": Gesture.ROCK},
		{"name": "剪刀", "sub": "破 布", "gesture": Gesture.SCISSORS},
		{"name": "布", "sub": "破 石 头", "gesture": Gesture.PAPER},
	]
	for g in gestures:
		_btn_box.add_child(_make_gesture_button(g))

	# 选定后的等待演出
	_wait_box = VBoxContainer.new()
	_wait_box.add_theme_constant_override("separation", 8)
	_wait_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_wait_box.visible = false
	vbox.add_child(_wait_box)
	_wait_icon = GestureIcon.new()
	_wait_icon.custom_minimum_size = Vector2(72, 72)
	_wait_box.add_child(_wait_icon)
	var wait_lbl := HGWTheme.make_label("命运正在揭开——", 13, HGWTheme.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_wait_box.add_child(wait_lbl)

func _make_gesture_button(g: Dictionary) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(96, 116)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.09, 0.11, 0.2, 0.95)
	n.border_color = Color(HGWTheme.GOLD.r, HGWTheme.GOLD.g, HGWTheme.GOLD.b, 0.3)
	n.set_border_width_all(1)
	n.set_corner_radius_all(12)
	var h := n.duplicate()
	h.bg_color = Color(0.15, 0.18, 0.33, 0.98)
	h.border_color = HGWTheme.GOLD
	h.set_border_width_all(2)
	var p := n.duplicate()
	p.bg_color = Color(0.06, 0.08, 0.15, 0.98)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	var icon := GestureIcon.new()
	icon.gesture = g["gesture"]
	icon.custom_minimum_size = Vector2(52, 52)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon)
	var name_l := HGWTheme.make_label(g["name"], 15, HGWTheme.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_l)
	var sub_l := HGWTheme.make_label(g["sub"], 9, HGWTheme.TEXT_FAINT, true, HORIZONTAL_ALIGNMENT_CENTER)
	sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sub_l)

	btn.pressed.connect(_on_gesture_pressed.bind(g["gesture"]))
	return btn

func show_for(attacker_name: String, defender_name: String,
		atk_color := HGWTheme.GOLD, def_color := HGWTheme.GOLD) -> void:
	_vs_atk.text = attacker_name
	_vs_atk.add_theme_color_override("font_color", atk_color if atk_color != HGWTheme.GOLD else HGWTheme.TEXT)
	_vs_def.text = defender_name
	_vs_def.add_theme_color_override("font_color", def_color if def_color != HGWTheme.GOLD else HGWTheme.TEXT)
	_btn_box.visible = true
	_wait_box.visible = false
	_wait_icon.pulse = false
	visible = true
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pivot_offset = size / 2.0
	modulate = Color(1, 1, 1, 0)
	scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate", Color.WHITE, 0.22)
	tw.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_modal() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.12)
	tw.tween_property(self, "scale", Vector2(0.85, 0.85), 0.12).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func(): visible = false)

func _on_gesture_pressed(gesture: int) -> void:
	_btn_box.visible = false
	_wait_box.visible = true
	_wait_icon.gesture = gesture
	_wait_icon.pulse = true
	gesture_selected.emit(gesture)

# ── 手势矢量图标 ─────────────────────────────────────────────────────────────
class GestureIcon:
	extends Control
	var gesture: int = RPSModal.Gesture.ROCK
	var pulse := false
	var _t := 0.0

	func _process(delta: float) -> void:
		if pulse:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var art := SkyTheme.hand([1,3,2][gesture])
		var side := minf(size.x,size.y)*(0.92+0.06*sin(_t*6) if pulse else 1.0)
		draw_texture_rect(art,Rect2((size-Vector2.ONE*side)*.5,Vector2.ONE*side),false)
