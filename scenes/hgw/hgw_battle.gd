## HgwBattle — 冬木战棋主界面（御主+从者双单位战棋）
## 夜色冬木渲染 + 战棋操作。规则见 .md/冬木战棋玩法设计_v1.0.md
##
## 渲染架构（性能分层）：
##   BgLayer      夜空（渐变/星/月/雾/暗角，每帧，轻量）
##   MapSpace     缩放平移变换节点（pan/zoom/shake 只改 transform，不触发重绘）
##     ├ TerrainLayer  静态地形+装饰（脏标记，仅地图数据变化时重绘）
##     ├ OverlayLayer  动态特效（龙脉/教会/台座/高亮/悬浮格，每帧）
##     └ UnitLayer     棋子（移动插值/受击闪白/选中环，每帧）
extends Control

const T = preload("res://scenes/hgw/hgw_theme.gd")
const S = preload("res://ui/sky_theme.gd")

# ── 场景引用 ─────────────────────────────────────────────────────────────────
var _gm: HGWGameManager
var _rps_modal: RPSModal
var _bg_layer: Control
var _map_space: Control
var _terrain_layer: Control
var _overlay_layer: Control
var _unit_layer: Control

# HUD
var _top_night: Label
var _top_phase_dot: ColorRect
var _top_phase_text: Label
var _top_player_color: ColorRect
var _top_player_name: Label
var _top_mana: Label
var _top_cmd: Label
var _zoom_slider: HSlider
var _side_column: VBoxContainer
var _vessel_panel: PanelContainer
var _vessel_label: Label
var _cards_box: VBoxContainer
var _log_scroll: ScrollContainer
var _log_panel: VBoxContainer
var _move_bar: HBoxContainer
var _action_bar: HBoxContainer
var _hint_label: Label
var _banner_box: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _tooltip: PanelContainer
var _tooltip_box: VBoxContainer
var _skill_panel: PanelContainer
var _skill_list: VBoxContainer
var _help_panel: PanelContainer
var _goal_label: Label
var _goal_panel: PanelContainer

# ── 地图渲染状态 ─────────────────────────────────────────────────────────────
const HEX := 27.0
var _zoom := 1.0
var _map_pos := Vector2.ZERO          # 地图原点在屏幕上的位置（pan/zoom 修改）
var _terrain_dirty := true
var _time := 0.0

# 输入
var _touch := BoardGestures.new()
var _map_window := Control.new()
var _intro: ColorRect
var _fit_scale := .5
var _fit_center := Vector2.ZERO
var _top_bar: PanelContainer
var _sidebar_scroll := ScrollContainer.new()
var _cancel_btn: Button
var _back_btn: Button
var _hover_hex := Vector2i(9999, 9999)
var _tooltip_key := ""

# 选中 / 瞄准
var _reachable: Array[Vector2i] = []
var _selected_kind := -1
var _pending_skill: Dictionary = {}
var _pending_is_attack := false
var _targets: Array = []
var _rps_role := -1

# 演出状态
var _unit_anim: Dictionary = {}       # GWUnit -> {from, to, t, dur}
var _lunge: Dictionary = {}           # GWUnit -> {dir, t}
var _hit_flash: Dictionary = {}       # GWUnit -> 剩余秒
var _shake := 0.0
var _portrait_cache: Dictionary = {}
var _stars: Array = []
var _banner_queue: Array = []
var _banner_busy := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gm = HGWGameManager.new()
	add_child(_gm)
	_build_layers()
	_build_hud()
	_connect_signals()
	_touch.tapped.connect(func(point):
		_hide_tooltip()
		_handle_click(point))
	_touch.held.connect(_update_hover)
	_touch.panned.connect(func(delta):
		_map_pos += delta
		_clamp_map()
		_hide_tooltip())
	_touch.zoomed.connect(func(point,factor): _zoom_at(point,_zoom*factor))
	resized.connect(_layout_board)
	await get_tree().process_frame
	var config: Dictionary = SceneManager.last_hgw_config
	if config.is_empty():
		config = _make_debug_config()
	_gm.setup(config)
	_terrain_dirty = true
	_layout_board()
	_show_intro()
	_refresh_goal()
	set_process(true)

func _make_debug_config() -> Dictionary:
	return {
		"num_players": 2,
		"seed": 42,
		"players": [
			{"name": "玩家", "is_human": true, "character": preload("res://resources/characters/漩涡鸣人.tres")},
			{"name": "AI-水门", "is_human": false, "character": preload("res://resources/characters/波风水门.tres")},
		],
	}

# ═════════════════════════════════════════════════════════════════════════════
# 渲染分层

class DrawLayer:
	extends Control
	var draw_func := Callable()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if draw_func.is_valid():
			draw_func.call(self)

func _build_layers() -> void:
	S.backdrop(self,"res://assets/sky/river_night.png",Color("#66788d"))
	_bg_layer = DrawLayer.new()
	(_bg_layer as DrawLayer).draw_func = _draw_bg
	_bg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_layer)
	_map_window.mouse_filter = MOUSE_FILTER_IGNORE
	_map_window.clip_contents = true
	_map_window.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_map_window)
	_map_space = Control.new()
	_map_space.mouse_filter = MOUSE_FILTER_IGNORE
	_map_window.add_child(_map_space)
	_terrain_layer = DrawLayer.new()
	(_terrain_layer as DrawLayer).draw_func = _draw_terrain
	_map_space.add_child(_terrain_layer)
	_overlay_layer = DrawLayer.new()
	(_overlay_layer as DrawLayer).draw_func = _draw_overlay
	_map_space.add_child(_overlay_layer)
	_unit_layer = DrawLayer.new()
	(_unit_layer as DrawLayer).draw_func = _draw_units
	_map_space.add_child(_unit_layer)
	# 星域（固定屏幕坐标）
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260901
	for i in range(90):
		_stars.append({
			"x": rng.randf(), "y": rng.randf() * 0.62, "r": rng.randf_range(0.6, 1.6),
			"ph": rng.randf() * TAU, "sp": rng.randf_range(0.4, 1.6),
		})

func _layout_board() -> void:
	if not is_instance_valid(_top_bar): return
	var r := S.safe_area(size).grow(-9)
	var side := clampf(r.size.x*.26,243,284)
	var w := r.size.x-side-9
	S.place(_top_bar,r.position.x,r.position.y,r.size.x,43)
	S.place(_goal_panel,r.position.x,r.position.y+48,w,29)
	S.place(_map_window,r.position.x,r.position.y+79,w,r.size.y-157)
	S.place(_sidebar_scroll,r.end.x-side,r.position.y+48,side,r.size.y-48)
	S.place(_move_bar,r.position.x,r.end.y-44,w,44)
	S.place(_action_bar,r.position.x,r.end.y-44,w,44)
	S.place(_hint_label,r.position.x,r.end.y-75,w-76,28)
	S.place(_cancel_btn,r.position.x+w-72,r.end.y-78,72,32)
	_fit_map()

func _fit_map() -> void:
	var bounds := Rect2()
	for pos: Vector2i in _gm.get_map_cells():
		var cell = _gm.get_cell(pos.x,pos.y)
		if not cell.is_void:
			bounds = bounds.expand(_hex_to_pixel(pos.x,pos.y))
	bounds = bounds.grow(HEX*1.42)
	_fit_center = bounds.get_center()
	_fit_scale = clampf(minf(_map_window.size.x/bounds.size.x,_map_window.size.y/bounds.size.y),.25,1.0)
	_zoom_slider.min_value = _fit_scale
	_zoom = _fit_scale
	_zoom_slider.set_value_no_signal(_zoom)
	_map_pos = _map_window.get_global_rect().get_center()-_fit_center*_zoom
	_sync_map()

func _focus_unit(unit: HGWGameManager.GWUnit) -> void:
	if not unit: return
	_zoom = maxf(_zoom,1.0)
	_zoom_slider.set_value_no_signal(_zoom)
	_map_pos = _map_window.get_global_rect().get_center()-_hex_to_pixel(unit.q,unit.r)*_zoom
	_sync_map()

func _sync_map() -> void:
	_map_space.position = _map_pos-_map_window.position
	_map_space.scale = Vector2.ONE*_zoom

func _clamp_map() -> void:
	var center := _map_window.get_global_rect().get_center()-_fit_center*_zoom
	var bound := _map_window.size*.5*(_zoom/_fit_scale-.45)
	_map_pos = _map_pos.clamp(center-bound,center+bound)
	_sync_map()

## 椭圆填充（Godot 无内置 draw_ellipse）
func _draw_ellipse(ly: Control, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ly.draw_polygon(pts, PackedColorArray([color]))

# ═════════════════════════════════════════════════════════════════════════════
# 信号

func _connect_signals() -> void:
	_gm.phase_changed.connect(func(_p): _refresh_top(); _refresh_bars())
	_gm.night_started.connect(_on_night)
	_gm.unit_moved.connect(_on_unit_moved)
	_gm.mana_changed.connect(func(_a, _m): _refresh_top(); _refresh_cards())
	_gm.action_required.connect(func(pid): _on_action_required(pid))
	_gm.move_required.connect(func(pid): _on_move_required(pid))
	_gm.rps_needed.connect(_on_rps_needed)
	_gm.combat_resolved.connect(_on_combat)
	_gm.self_skill_used.connect(func(pid,skill):
		_show_skill_art(pid,skill.name)
		SFXManager.play("heal" if skill.has("heal") else "shield"))
	_gm.command_spell_used.connect(func(_p, _k): _refresh_top(); _refresh_cards(); _refresh_bars())
	_gm.player_eliminated.connect(_on_eliminated)
	_gm.vessel_spawned.connect(func(_pos):
		_banner("小圣杯现世", "御主取得后送抵大圣杯台座即获最终胜利", T.GOLD_BRT)
		_refresh_cards()
		_refresh_goal())
	_gm.vessel_picked.connect(func(pid):
		_log("%s 取得了小圣杯！" % _pname(pid), T.GOLD_BRT)
		_refresh_cards()
		_refresh_goal())
	_gm.vessel_dropped.connect(func(_pos):
		_log("小圣杯跌落！", T.GOLD_BRT)
		_refresh_cards()
		_refresh_goal())
	_gm.log_message.connect(func(t, c): _log(t, [T.TEXT_FAINT, T.TEXT, T.GOLD_BRT][clampi(c, 0, 2)]))
	_gm.game_over.connect(_on_game_over)

func _on_night(n: int) -> void:
	_top_night.text = "第 %d / %d 夜" % [n, HGWGameManager.MAX_NIGHTS]
	_refresh_goal()
	if n > 1:
		_banner("第 %s 夜" % _spaced_num(n), "", T.GOLD_BRT)

func _on_unit_moved(pid: int, kind: int, fq: int, fr: int, tq: int, tr: int) -> void:
	var u := _gm.get_unit(pid, kind)
	if u != null:
		_unit_anim[u] = {"from": Vector2(fq, fr), "to": Vector2(tq, tr), "t": 0.0, "dur": 0.22}

func _on_move_required(pid: int) -> void:
	_selected_kind = -1
	_reachable.clear()
	_pending_skill = {}
	_targets.clear()
	_skill_panel.visible = false
	var p := _gm.get_player(pid)
	if p != null and p.is_human:
		_hint_label.text = "点选棋子后点击亮格移动  ·  双指缩放，长按查看详情"
		_banner("你的回合", "第 %d 夜 · 移动阶段" % _gm.get_night(), T.PLAYER_COLORS[pid % T.PLAYER_COLORS.size()])
	else:
		_hint_label.text = ""
	_refresh_top()
	_refresh_bars()
	_refresh_goal()

func _on_action_required(pid: int) -> void:
	var p := _gm.get_player(pid)
	if p != null and p.is_human:
		_hint_label.text = "选择行动  ·  攻击需要猜拳，点取消可退出瞄准"
	else:
		_hint_label.text = ""
	_refresh_top()
	_refresh_bars()

# ═════════════════════════════════════════════════════════════════════════════
# HUD 构建

func _build_hud() -> void:
	# ── 顶栏
	var top := PanelContainer.new()
	_top_bar = top
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 8.0
	top.offset_right = -8.0
	top.offset_top = 6.0
	top.offset_bottom = 46.0
	top.add_theme_stylebox_override("panel", T.panel(12.0, T.PANEL, T.GOLD_DIM, 1, 10, 0.9))
	add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	_back_btn = S.button(th,"返回",false,13)
	_back_btn.custom_minimum_size.x = 64
	_back_btn.pressed.connect(_exit_board)
	top.add_child(th)
	_top_night = T.make_label("第 1 / 7 夜", 15, T.GOLD_BRT)
	th.add_child(_top_night)
	var sep1 := _vsep()
	th.add_child(sep1)
	# 阶段徽章
	var phase_chip := HBoxContainer.new()
	phase_chip.add_theme_constant_override("separation", 6)
	th.add_child(phase_chip)
	_top_phase_dot = ColorRect.new()
	_top_phase_dot.custom_minimum_size = Vector2(8, 8)
	_top_phase_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	phase_chip.add_child(_top_phase_dot)
	_top_phase_text = T.make_label("移动阶段", 13, T.TEXT)
	phase_chip.add_child(_top_phase_text)
	var sep2 := _vsep()
	th.add_child(sep2)
	# 当前玩家名牌
	_top_player_color = ColorRect.new()
	_top_player_color.custom_minimum_size = Vector2(10, 10)
	_top_player_color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(_top_player_color)
	_top_player_name = T.make_label("—", 13, T.TEXT)
	_top_player_name.clip_text = true
	_top_player_name.custom_minimum_size.x = 100
	th.add_child(_top_player_name)
	_top_mana = T.make_label("", 12, T.MANA)
	th.add_child(_top_mana)
	var sep3 := _vsep()
	th.add_child(sep3)
	_top_cmd = T.make_label("", 12, T.RED)
	th.add_child(_top_cmd)
	var spring := Control.new()
	spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(spring)
	var zoom_lbl := T.make_label("缩放", 10, T.TEXT_FAINT)
	zoom_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(zoom_lbl)
	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = 0.5
	_zoom_slider.max_value = 1.95
	_zoom_slider.step = 0.01
	_zoom_slider.value = 1.0
	_zoom_slider.custom_minimum_size = Vector2(110, 14)
	_zoom_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_zoom_slider.value_changed.connect(func(v: float):
		if not is_inside_tree(): return
		_zoom_at(_map_window.get_global_rect().get_center(),v,true))
	th.add_child(_zoom_slider)
	var whole := S.button(th,"全图",false,13)
	whole.custom_minimum_size.x=58
	whole.pressed.connect(_fit_map)
	var help_btn := T.make_button("操作说明", func():
		_help_panel.reset_size()
		_help_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_help_panel.visible = not _help_panel.visible, T.GOLD_DIM, T.TEXT_DIM, 11, 26.0)
	th.add_child(help_btn)

	# ── 右侧栏（战况 + 战报）
	_sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_sidebar_scroll)
	_side_column = VBoxContainer.new()
	_side_column.add_theme_constant_override("separation",6)
	_side_column.size_flags_horizontal = SIZE_EXPAND_FILL
	_sidebar_scroll.add_child(_side_column)
	_vessel_panel = PanelContainer.new()
	_vessel_panel.add_theme_stylebox_override("panel", T.panel(8.0, Color("#1c1608"), T.GOLD, 1, 8, 0.9))
	_side_column.add_child(_vessel_panel)
	_vessel_label = T.make_label("小圣杯：未现世", 11, T.GOLD_BRT)
	_vessel_panel.add_child(_vessel_label)
	var battle_title := T.make_label("战 况", 12, T.GOLD)
	_side_column.add_child(battle_title)
	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 6)
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_column.add_child(_cards_box)
	var log_title := T.make_label("战 报", 12, T.GOLD)
	_side_column.add_child(log_title)
	_log_scroll = ScrollContainer.new()
	_log_scroll.custom_minimum_size = Vector2(0, 132)
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var log_bg := PanelContainer.new()
	log_bg.add_theme_stylebox_override("panel", T.inset(6.0))
	log_bg.size_flags_horizontal = SIZE_EXPAND_FILL
	_log_scroll.add_child(log_bg)
	_log_panel = VBoxContainer.new()
	_log_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_bg.add_child(_log_panel)
	_side_column.add_child(_log_scroll)

	# ── 底部操作栏（避开右侧栏）
	_move_bar = HBoxContainer.new()
	_move_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_move_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_move_bar.offset_left = 12.0
	_move_bar.offset_right = -274.0
	_move_bar.offset_top = -46.0
	_move_bar.offset_bottom = -10.0
	add_child(_move_bar)
	_action_bar = HBoxContainer.new()
	_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_action_bar.offset_left = 12.0
	_action_bar.offset_right = -274.0
	_action_bar.offset_top = -46.0
	_action_bar.offset_bottom = -10.0
	_action_bar.add_theme_constant_override("separation", 8)
	_move_bar.add_theme_constant_override("separation", 8)
	add_child(_action_bar)

	_hint_label = T.make_label("", 12, T.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_left = 12.0
	_hint_label.offset_right = -274.0
	_hint_label.offset_top = -70.0
	_hint_label.offset_bottom = -50.0
	_hint_label.add_theme_stylebox_override("normal",S.flat(Color("#07172deb"),S.LINE,1,6))
	_hint_label.clip_text = true
	add_child(_hint_label)
	_cancel_btn = S.button(self,"取消",false,13)
	_cancel_btn.pressed.connect(_cancel)

	# ── 目标追踪条（顶栏下方）
	_goal_panel = PanelContainer.new()
	_goal_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_goal_panel.anchor_left = 0.0
	_goal_panel.anchor_right = 1.0
	_goal_panel.offset_top = 50.0
	_goal_panel.offset_bottom = 72.0
	_goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_panel.add_theme_stylebox_override("panel", T.panel(8.0, Color("#1c1608"), T.GOLD_DIM, 1, 8, 0.85))
	add_child(_goal_panel)
	_goal_label = T.make_label("", 12, T.GOLD_BRT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_panel.add_child(_goal_label)

	# ── 横幅（夜/事件宣告）
	_banner_box = VBoxContainer.new()
	_banner_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_box.anchor_left = 0.0
	_banner_box.anchor_right = 1.0
	_banner_box.offset_top = 90.0
	_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_box.add_theme_constant_override("separation", 4)
	_banner_box.modulate.a = 0.0
	_banner_box.visible = false
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_box)
	_banner_title = T.make_label("", 34, T.GOLD_BRT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_title.add_theme_constant_override("outline_size", 4)
	_banner_box.add_child(_banner_title)
	_banner_sub = T.make_label("", 13, T.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_box.add_child(_banner_sub)

	# ── 信息悬浮卡
	_tooltip = PanelContainer.new()
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_theme_stylebox_override("panel", T.panel(10.0, Color("#0b0e1c"), T.GOLD_DIM, 1, 8, 0.96))
	_tooltip.z_index = 40
	add_child(_tooltip)
	_tooltip_box = VBoxContainer.new()
	_tooltip_box.add_theme_constant_override("separation", 2)
	_tooltip.add_child(_tooltip_box)

	# ── 技能选择浮层
	_skill_panel = PanelContainer.new()
	_skill_panel.visible = false
	_skill_panel.set_anchors_preset(Control.PRESET_CENTER)
	_skill_panel.add_theme_stylebox_override("panel", T.panel(14.0, T.PANEL, T.GOLD, 2, 12, 0.97))
	_skill_panel.z_index = 30
	add_child(_skill_panel)
	_skill_list = VBoxContainer.new()
	_skill_list.add_theme_constant_override("separation", 5)
	_skill_panel.add_child(_skill_list)

	# ── 操作说明浮层
	_help_panel = PanelContainer.new()
	_help_panel.visible = false
	_help_panel.set_anchors_preset(Control.PRESET_CENTER)
	_help_panel.add_theme_stylebox_override("panel", T.panel(16.0, T.PANEL, T.GOLD, 1, 12, 0.98))
	_help_panel.z_index = 50
	add_child(_help_panel)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	_help_panel.add_child(hv)
	hv.add_child(T.make_label("操作说明", 16, T.GOLD_BRT))
	for line in [
		"拖动平移，双指或滚轮缩放。全图可复位。",
		"移动阶段：点击己方棋子 → 点击绿光格",
		"点击结束移动或按空格。长按可查看详情。",
		"行动阶段：攻击需猜拳攻门，可注魔 / 侦察 / 占领阵地",
		"悬停任意格子或棋子可查看详情与攻击预检",
	]:
		hv.add_child(T.make_label(line, 12, T.TEXT_DIM))
	hv.add_child(T.make_button("关闭", func(): _help_panel.visible = false, T.GOLD_DIM, T.TEXT_DIM, 12, 28.0))

	# ── 猜拳弹窗
	_rps_modal = load("res://scenes/hgw/rps_modal.gd").new()
	_rps_modal.visible = false
	_rps_modal.set_anchors_preset(Control.PRESET_CENTER)
	_rps_modal.gesture_selected.connect(_on_rps_gesture)
	_rps_modal.z_index = 60
	add_child(_rps_modal)

func _vsep() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(1, 14)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c

# ── 顶栏刷新 ─────────────────────────────────────────────────────────────────
func _refresh_top() -> void:
	var pid := _gm.get_current_player_id()
	var p := _gm.get_player(pid)
	if p == null or _gm.get_phase() == HGWGameManager.Phase.GAME_OVER:
		return
	_top_player_color.color = T.PLAYER_COLORS[pid % T.PLAYER_COLORS.size()]
	_top_player_name.text = "%s%s" % [p.player_name, "" if p.is_human else "（AI）"]
	_top_mana.text = "● %d" % p.mana
	var cs := ""
	for i in range(3):
		cs += "◆" if i < p.command_spells else "◇"
	_top_cmd.text = cs
	if _gm.is_night_reveal():
		_top_cmd.text = cs + "　侦察活跃"
	else:
		_top_cmd.text = cs
	var phase_text := ""
	var phase_col := T.GOLD
	match _gm.get_phase():
		HGWGameManager.Phase.MOVE:
			phase_text = "移动阶段"
			phase_col = T.LEY
		HGWGameManager.Phase.ACTION:
			phase_text = "行动阶段"
			phase_col = T.GOLD
		_:
			phase_text = "结算"
			phase_col = T.TEXT_DIM
	_top_phase_text.text = phase_text
	_top_phase_dot.color = phase_col

# ── 目标追踪条 ───────────────────────────────────────────────────────────────
func _refresh_goal() -> void:
	if _goal_label == null:
		return
	var vessel: Dictionary = _gm.get_vessel()
	var txt := ""
	match vessel.get("state"):
		"hidden":
			txt = "小圣杯将于第 %d 夜现世 · 或首次有御主败北后提前现世" % _gm.get_vessel_night()
		"at_church":
			txt = "★ 小圣杯已现世 — 任意御主踏入教会即可取得，送抵中央台座即胜"
		"on_ground":
			txt = "★ 小圣杯遗落城中（金色光点）— 御主踏入即可拾取"
		"carried":
			var carrier: int = vessel.get("carrier")
			if carrier == 0:
				txt = "★ 你持有小圣杯 — 御主前往中央台座即获胜利（被命中会掉落！）"
			else:
				txt = "★ %s 持有小圣杯 — 截杀其御主使其掉落，或抢先送抵台座" % _pname(carrier)
	_goal_label.text = txt
	_goal_panel.visible = txt != ""

# ── 开局战术简报 ─────────────────────────────────────────────────────────────
func _show_intro() -> void:
	_intro = ColorRect.new()
	_intro.name = "Briefing"
	_intro.color = Color("#040f21b8")
	_intro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_intro.z_index = 70
	add_child(_intro)
	var panel := S.panel(_intro,Color("#0e1e38fc"),S.GOLD)
	panel.set_anchors_preset(PRESET_CENTER)
	panel.size = Vector2(632,380)
	panel.position = (size-panel.size)*.5
	var body := VBoxContainer.new()
	panel.add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,22)
	body.add_theme_constant_override("separation",10)
	S.label(body,"冬木战棋   /   战术简报",23,S.GOLD,700).custom_minimum_size.y = 37
	var rows := [
		["夺杯","第 %d 夜或首次败北后，小圣杯在教会现世。御主取杯后送到中央台座即可获胜，被命中会掉落。" % _gm.get_vessel_night()],
		["生存","御主和从者各能移动一次。任一阵亡即出局。击败所有对手也是胜利。"],
		["出手","从者通过猜拳发动攻击，平手擦伤。御主能注魔和侦察。教会附近停战，龙脉回复魔力。"],
		["操作","点选棋子再点亮格。拖动平移，双指或滚轮缩放，长按查看详情。"]
	]
	for pair in rows:
		var row := HBoxContainer.new()
		body.add_child(row)
		S.label(row,pair[0],15,S.JADE,700).custom_minimum_size=Vector2(58,48)
		var words := S.label(row,pair[1],14,S.IVORY)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.clip_text=false
		words.size_flags_horizontal = SIZE_EXPAND_FILL
	var start := S.button(body,"进入战场",true,17)
	start.name = "Begin"
	start.custom_minimum_size.y = 46
	start.pressed.connect(func():
		_intro.queue_free()
		_banner("第 1 夜","冬木市",T.GOLD_BRT))

func _exit_board() -> void:
	SceneManager.go_to("res://scenes/main_menu.tscn")

## 本地玩家（单人局=玩家0）视角的单位：从者真名对自己始终可见
func _is_local(u: HGWGameManager.GWUnit) -> bool:
	return u.owner_id == 0

## 行动阶段：普攻射程内是否存在可攻击目标（按钮提示用）
func _has_attack_target(pid: int) -> bool:
	var sv := _gm.get_unit(pid, HGWGameManager.UnitKind.SERVANT)
	if sv == null or sv.hp <= 0:
		return false
	var rng_range: int = sv.atk_range
	if _gm.get_cell(sv.q, sv.r) != null and _gm.get_cell(sv.q, sv.r).terrain == HGWMapGenerator.Terrain.HIGHLAND:
		rng_range += 1
	for other in _gm.get_alive_players():
		if other.player_id == pid:
			continue
		for pair in [[other.master, HGWGameManager.UnitKind.MASTER], [other.servant, HGWGameManager.UnitKind.SERVANT]]:
			var u: HGWGameManager.GWUnit = pair[0]
			if u.hp <= 0:
				continue
			if u.kind == HGWGameManager.UnitKind.MASTER and Vector2i(u.q, u.r) == _gm.get_church_pos():
				continue
			if _is_stealthed(u) and HGWMapGenerator.hex_distance(sv.q, sv.r, u.q, u.r) > 1:
				continue
			if HGWMapGenerator.hex_distance(sv.q, sv.r, u.q, u.r) <= rng_range:
				return true
	return false

# ── 底部操作栏 ───────────────────────────────────────────────────────────────
func _refresh_bars() -> void:
	_move_bar.visible=_gm.get_phase()==HGWGameManager.Phase.MOVE
	_action_bar.visible=_gm.get_phase()==HGWGameManager.Phase.ACTION
	for bar in [_move_bar,_action_bar]:
		for c in bar.get_children():
			bar.remove_child(c)
			c.queue_free()
	var pid := _gm.get_current_player_id()
	var p := _gm.get_player(pid)
	if p == null or _gm.get_phase() == HGWGameManager.Phase.GAME_OVER:
		return
	var human := p.is_human
	if _gm.get_phase() == HGWGameManager.Phase.MOVE:
		if human:
			var both_moved := p.servant.moved and p.master.moved
			for u in [p.servant,p.master]:
				var role := "从者" if u==p.servant else "御主"
				var b := S.button(_move_bar,role+"   ·   "+("已动" if u.moved else "定位"),false,14)
				b.custom_minimum_size.x=133
				b.pressed.connect(func():
					_focus_unit(u)
					_handle_click(_map_window.get_global_rect().get_center()))
			var finish := S.button(_move_bar,"结束移动" if not both_moved else "进入行动",true)
			finish.custom_minimum_size.x = 144
			finish.pressed.connect(func():
				_clear_selection()
				_gm.end_move_phase(pid))
		else:
			_move_bar.add_child(T.make_label("AI 思考中…", 12, T.TEXT_FAINT))
	elif _gm.get_phase() == HGWGameManager.Phase.ACTION and human and not p.acted:
		var attack := S.button(_action_bar,"攻击技能",_has_attack_target(pid),13)
		attack.pressed.connect(_open_skill_menu.bind(true))
		S.button(_action_bar,"自身技能",false,13).pressed.connect(_open_skill_menu.bind(false))
		S.button(_action_bar,"注魔 +2",false,13).pressed.connect(func():
			if not _gm.submit_inject(pid): _hint_label.text = "从者须在御主 2 格内")
		S.button(_action_bar,"侦察",false,13).pressed.connect(func():
			if not _gm.submit_recon(pid): _hint_label.text = "暂时无法侦察")
		S.button(_action_bar,"占领阵地",false,13).pressed.connect(func():
			if not _gm.submit_claim(pid): _hint_label.text = "请先抵达阵地，并保留 3 点魔力")
		if p.command_spells>0 and not p.cs_used_this_night:
			S.button(_action_bar,"令咒",false,13).pressed.connect(_command_menu.bind(pid))
		S.button(_action_bar,"结束回合",false,13).pressed.connect(func(): _gm.submit_pass(pid))
		for b in _action_bar.get_children():
			b.size_flags_horizontal = SIZE_EXPAND_FILL
	else:
		_action_bar.add_child(T.make_label("本夜行动已完成", 12, T.TEXT_FAINT))

# ── 玩家卡 ───────────────────────────────────────────────────────────────────
func _refresh_cards() -> void:
	for c in _cards_box.get_children():
		c.queue_free()
	var vessel: Dictionary = _gm.get_vessel()
	match vessel.get("state"):
		"at_church": _vessel_label.text = "小圣杯：教会现世 — 御主踏入即取得"
		"on_ground": _vessel_label.text = "小圣杯：遗落在城中（金色光点）"
		"carried": _vessel_label.text = "小圣杯：%s 携带中 — 护送至台座！" % _pname(vessel.get("carrier"))
		_: _vessel_label.text = "小圣杯：尚未现世"
	for p in _gm.get_all_players():
		var col: Color = T.PLAYER_COLORS[p.player_id % T.PLAYER_COLORS.size()]
		var is_current := p.player_id == _gm.get_current_player_id() and _gm.get_phase() != HGWGameManager.Phase.GAME_OVER
		var card := PanelContainer.new()
		var border := col if is_current else Color(col.r, col.g, col.b, 0.4)
		var bstyle := T.panel(8.0, Color("#12152a"), border, 2 if is_current else 1, 8, 0.94)
		if not p.alive:
			bstyle = T.panel(8.0, Color("#0d0f1c"), Color("#2a2a35", 1), 1, 8, 0.8)
		card.add_theme_stylebox_override("panel", bstyle)
		_cards_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)
		# 头像
		var tex := _portrait_of(p.servant) if p.servant.revealed or p.player_id==0 else null
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.custom_minimum_size = Vector2(44, 44)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			hb.add_child(tr)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		# 名字 + 令咒
		var cs := ""
		for i in range(3):
			cs += "◆" if i < p.command_spells else "◇"
		var name_row := HBoxContainer.new()
		vb.add_child(name_row)
		var dim := T.TEXT_FAINT if not p.alive else (col if p.is_human else T.TEXT)
		var name_l := T.make_label(p.player_name + ("（败北）" if not p.alive else ""), 12, dim)
		name_row.add_child(name_l)
		var name_spring := Control.new()
		name_spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(name_spring)
		name_row.add_child(T.make_label(cs, 11, T.RED if p.command_spells > 0 else T.TEXT_FAINT))
		# 职阶 + 从者真名（己方对自己始终可见真名）
		var class_col: Color = T.CLASS_COLORS.get(p.servant.char_class, T.TEXT_DIM)
		var sv := p.servant
		var known := sv.revealed or p.player_id == 0
		var sn := (sv.char_name if known else "？？？") if sv.char_id != "" else "—"
		var l2 := T.make_label("%s · %s" % [HGWTheme.CLASS_NAMES.get(sv.char_class, sv.char_class), sn], 10, class_col if known else T.TEXT_DIM)
		vb.add_child(l2)
		# 从者 HP 条
		var hp_row := HBoxContainer.new()
		hp_row.add_theme_constant_override("separation", 4)
		vb.add_child(hp_row)
		hp_row.add_child(T.make_label("从", 9, T.TEXT_FAINT))
		var hp_bar := HpBar.new()
		hp_bar.ratio = clampf(sv.hp / sv.max_hp, 0.0, 1.0) if sv.max_hp > 0 else 0.0
		hp_bar.segs = int(sv.max_hp)
		hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_row.add_child(hp_bar)
		hp_row.add_child(T.make_label("%d" % int(sv.hp), 9, T.TEXT))
		# 御主 HP 菱形 + 魔力
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override("separation", 4)
		vb.add_child(mrow)
		mrow.add_child(T.make_label("主", 9, T.TEXT_FAINT))
		var md := ""
		for i in range(int(p.master.max_hp)):
			md += "◆" if i < int(p.master.hp) else "◇"
		mrow.add_child(T.make_label(md, 10, T.RED if p.master.hp <= 2 else Color("#e08080")))
		var mspring := Control.new()
		mspring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mrow.add_child(mspring)
		mrow.add_child(T.make_label("●%d" % p.mana, 10, T.MANA))

class HpBar:
	extends Control
	var ratio := 1.0
	var segs := 0
	func _init() -> void:
		custom_minimum_size = Vector2(40, 7)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.55))
		var col := HGWTheme.GREEN
		if ratio < 0.34:
			col = Color("#e05040")
		elif ratio < 0.67:
			col = Color("#e0b040")
		var w := maxf(0.0, (sz.x - 2.0) * ratio)
		if w > 0.0:
			draw_rect(Rect2(Vector2(1, 1), Vector2(w, sz.y - 2.0)), col)
		if segs > 1:
			for i in range(1, segs):
				var x: float = (sz.x - 2.0) * i / float(segs) + 1.0
				draw_line(Vector2(x, 0.5), Vector2(x, sz.y - 0.5), Color(0, 0, 0, 0.6), 1.0)

# ═════════════════════════════════════════════════════════════════════════════
# 技能菜单 / 瞄准

func _command_menu(pid: int) -> void:
	for child in _skill_list.get_children():
		_skill_list.remove_child(child)
		child.queue_free()
	S.label(_skill_list,"令咒   /   选择其一",18,S.GOLD,700)
	for pair in [["必胜之证",HGWGameManager.CSKind.FORTUNE_WON],["紧急召回",HGWGameManager.CSKind.RECALL],["魔力供给",HGWGameManager.CSKind.MANA_SUPPLY]]:
		var b := S.button(_skill_list,pair[0])
		b.custom_minimum_size = Vector2(343,43)
		b.pressed.connect(func():
			_skill_panel.hide()
			if not _gm.cast_command_spell(pid,pair[1]): _hint_label.text = "当前无法使用令咒"
			_refresh_bars())
	_close_skill_button()

func _close_skill_button() -> void:
	var close := S.button(_skill_list,"取消")
	close.custom_minimum_size.y = 40
	close.pressed.connect(_skill_panel.hide)
	_skill_panel.show()
	_skill_panel.reset_size()
	_skill_panel.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_MINSIZE)

func _open_skill_menu(is_attack: bool) -> void:
	for c in _skill_list.get_children():
		_skill_list.remove_child(c)
		c.queue_free()
	var pid := _gm.get_current_player_id()
	var skills: Array = _gm.get_attack_skills(pid) if is_attack else _gm.get_self_skills(pid)
	_skill_list.add_child(T.make_label("选择攻击技能" if is_attack else "选择自我技能", 15, T.GOLD_BRT))
	_skill_list.add_child(T.make_label("攻击技能含猜拳判定 · 职阶克制伤害 +1" if is_attack else "对自身发动的强化 / 治疗技能", 10, T.TEXT_FAINT))
	var options: Array = []
	if is_attack:
		options.append({"name": "普攻", "cost": 0, "range": _gm.get_unit(pid, HGWGameManager.UnitKind.SERVANT).atk_range, "damage": HGWGameManager.BASIC_ATTACK_DAMAGE, "_idx": -1})
	for i in range(skills.size()):
		var s: Dictionary = skills[i].duplicate()
		s["_idx"] = i
		options.append(s)
	var actor := _gm.get_player(pid)
	var cd := CharacterRegistry.get_character(actor.servant.char_id)
	for option: Dictionary in options:
		var tag := "%s    ·    %d 魔" % [option.name,option.cost]
		if option.has("damage"):
			tag += "    %d 伤    射程 %d" % [option.damage,option.range]
		if option.has("limited"):
			tag += "    剩余 %d 次" % (option.limited-int(actor.servant.skill_uses.get(option.name,0)))
		var reason := ""
		if is_attack:
			if actor.mana<option.cost: reason="魔力不足"
			elif actor.servant.paralyzed: reason="麻痹"
		else:
			reason = _gm.self_skill_issue(actor,option)
		var b := S.button(_skill_list,tag+("    "+reason if reason else ""),false,14)
		b.custom_minimum_size = Vector2(420,58)
		b.disabled = not reason.is_empty()
		b.icon = CityArt.winter(cd,option.name)
		b.expand_icon = true
		b.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.add_theme_constant_override("icon_max_width",50)
		b.pressed.connect(func():
			_skill_panel.hide()
			_begin_targeting(option))
	_close_skill_button()

func _begin_targeting(skill: Dictionary) -> void:
	var pid := _gm.get_current_player_id()
	var sv := _gm.get_unit(pid, HGWGameManager.UnitKind.SERVANT)
	_pending_skill = skill
	_pending_is_attack = skill.has("damage") or skill.get("name", "") == "普攻"
	_targets.clear()
	if _pending_is_attack:
		var rng_range: int = int(skill.get("range", sv.atk_range))
		if _gm.get_cell(sv.q, sv.r) != null and _gm.get_cell(sv.q, sv.r).terrain == HGWMapGenerator.Terrain.HIGHLAND:
			rng_range += 1
		for other in _gm.get_alive_players():
			if other.player_id == pid:
				continue
			for pair in [[other.master, HGWGameManager.UnitKind.MASTER], [other.servant, HGWGameManager.UnitKind.SERVANT]]:
				var u: HGWGameManager.GWUnit = pair[0]
				if u.hp <= 0:
					continue
				var dist := HGWMapGenerator.hex_distance(sv.q, sv.r, u.q, u.r)
				if u.kind == HGWGameManager.UnitKind.MASTER and Vector2i(u.q, u.r) == _gm.get_church_pos():
					continue
				if _is_stealthed(u) and dist > 1:
					continue
				if dist <= rng_range:
					_targets.append({"pid": other.player_id, "kind": pair[1]})
		_hint_label.text = "点红圈目标发动【%s】 · 长按预览或点取消" % skill.get("name", "")
		if _targets.is_empty():
			_hint_label.text = "射程内没有可攻击目标，请选择其他行动"
	else:
		_hint_label.text = "确认发动【%s】" % skill.get("name", "")
		if not _gm.submit_self_skill(pid, int(skill.get("_idx", -1))):
			_hint_label.text = _gm.self_skill_issue(_gm.get_player(pid),skill)
		_pending_skill = {}

func _is_stealthed(u: HGWGameManager.GWUnit) -> bool:
	if not u.is_servant() or _gm.is_night_reveal():
		return false
	var c = _gm.get_cell(u.q, u.r)
	return c != null and c.terrain == HGWMapGenerator.Terrain.FOREST

# ═════════════════════════════════════════════════════════════════════════════
# 猜拳

func _on_rps_needed(atk_pid: int, atk_kind: int, def_pid: int, def_kind: int) -> void:
	var atk_p := _gm.get_player(atk_pid)
	var def_p := _gm.get_player(def_pid)
	_rps_role = -1
	if atk_p != null and atk_p.is_human:
		_rps_role = 0
	elif def_p != null and def_p.is_human:
		_rps_role = 1
	if _rps_role >= 0:
		var an := _unit_display_name(atk_pid, atk_kind)
		var dn := _unit_display_name(def_pid, def_kind)
		var ac := T.PLAYER_COLORS[atk_pid % T.PLAYER_COLORS.size()]
		var dc := T.PLAYER_COLORS[def_pid % T.PLAYER_COLORS.size()]
		_rps_modal.show_for(an, dn, ac, dc)
	_top_phase_text.text = "猜拳攻门"
	_top_phase_dot.color = T.RED

func _unit_display_name(pid: int, kind: int) -> String:
	var u := _gm.get_unit(pid, kind)
	if u == null:
		return "?"
	if kind == HGWGameManager.UnitKind.MASTER:
		return "%s（御主）" % _pname(pid)
	return "%s（从者）" % (u.char_name if (u.revealed or _is_local(u)) else "？？？")

func _on_rps_gesture(gesture: int) -> void:
	match _rps_role:
		0: _gm.submit_attack_rps(gesture)
		1: _gm.submit_defend_rps(gesture)

# ═════════════════════════════════════════════════════════════════════════════
# 战斗演出

func _show_skill_art(pid: int, key: String) -> void:
	if SettingsManager.reduced_fx or key=="普攻":
		return
	var actor := _gm.get_player(pid)
	if not actor or not actor.servant:
		return
	var cd := CharacterRegistry.get_character(actor.servant.char_id)
	if cd:
		var art := CityArt.winter(cd,key) as AtlasTexture
		if art:
			var title: String = SkillArt.LABELS.get(key,key)
			add_child(SkillCutin.new(art,title,cd.character_name.get_slice("（",0),S.JADE,false))

func _on_combat(log: Dictionary) -> void:
	_show_skill_art(log.atk_pid,log.get("skill_name","普攻"))
	SFXManager.play("attack" if log.get("hit",false) else "dodge")
	_rps_modal.hide_modal()
	var atk_pid: int = log.get("atk_pid", -1)
	var def_pid: int = log.get("def_pid", -1)
	var atk_kind: int = log.get("atk_kind", HGWGameManager.UnitKind.SERVANT)
	var def_kind: int = log.get("def_kind", HGWGameManager.UnitKind.SERVANT)
	var atk := _gm.get_unit(atk_pid, atk_kind)
	var du := _gm.get_unit(def_pid, def_kind)
	var atk_name := _unit_display_name(atk_pid, atk_kind)
	var def_name := _unit_display_name(def_pid, def_kind)
	if log.get("hit", false):
		var dmg: int = log.get("damage", 0)
		var msg := "%s → %s：%s" % [atk_name, def_name, log.get("skill_name", "普攻")]
		if log.get("parried", false):
			msg += " · 被招架！反噬 1 伤"
		elif log.get("clone_broken", false):
			msg += " · 分身破碎"
		elif log.get("shield_broken", false):
			msg += " · 圣盾破碎"
		elif log.get("negated", "") == "invincible":
			msg += " · 无敌抵消"
		elif log.get("graze", false):
			msg += " · 擦伤 %d（同手势交锋，伤害减半）" % dmg
		elif dmg > 0:
			msg += " · 命中 %d 伤" % dmg
		else:
			msg += " · 命中（无伤）"
		_log(msg, T.RED if dmg > 0 else T.TEXT_DIM)
		if atk != null and du != null:
			_lunge_at(atk, du)
		if du != null:
			_hit_flash[du] = 0.32
			var anchor := _map_to_screen(_hex_to_pixel(du.q, du.r))
			if log.get("parried", false):
				_spawn_float(anchor, "招架！", T.LEY, 20)
			elif log.get("clone_broken", false):
				_spawn_float(anchor, "分身破碎", Color("#e8a050"), 18)
			elif log.get("shield_broken", false):
				_spawn_float(anchor, "圣盾破碎", T.MANA, 18)
			elif log.get("negated", "") == "invincible":
				_spawn_float(anchor, "无效", T.GOLD_BRT, 18)
			elif log.get("graze", false) and dmg > 0:
				_spawn_float(anchor, "-%d 擦伤" % dmg, Color("#e0b040"), 18)
			elif dmg > 0:
				_spawn_float(anchor, "-%d" % dmg, T.RED, 24)
				_shake = clampf(0.12 + 0.08 * dmg, 0.12, 0.4)
			else:
				_spawn_float(anchor, "0", T.TEXT_DIM, 18)
	else:
		var miss_tail := "（技能魔力已付）" if String(log.get("skill_name", "普攻")) != "普攻" else "（普攻不耗魔力）"
		_log("%s → %s：猜拳 Miss%s" % [atk_name, def_name, miss_tail], T.TEXT_FAINT)
		if du != null:
			_spawn_float(_map_to_screen(_hex_to_pixel(du.q, du.r)), "Miss", T.TEXT_FAINT, 18)
	_refresh_top()
	_refresh_cards()
	_refresh_bars()

func _lunge_at(atk: HGWGameManager.GWUnit, def: HGWGameManager.GWUnit) -> void:
	var dir := (_hex_to_pixel(def.q, def.r) - _hex_to_pixel(atk.q, atk.r)).normalized()
	_lunge[atk] = {"dir": dir, "t": 0.0}

func _spawn_float(screen_pos: Vector2, text: String, color: Color, font_size := 20) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.z_index = 45
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.position = screen_pos + Vector2(-20, -40)
	add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.85).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85).set_ease(Tween.EASE_IN)
	if font_size >= 22:
		lbl.pivot_offset = Vector2(20, 12)
		lbl.scale = Vector2(1.5, 1.5)
		tw.parallel().tween_property(lbl, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(lbl.queue_free)

func _on_eliminated(pid: int, reason: String) -> void:
	var why := "御主阵亡" if reason == "master_fallen" else "从者阵亡"
	_log("%s（%s）败北退出" % [_pname(pid), why], T.RED)
	_banner("%s 败北" % _pname(pid), why, Color("#e08080"))
	_refresh_cards()

func _on_game_over(winner_id: int, reason: String) -> void:
	var reason_text := ""
	var title := "战争终焉"
	match reason:
		"grail_reach":
			reason_text = "携小圣杯抵达大圣杯台座 · 圣杯降临"
			title = "圣 杯 降 临"
		"last_standing":
			reason_text = "最后的御主与从者 · 圣杯承认"
		_:
			reason_text = "圣杯拒绝了所有人"
	_log("战争结束：%s" % reason_text, T.GOLD_BRT)
	_show_game_over(winner_id, title, reason_text)

func _show_game_over(winner_id: int, title: String, reason_text: String) -> void:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.add_theme_stylebox_override("panel", T.panel(30.0, Color("#0e1020"), T.GOLD, 2, 14, 0.98))
	overlay.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var t1 := T.make_label(title, 30, T.GOLD_BRT, true, HORIZONTAL_ALIGNMENT_CENTER)
	t1.add_theme_constant_override("outline_size", 5)
	vb.add_child(t1)
	var wp := _gm.get_player(winner_id)
	var winner_txt := _pname(winner_id) if wp != null else "无"
	var t2 := T.make_label("胜者　%s" % winner_txt, 17, T.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(t2)
	var t3 := T.make_label(reason_text, 12, T.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(t3)
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(btn_row)
	btn_row.add_child(T.make_button("再 来 一 局", func(): get_tree().reload_current_scene(), T.GOLD, T.GOLD_BRT, 15, 40.0))
	btn_row.add_child(T.make_button("返回主菜单", func(): SceneManager.go_to("res://scenes/main_menu.tscn"), T.GOLD_DIM, T.TEXT_DIM, 13, 40.0))
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.9, 0.9)
	await get_tree().process_frame
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.pivot_offset = panel.size / 2.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.6)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ── 日志 ─────────────────────────────────────────────────────────────────────
func _log(text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(205, 0)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", color)
	_log_panel.add_child(lbl)
	while _log_panel.get_child_count() > 60:
		var old := _log_panel.get_child(0)
		_log_panel.remove_child(old)
		old.queue_free()
	await get_tree().process_frame
	var vbar := _log_scroll.get_v_scroll_bar()
	if vbar:
		_log_scroll.scroll_vertical = int(vbar.max_value)

# ── 横幅 ─────────────────────────────────────────────────────────────────────
func _banner(title: String, sub := "", color := T.GOLD_BRT) -> void:
	_banner_queue.append({"t": title, "s": sub, "c": color})
	_try_next_banner()

func _try_next_banner() -> void:
	if _banner_busy or _banner_queue.is_empty():
		return
	_banner_busy = true
	var b: Dictionary = _banner_queue.pop_front()
	_banner_title.text = b["t"]
	_banner_title.add_theme_color_override("font_color", b["c"])
	_banner_sub.text = b["s"]
	_banner_box.modulate.a = 0.0
	_banner_box.scale = Vector2(0.96, 0.96)
	_banner_box.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_banner_box, "modulate:a", 1.0, 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(_banner_box, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.5)
	tw.tween_property(_banner_box, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		_banner_box.visible = false
		_banner_busy = false
		_try_next_banner())

# ═════════════════════════════════════════════════════════════════════════════
# 每帧驱动

func _process(delta: float) -> void:
	_touch.poll()
	delta *= SettingsManager.anim_speed
	_time += delta
	# 单位移动插值
	var done_units: Array = []
	for u: HGWGameManager.GWUnit in _unit_anim:
		var a: Dictionary = _unit_anim[u]
		a["t"] = a.get("t", 0.0) + delta / a.get("dur", 0.22)
		if a["t"] >= 1.0:
			done_units.append(u)
	for u in done_units:
		_unit_anim.erase(u)
	# 冲刺 / 受击
	var done_lunge: Array = []
	for u: HGWGameManager.GWUnit in _lunge:
		var l: Dictionary = _lunge[u]
		l["t"] = l.get("t", 0.0) + delta / 0.18
		if l["t"] >= 1.0:
			done_lunge.append(u)
	for u in done_lunge:
		_lunge.erase(u)
	var done_flash: Array = []
	for u: HGWGameManager.GWUnit in _hit_flash:
		_hit_flash[u] = _hit_flash[u] - delta
		if _hit_flash[u] <= 0.0:
			done_flash.append(u)
	for u in done_flash:
		_hit_flash.erase(u)
	# 震屏（仅改 transform，不触发重绘）
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 0.9)
	_sync_map()
	if not SettingsManager.reduced_fx and _shake>0:
		_map_space.position += Vector2(sin(_time*57),cos(_time*71))*_shake*8.0
	if _terrain_dirty:
		_terrain_layer.queue_redraw()
		_terrain_dirty = false
	(_bg_layer as DrawLayer).queue_redraw()
	(_overlay_layer as DrawLayer).queue_redraw()
	(_unit_layer as DrawLayer).queue_redraw()

# ═════════════════════════════════════════════════════════════════════════════
# 输入

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_intro) or _rps_modal.visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT):
		_cancel()
		return
	if _skill_panel.visible or _help_panel.visible:
		return
	if _touch.handle(event,_map_window.get_global_rect()):
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and not OS.has_feature("mobile"):
		if _map_window.get_global_rect().has_point(event.position):
			_update_hover(event.position)
		else:
			_hide_tooltip()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
		var pid := _gm.get_current_player_id()
		var p := _gm.get_player(pid)
		if _gm.get_phase()==HGWGameManager.Phase.MOVE and p and p.is_human:
			_clear_selection()
			_gm.end_move_phase(pid)

func _cancel() -> void:
	if _help_panel.visible:
		_help_panel.visible = false
		return
	if _skill_panel.visible:
		_skill_panel.visible = false
		return
	_clear_selection()

func _clear_selection() -> void:
	_selected_kind = -1
	_reachable.clear()
	_pending_skill = {}
	_targets.clear()
	_skill_panel.visible = false
	if _gm.get_phase() == HGWGameManager.Phase.MOVE:
		_hint_label.text = "点己方棋子或下方定位按钮，移动完成后选择结束移动"

func _zoom_at(screen_point: Vector2, new_zoom: float, from_slider := false) -> void:
	new_zoom = clampf(new_zoom,_fit_scale,1.95)
	var local := (screen_point - _map_pos) / _zoom
	_zoom = new_zoom
	_map_pos = screen_point - local * _zoom
	_clamp_map()
	if not from_slider and is_instance_valid(_zoom_slider):
		_zoom_slider.set_value_no_signal(_zoom)

func _handle_click(screen_pos: Vector2) -> void:
	if _gm.get_phase() == HGWGameManager.Phase.GAME_OVER:
		return
	if _skill_panel.visible:
		_skill_panel.visible = false
		return
	var pid := _gm.get_current_player_id()
	var p := _gm.get_player(pid)
	if p == null or not p.is_human:
		return
	var hex := _screen_to_hex(screen_pos)
	# 行动阶段：攻击目标选择
	if _gm.get_phase() == HGWGameManager.Phase.ACTION and not _pending_skill.is_empty() and _pending_is_attack:
		for t in _targets:
			var tu := _gm.get_unit(t["pid"], t["kind"])
			if tu != null and tu.q == hex.x and tu.r == hex.y:
				if not _gm.submit_attack(pid, int(_pending_skill.get("_idx", -1)), t["pid"], t["kind"]):
					_hint_label.text = "该目标受庇护或不满足条件，未扣除魔力"
					return
				_pending_skill = {}
				_targets.clear()
				_hint_label.text = ""
				return
	# 移动阶段：选择己方单位 / 移动
	if _gm.get_phase() == HGWGameManager.Phase.MOVE:
		if hex == Vector2i(p.servant.q, p.servant.r) and not p.servant.moved and p.servant.paralyzed == 0:
			_selected_kind = HGWGameManager.UnitKind.SERVANT
			_reachable = _gm.get_reachable_cells(p.servant)
			_hint_label.text = "从者移动 · 点击绿光格 · 点取消可退出"
			return
		if hex == Vector2i(p.master.q, p.master.r) and not p.master.moved and p.master.paralyzed == 0:
			_selected_kind = HGWGameManager.UnitKind.MASTER
			_reachable = _gm.get_reachable_cells(p.master)
			_hint_label.text = "御主移动 · 点击绿光格 · 点取消可退出"
			return
		if _selected_kind >= 0 and _reachable.has(hex):
			_gm.submit_move(pid, _selected_kind, hex.x, hex.y)
			_reachable.clear()
			_selected_kind = -1
			if p.servant.moved and p.master.moved:
				_hint_label.text = "两枚棋子均已移动 · 空格或「结束移动」进入行动阶段"
			else:
				_hint_label.text = "剩余棋子仍可移动 · 完成后点结束移动"

func _update_hover(screen_pos: Vector2) -> void:
	if _gm == null or _gm.get_phase() == HGWGameManager.Phase.GAME_OVER:
		return
	var hex := _screen_to_hex(screen_pos)
	_hover_hex = hex
	_build_tooltip(hex, screen_pos)

func _hide_tooltip() -> void:
	_tooltip.visible = false
	_tooltip_key = ""

# ═════════════════════════════════════════════════════════════════════════════
# 信息悬浮卡（泰拉瑞亚式 hover 详情 + 攻击预检）

func _unit_at_hex(hex: Vector2i) -> HGWGameManager.GWUnit:
	for p in _gm.get_all_players():
		if not p.alive:
			continue
		if p.servant.hp > 0 and Vector2i(p.servant.q, p.servant.r) == hex:
			return p.servant
		if p.master.hp > 0 and Vector2i(p.master.q, p.master.r) == hex:
			return p.master
	return null

func _build_tooltip(hex: Vector2i, screen_pos: Vector2) -> void:
	var key := ""
	var unit := _unit_at_hex(hex)
	if unit != null:
		key = "u%d_%d_%d" % [unit.owner_id, unit.kind, int(unit.hp)]
		if _targets.any(func(t): return t["pid"] == unit.owner_id and t["kind"] == unit.kind):
			key += "_atk"
		if key == _tooltip_key:
			_follow_tooltip(screen_pos)
			return
		_tooltip_key = key
		_fill_unit_tooltip(unit)
	elif _gm.get_map_cells().has(hex):
		var c = _gm.get_map_cells()[hex]
		key = "c%d_%d_%s" % [hex.x, hex.y, str(c.is_leyline) + str(c.is_landmark)]
		if key == _tooltip_key:
			_follow_tooltip(screen_pos)
			return
		_tooltip_key = key
		_fill_cell_tooltip(hex, c)
	else:
		_hide_tooltip()
		return
	_tooltip.visible = true
	_tooltip.reset_size()
	_follow_tooltip(screen_pos)

func _fill_unit_tooltip(unit: HGWGameManager.GWUnit) -> void:
	for c in _tooltip_box.get_children():
		c.queue_free()
	var p := _gm.get_player(unit.owner_id)
	var col: Color = T.PLAYER_COLORS[unit.owner_id % T.PLAYER_COLORS.size()]
	var title := ""
	if unit.kind == HGWGameManager.UnitKind.MASTER:
		title = "%s 的御主" % (p.player_name if p != null else "?")
	else:
		title = unit.char_name if unit.revealed else "？？？"
	_tooltip_box.add_child(T.make_label(title, 14, col))
	if unit.is_servant():
		var cn: String = HGWTheme.CLASS_NAMES.get(unit.char_class, unit.char_class)
		if unit.revealed:
			_tooltip_box.add_child(T.make_label("职阶 %s（%s）" % [cn, unit.char_class], 10, T.CLASS_COLORS.get(unit.char_class, T.TEXT_DIM)))
		else:
			_tooltip_box.add_child(T.make_label("真名未揭示 · 职阶 %s" % cn, 10, T.CLASS_COLORS.get(unit.char_class, T.TEXT_DIM)))
	_tooltip_box.add_child(T.make_label("HP %d / %d" % [int(unit.hp), int(unit.max_hp)], 11, T.GREEN if unit.hp > unit.max_hp * 0.35 else T.RED))
	if unit.is_servant():
		_tooltip_box.add_child(T.make_label("移动 %d · 射程 %d" % [unit.move, unit.atk_range], 10, T.TEXT_DIM))
	# 状态
	var status := ""
	if unit.shield: status += "圣盾 "
	if unit.clone > 0: status += "分身×%d " % unit.clone
	if unit.paralyzed > 0: status += "麻痹×%d " % unit.paralyzed
	if unit.invincible > 0: status += "无敌×%d " % unit.invincible
	if unit.counter_ready: status += "招架就绪 "
	if unit.bell > 0: status += "钟×%d " % unit.bell
	if Vector2i(unit.q, unit.r) == _gm.get_church_pos() and unit.kind == HGWGameManager.UnitKind.MASTER:
		status += "教会庇护 "
	if status != "":
		_tooltip_box.add_child(T.make_label(status.strip_edges(), 10, T.GOLD))
	# 攻击预检
	if _targets.any(func(t): return t["pid"] == unit.owner_id and t["kind"] == unit.kind) and not _pending_skill.is_empty():
		_tooltip_box.add_child(_hline())
		_fill_attack_preview(unit)

func _fill_attack_preview(def: HGWGameManager.GWUnit) -> void:
	var pid := _gm.get_current_player_id()
	var sv := _gm.get_unit(pid, HGWGameManager.UnitKind.SERVANT)
	var skill: Dictionary = _pending_skill
	_tooltip_box.add_child(T.make_label("▍攻击预检 · %s" % skill.get("name", "普攻"), 12, T.RED))
	var dmg := int(skill.get("damage", 1))
	var notes: Array[String] = []
	if def.is_servant():
		var aff := GrailWarKits.affinity_bonus(sv.char_class, def.char_class)
		dmg += aff
		if aff > 0:
			notes.append("职阶克制 +1")
	if sv.empower > 0:
		dmg += sv.empower
		notes.append("强化 +1")
	var def_p := _gm.get_player(def.owner_id)
	if def_p != null and def_p.claimed_landmark != Vector2i(9999, 9999):
		if HGWMapGenerator.hex_distance(def.q, def.r, def_p.claimed_landmark.x, def_p.claimed_landmark.y) <= 2:
			dmg -= 1
			notes.append("阵地结界 -1")
	dmg = maxi(0, dmg)
	_tooltip_box.add_child(T.make_label("预计伤害 %d　·　命中需猜拳获胜" % dmg, 11, T.TEXT))
	if not notes.is_empty():
		_tooltip_box.add_child(T.make_label("　".join(PackedStringArray(notes)), 10, T.GOLD))

func _fill_cell_tooltip(hex: Vector2i, c) -> void:
	for ch in _tooltip_box.get_children():
		ch.queue_free()
	var title := ""
	var desc := ""
	if c.is_church:
		title = "冬木教会"
		desc = "3 格中立区（区内不可发起攻击）\n御主驻留：受庇护不可被选为目标 · 回合 +1 魔力\n令咒继承处"
	elif c.terrain == HGWMapGenerator.Terrain.GRAIL:
		title = "大圣杯台座"
		desc = "携小圣杯的御主抵达此处即获最终胜利"
	elif c.is_landmark:
		title = c.landmark_name
		var claims: Dictionary = _gm.get_landmark_claims()
		var owner: int = claims.get(hex, -1)
		if owner >= 0:
			desc = "阵地地标 · %s 已降下结界\n2 格内其单位受创 -1 · 攻击此格可击破" % _pname(owner)
		else:
			desc = "阵地地标 · 从者驻留花 3 魔力「降下结界」\n我方单位于 2 格内受创 -1"
	elif c.is_leyline:
		title = "龙脉"
		desc = "单位驻留：回合结束 +1 魔力"
	elif c.terrain == HGWMapGenerator.Terrain.FOREST:
		title = "树丛"
		desc = "气配遮断：敌方需贴身（1 格）才能锁定"
	elif c.terrain == HGWMapGenerator.Terrain.HIGHLAND:
		title = "高地"
		desc = "从者攻击射程 +1"
	elif c.terrain == HGWMapGenerator.Terrain.MOUNTAIN:
		title = "街区建筑"
		desc = "不可通行"
	elif c.is_bridge:
		title = "未远川大桥"
		desc = "跨越未远川的咽喉要道"
	elif c.is_road:
		title = "街道"
		desc = "石板路"
	elif c.is_void:
		title = "未远川"
		desc = "河带 · 不可通行"
	elif c.terrain == HGWMapGenerator.Terrain.PLAIN:
		title = "草地"
		desc = ""
	if title == "":
		_hide_tooltip()
		return
	_tooltip_box.add_child(T.make_label(title, 13, T.GOLD))
	if desc != "":
		for line in desc.split("\n"):
			_tooltip_box.add_child(T.make_label(line, 10, T.TEXT_DIM))

func _hline() -> Control:
	var hr := ColorRect.new()
	hr.color = Color(T.GOLD_DIM.r, T.GOLD_DIM.g, T.GOLD_DIM.b, 0.5)
	hr.custom_minimum_size = Vector2(150, 1)
	return hr

func _follow_tooltip(screen_pos: Vector2) -> void:
	if not _tooltip.visible:
		return
	await get_tree().process_frame
	if not is_instance_valid(_tooltip):
		return
	var sz := _tooltip.size
	var vp := get_viewport().get_visible_rect().size
	var pos := screen_pos + Vector2(18, 18)
	pos.x = clampf(pos.x, 8.0, vp.x - sz.x - 8.0)
	pos.y = clampf(pos.y, 8.0, vp.y - sz.y - 8.0)
	_tooltip.position = pos

# ═════════════════════════════════════════════════════════════════════════════
# 六边形数学 / 坐标

func _hex_to_pixel(q: int, r: int) -> Vector2:
	return Vector2(HEX * (sqrt(3.0) * q + sqrt(3.0) / 2.0 * r), HEX * 1.5 * r)

func _map_to_screen(local: Vector2) -> Vector2:
	return _map_space.get_global_transform() * local

func _screen_to_hex(screen: Vector2) -> Vector2i:
	var world := _map_space.get_global_transform().affine_inverse() * screen
	var q: float = (sqrt(3.0) / 3.0 * world.x - 1.0 / 3.0 * world.y) / HEX
	var r: float = (2.0 / 3.0 * world.y) / HEX
	var s: float = -q - r
	var rq := roundi(q)
	var rr := roundi(r)
	var rs := roundi(s)
	if abs(rq - q) > abs(rr - r) and abs(rq - q) > abs(rs - s):
		rq = -rr - rs
	elif abs(rr - r) > abs(rs - s):
		rr = -rq - rs
	return Vector2i(rq, rr)

func _hex_pts(cx: float, cy: float, sz: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var rad := deg_to_rad(60.0 * float(i) - 30.0)
		pts.append(Vector2(cx + sz * cos(rad), cy + sz * sin(rad)))
	return pts

func _cell_hash(q: int, r: int, salt := 0) -> float:
	var h := hash(Vector3(q, r, salt))
	return absf(float(h % 1000)) / 1000.0

func _spaced_num(n: int) -> String:
	var s := str(n)
	var out := ""
	for ch in s:
		out += ch + " "
	return out.strip_edges()

func _pname(pid: int) -> String:
	var p := _gm.get_player(pid)
	return p.player_name if p != null else "?"

# ═════════════════════════════════════════════════════════════════════════════
# 绘制 · 夜空背景层

func _draw_bg(ly: Control) -> void:
	var vp := get_viewport().get_visible_rect().size
	# 星
	for s in _stars:
		var tw := 0.45 + 0.55 * absf(sin(_time * s["sp"] + s["ph"]))
		ly.draw_circle(Vector2(s["x"] * vp.x, s["y"] * vp.y), s["r"], Color(1, 1, 1, 0.14 + 0.30 * tw))

func _draw_terrain(ly: Control) -> void:
	if _gm == null:
		return
	var cells := _gm.get_map_cells()
	var font := S.font(700)
	for pos: Vector2i in cells:
		var cell = cells[pos]
		var px := _hex_to_pixel(pos.x,pos.y)
		var tile := 2 if cell.is_road else (1 if _cell_hash(pos.x,pos.y)<.12 else 0)
		var shade := Color("#9bb9d5")
		if cell.is_void:
			tile=7
			shade=Color("#8196c2c0")
		elif cell.is_church:
			tile=15
			shade=Color.WHITE
		elif cell.is_bridge:
			tile=4
		elif cell.is_landmark:
			tile=CityArt.LANDMARKS.get(cell.landmark_name,{"卫宫宅":5,"站前":11,"大公园":10,"远坂宅":14}.get(cell.landmark_name,9))
			shade=Color.WHITE
		elif cell.terrain==HGWMapGenerator.Terrain.FOREST:
			tile=3
		elif cell.terrain==HGWMapGenerator.Terrain.HIGHLAND:
			tile=6
			shade=Color("#ffcb77")
		elif cell.terrain==HGWMapGenerator.Terrain.MOUNTAIN:
			tile=5
			shade=Color("#85859b")
		var points := _hex_pts(px.x,px.y,HEX*.99)
		CityArt.hex(ly,points,px,HEX,tile,shade)
		points.append(points[0])
		ly.draw_polyline(points,Color("#495e7caa"),.95,true)
		if cell.terrain==HGWMapGenerator.Terrain.GRAIL:
			_draw_grail_dais(ly,px)
		if cell.is_leyline:
			ly.draw_arc(px,HEX*.5,0,TAU,24,T.LEY,1.3,true)
		if cell.is_church or cell.is_landmark:
			_draw_plate(ly,font,px+Vector2(0,19),"冬木教会" if cell.is_church else cell.landmark_name,T.GOLD_BRT)

func _draw_grail_dais(ly: Control, px: Vector2) -> void:
	ly.draw_circle(px, HEX * 0.7, Color(T.GOLD.r, T.GOLD.g, T.GOLD.b, 0.18))
	ly.draw_circle(px, HEX * 0.5, Color(T.GOLD.r, T.GOLD.g, T.GOLD.b, 0.3))
	ly.draw_circle(px, HEX * 0.28, Color("#7a6a30"))
	for i in range(6):
		var a := TAU * i / 6.0
		ly.draw_circle(px + Vector2(cos(a), sin(a)) * HEX * 0.5, 2.0, Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.8))

func _draw_plate(ly: Control, font: Font, pos: Vector2, text: String, color: Color) -> void:
	var size := 10
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var rect := Rect2(pos.x - w / 2.0 - 4.0, pos.y - size * 0.75 - 2.0, w + 8.0, size + 4.0)
	ly.draw_rect(rect, Color(0.02, 0.03, 0.07, 0.72))
	ly.draw_string(font, Vector2(pos.x - w / 2.0, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

# ═════════════════════════════════════════════════════════════════════════════
# 绘制 · 动态特效层（每帧）

func _draw_overlay(ly: Control) -> void:
	if _gm == null or _gm.get_map_cells().is_empty():
		return
	var cells: Dictionary = _gm.get_map_cells()
	var claims: Dictionary = _gm.get_landmark_claims()
	var vessel: Dictionary = _gm.get_vessel()
	# 龙脉脉冲 + 符文环
	for pos: Vector2i in cells:
		var c = cells[pos]
		if c.is_void or not c.is_leyline:
			continue
		var px := _hex_to_pixel(pos.x, pos.y)
		var pulse := 0.5 + 0.5 * sin(_time * 2.2 + float(pos.x + pos.y) * 1.3)
		ly.draw_circle(px, (8.0 + pulse * 6.0), Color(T.LEY.r, T.LEY.g, T.LEY.b, 0.14 + pulse * 0.14))
		ly.draw_circle(px, 3.0, Color(T.LEY.r, T.LEY.g, T.LEY.b, 0.9))
		var rot := _time * 0.7 + float(pos.x * 3 + pos.y)
		for i in range(3):
			var a0 := rot + TAU * i / 3.0
			ly.draw_arc(px, 13.0, a0, a0 + 1.1, 8, Color(T.LEY.r, T.LEY.g, T.LEY.b, 0.55), 1.4, true)
	# 教会光 + 中立区虚线圈
	var church := _gm.get_church_pos()
	if church != Vector2i(9999, 9999):
		var cpx := _hex_to_pixel(church.x, church.y)
		var glow := 0.5 + 0.5 * sin(_time * 1.5)
		ly.draw_circle(cpx + Vector2(0, -8), 26.0 + glow * 6.0, Color(T.IVORY.r, T.IVORY.g, T.IVORY.b, 0.05 + glow * 0.04))
		var zone_r := sqrt(3.0) * HEX * 3.5
		var segs := 42
		for i in range(segs):
			if i % 2 == 1:
				continue
			var a0 := TAU * i / float(segs)
			var a1 := TAU * (i + 0.6) / float(segs)
			ly.draw_arc(cpx, zone_r, a0, a1, 4, Color(T.IVORY.r, T.IVORY.g, T.IVORY.b, 0.16), 1.4, true)
	# 大圣杯台座光柱（小圣杯现世后）
	if vessel.get("state") != "hidden":
		var gpx := _hex_to_pixel(0, 0)
		var beam_top := gpx + Vector2(0, -900.0)
		var wob := 0.8 + 0.2 * sin(_time * 1.2)
		ly.draw_polygon(PackedVector2Array([
			beam_top + Vector2(-4, 0), beam_top + Vector2(4, 0),
			gpx + Vector2(10, 0), gpx + Vector2(-10, 0)]),
			PackedColorArray([
				Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.0),
				Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.0),
				Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.16 * wob),
				Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.16 * wob)]))
		var g2 := 0.5 + 0.5 * sin(_time * 2.0)
		for i in range(3):
			ly.draw_circle(gpx, 13.0 + i * 9.0 + g2 * 4.0, Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.10 / (i + 1)))
	# 阵地占领环
	for pos: Vector2i in claims:
		var owner: int = claims[pos]
		if owner < 0:
			continue
		var col: Color = T.PLAYER_COLORS[owner % T.PLAYER_COLORS.size()]
		var px := _hex_to_pixel(pos.x, pos.y)
		var rr := sqrt(3.0) * HEX * 2.5
		var segs := 36
		var rot := _time * 0.35
		for i in range(segs):
			if i % 2 == 1:
				continue
			var a0 := rot + TAU * i / float(segs)
			var a1 := rot + TAU * (i + 0.6) / float(segs)
			ly.draw_arc(px, rr, a0, a1, 4, Color(col.r, col.g, col.b, 0.28), 1.6, true)
	# 小圣杯（现世/遗落）
	if vessel.get("state") == "at_church" or vessel.get("state") == "on_ground":
		var vpos: Vector2i = vessel.get("pos")
		var px := _hex_to_pixel(vpos.x, vpos.y)
		var pulse := 0.5 + 0.5 * sin(_time * 2.4)
		ly.draw_circle(px + Vector2(0, -14), 10.0 + pulse * 5.0, Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.10 + pulse * 0.1))
		_draw_chalice(ly, px + Vector2(0, -14), 1.0 + pulse * 0.12)
	# 移动范围
	if not _reachable.is_empty():
		var pulse := 0.5 + 0.5 * sin(_time * 3.5)
		for hex: Vector2i in _reachable:
			var px := _hex_to_pixel(hex.x, hex.y)
			ly.draw_polygon(_hex_pts(px.x, px.y, HEX * 0.84), PackedColorArray([Color(0.38, 0.85, 0.5, 0.20 + pulse * 0.10)]))
			ly.draw_polyline(_hex_pts(px.x, px.y, HEX * 0.84) + PackedVector2Array([_hex_pts(px.x, px.y, HEX * 0.84)[0]]),
				Color(0.55, 1.0, 0.65, 0.45 + pulse * 0.25), 1.6, true)
	# 攻击目标高亮
	for t in _targets:
		var tu: HGWGameManager.GWUnit = _gm.get_unit(t["pid"], t["kind"])
		if tu == null:
			continue
		var px := _hex_to_pixel(tu.q, tu.r)
		var is_hover := Vector2i(tu.q, tu.r) == _hover_hex
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		var r := 17.0 + (2.0 if is_hover else 0.0)
		ly.draw_circle(px, r, Color(T.RED.r, T.RED.g, T.RED.b, 0.14 + pulse * 0.08))
		ly.draw_arc(px, r, 0, TAU, 24, Color(T.RED.r, T.RED.g, T.RED.b, 0.9), 2.2, true)
		var rot := _time * 1.4
		for i in range(4):
			var a0 := rot + TAU * i / 4.0
			ly.draw_arc(px, r + 4.0, a0, a0 + 0.7, 6, Color(T.RED.r, T.RED.g, T.RED.b, 0.7), 1.6, true)
	# 悬停格描边
	if _hover_hex != Vector2i(9999, 9999) and cells.has(_hover_hex) and not (cells[_hover_hex].is_void):
		var px := _hex_to_pixel(_hover_hex.x, _hover_hex.y)
		ly.draw_polyline(_hex_pts(px.x, px.y, HEX * 0.94) + PackedVector2Array([_hex_pts(px.x, px.y, HEX * 0.94)[0]]),
			Color(1, 1, 1, 0.35), 1.6, true)

func _draw_chalice(ly: Control, px: Vector2, s := 1.0) -> void:
	var gold := T.GOLD_BRT
	ly.draw_line(px + Vector2(-6 * s, -6 * s), px + Vector2(6 * s, -6 * s), gold, 2.2 * s, true)
	ly.draw_arc(px + Vector2(0, -3 * s), 6 * s, 0.15, PI - 0.15, 10, gold, 2.2 * s, true)
	ly.draw_line(px + Vector2(0, 3 * s), px + Vector2(0, 7 * s), gold, 2.0 * s, true)
	ly.draw_line(px + Vector2(-4 * s, 8 * s), px + Vector2(4 * s, 8 * s), gold, 2.0 * s, true)

# ═════════════════════════════════════════════════════════════════════════════
# 绘制 · 棋子层（每帧）

func _draw_units(ly: Control) -> void:
	if _gm == null:
		return
	var font := ThemeDB.fallback_font
	# 后画当前行动方（置顶）
	var current_id := _gm.get_current_player_id()
	var ordered: Array[HGWGameManager.GWPlayer] = []
	for p in _gm.get_all_players():
		if p.alive and p.player_id != current_id:
			ordered.append(p)
	var cp := _gm.get_player(current_id)
	if cp != null and cp.alive:
		ordered.append(cp)
	for p in ordered:
		var col: Color = T.PLAYER_COLORS[p.player_id % T.PLAYER_COLORS.size()]
		var is_current := p.player_id == current_id and _gm.get_phase() != HGWGameManager.Phase.GAME_OVER
		_draw_master(ly, p.master, col, is_current, font)
		_draw_servant(ly, p.servant, col, is_current, font)

func _unit_draw_pos(u: HGWGameManager.GWUnit) -> Vector2:
	var hex_v := Vector2(u.q, u.r)
	if _unit_anim.has(u):
		var a: Dictionary = _unit_anim[u]
		var t: float = clampf(a.get("t", 1.0), 0.0, 1.0)
		t = 1.0 - pow(1.0 - t, 2.0)
		hex_v = a["from"].lerp(a["to"], t)
	var px := _hex_to_pixel(int(hex_v.x), int(hex_v.y))
	if _lunge.has(u):
		var l: Dictionary = _lunge[u]
		var t: float = clampf(l.get("t", 1.0), 0.0, 1.0)
		px += (l["dir"] as Vector2) * sin(PI * t) * 9.0
	return px

func _draw_servant(ly: Control, u: HGWGameManager.GWUnit, col: Color, is_current: bool, font: Font) -> void:
	if u.hp <= 0:
		return
	var px := _unit_draw_pos(u)
	var r := 13.0
	# 阴影
	_draw_ellipse(ly, px + Vector2(0, r * 0.85), r * 1.05, r * 0.42, Color(0, 0, 0, 0.4))
	# 当前行动方光环
	if is_current:
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		_draw_ellipse(ly, px + Vector2(0, r * 0.85), r * 1.5, r * 0.6, Color(col.r, col.g, col.b, 0.12 + pulse * 0.1))
	# 选中旋转环
	var selected := _selected_kind >= 0 and u.owner_id == _gm.get_current_player_id() and u.kind == _selected_kind
	if selected:
		var rot := _time * 2.0
		for i in range(6):
			var a0 := rot + TAU * i / 6.0
			ly.draw_arc(px, r + 4.5, a0, a0 + 0.65, 6, Color.WHITE, 2.0, true)
	# 头像
	var tex := _portrait_of(u) if (u.revealed or _is_local(u)) else null
	if tex != null:
		ly.draw_circle(px, r, Color(0.04, 0.05, 0.1, 0.8))
		ly.draw_texture_rect(tex, Rect2(px.x - r, px.y - r, r * 2.0, r * 2.0), false)
		ly.draw_arc(px, r, 0, TAU, 28, col, 2.4, true)
		if is_current:
			ly.draw_arc(px, r + 1.6, 0, TAU, 28, Color(1, 1, 1, 0.35), 1.0, true)
	else:
		ly.draw_circle(px, r, Color(col.r * 0.35, col.g * 0.35, col.b * 0.35))
		ly.draw_arc(px, r, 0, TAU, 24, col, 2.0, true)
		ly.draw_string(font, px + Vector2(-10, 5), "?" if not (u.revealed or _is_local(u)) else u.char_name.left(1), HORIZONTAL_ALIGNMENT_CENTER, 20, 15, Color.WHITE)
	# 潜行雾影
	if _is_stealthed(u) and u.owner_id != _gm.get_current_player_id():
		ly.draw_circle(px, r + 2.0, Color(0.08, 0.13, 0.09, 0.68))
		ly.draw_string(font, px + Vector2(-6, 7), "?", HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color(1, 1, 1, 0.85))
	# 名牌（己方从者真名对自己始终可见）
	var label := u.char_name if (u.revealed or _is_local(u)) else "？？？"
	_draw_unit_plate(ly, font, px + Vector2(0, -r - 10), label, col if (u.revealed or _is_local(u)) else T.TEXT_DIM)
	# HP 环（带底轨）
	ly.draw_arc(px, r + 5.5, -PI / 2.0, -PI / 2.0 + TAU, 24, Color(0, 0, 0, 0.5), 4.0, true)
	var ratio := clampf(u.hp / u.max_hp, 0.0, 1.0)
	if ratio > 0.0:
		var hp_col := T.GREEN
		if ratio < 0.34: hp_col = Color("#e05040")
		elif ratio < 0.67: hp_col = Color("#e0b040")
		ly.draw_arc(px, r + 5.5, -PI / 2.0, -PI / 2.0 + TAU * ratio, 20, hp_col, 3.4, true)
	# 状态角标
	_draw_status(ly, font, u, px, r)
	# 受击闪白
	if _hit_flash.has(u):
		var a: float = _hit_flash[u] / 0.32
		ly.draw_circle(px, r + 1.0, Color(1, 1, 1, 0.55 * a))

func _draw_master(ly: Control, u: HGWGameManager.GWUnit, col: Color, is_current: bool, font: Font) -> void:
	if u.hp <= 0:
		return
	var px := _unit_draw_pos(u)
	var r := 9.0
	_draw_ellipse(ly, px + Vector2(0, r * 0.9), r * 0.9, r * 0.35, Color(0, 0, 0, 0.4))
	if is_current:
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		_draw_ellipse(ly, px + Vector2(0, r * 0.9), r * 1.4, r * 0.5, Color(col.r, col.g, col.b, 0.10 + pulse * 0.08))
	# 斗篷人影
	ly.draw_colored_polygon(PackedVector2Array([
		px + Vector2(0, -3), px + Vector2(-6, 5), px + Vector2(-4, 9),
		px + Vector2(4, 9), px + Vector2(6, 5)]), Color("#241d33"))
	ly.draw_circle(px + Vector2(0, -4), 3.4, Color("#2e2742"))
	ly.draw_arc(px + Vector2(0, -4), 3.4, 0, TAU, 16, T.RED, 1.4, true)
	ly.draw_arc(px, r + 2.2, 0, TAU, 20, Color(T.RED.r, T.RED.g, T.RED.b, 0.8), 1.6, true)
	if Vector2i(u.q, u.r) == _gm.get_church_pos():
		var glow := 0.5 + 0.5 * sin(_time * 2.0)
		ly.draw_arc(px + Vector2(0, -12), 5.0 + glow, PI * 0.15, PI * 0.85, 10, Color(T.IVORY.r, T.IVORY.g, T.IVORY.b, 0.7), 1.8, true)
		ly.draw_string(font, px + Vector2(-10, -16), "庇护", HORIZONTAL_ALIGNMENT_CENTER, 24, 8, T.IVORY)
	# 名牌
	_draw_unit_plate(ly, font, px + Vector2(0, -r - 12), "御主", Color(col.r, col.g, col.b, 0.85))
	# HP 环
	ly.draw_arc(px, r + 4.5, -PI / 2.0, -PI / 2.0 + TAU, 20, Color(0, 0, 0, 0.45), 2.6, true)
	var ratio := clampf(u.hp / u.max_hp, 0.0, 1.0)
	if ratio > 0.0:
		ly.draw_arc(px, r + 4.5, -PI / 2.0, -PI / 2.0 + TAU * ratio, 16, T.GREEN if ratio > 0.5 else Color("#e05040"), 2.2, true)
	if _hit_flash.has(u):
		var a: float = _hit_flash[u] / 0.32
		ly.draw_circle(px, r + 1.0, Color(1, 1, 1, 0.5 * a))
	# 小圣杯携带标记
	if _gm.get_vessel().get("state") == "carried" and _gm.get_vessel().get("carrier") == u.owner_id:
		var rot := _time * 1.2
		for i in range(8):
			var a0 := rot + TAU * i / 8.0
			ly.draw_arc(px, r + 7.0, a0, a0 + 0.4, 4, Color(T.GOLD_BRT.r, T.GOLD_BRT.g, T.GOLD_BRT.b, 0.8), 1.6, true)
		_draw_chalice(ly, px + Vector2(10, -14), 0.66)

func _draw_unit_plate(ly: Control, font: Font, pos: Vector2, text: String, color: Color) -> void:
	var size := 9
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var rect := Rect2(pos.x - w / 2.0 - 3.0, pos.y - size * 0.75 - 1.5, w + 6.0, size + 3.0)
	ly.draw_rect(rect, Color(0.02, 0.03, 0.07, 0.68))
	ly.draw_string(font, Vector2(pos.x - w / 2.0, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw_status(ly: Control, font: Font, u: HGWGameManager.GWUnit, px: Vector2, r: float) -> void:
	var marks: Array = []   # [文字, 颜色]
	if u.shield:
		marks.append(["盾", T.MANA])
	if u.clone > 0:
		marks.append(["分×%d" % u.clone, Color("#e8a050")])
	if u.invincible > 0:
		marks.append(["无", T.GOLD_BRT])
	if u.paralyzed > 0:
		marks.append(["麻", Color("#b070e8")])
	if u.counter_ready:
		marks.append(["招", T.LEY])
	if u.bell > 0:
		marks.append(["钟×%d" % u.bell, T.GOLD])
	if marks.is_empty():
		return
	var chip_w := 0.0
	for m in marks:
		chip_w += font.get_string_size(m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 7.0
	var x := px.x - chip_w / 2.0
	var y := px.y + r + 8.0
	for m in marks:
		var w := font.get_string_size(m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		ly.draw_rect(Rect2(x, y - 6.5, w + 6.0, 10.0), Color(0.02, 0.03, 0.07, 0.75))
		ly.draw_string(font, Vector2(x + 3.0, y + 1.5), m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, m[1])
		x += w + 7.0

# ═════════════════════════════════════════════════════════════════════════════
# 头像缓存

func _portrait_of(u: HGWGameManager.GWUnit) -> Texture2D:
	if not u.is_servant() or u.char_id == "":
		return null
	if _portrait_cache.has(u.char_id):
		return _portrait_cache[u.char_id]
	var cd := CharacterRegistry.get_character(u.char_id)
	var tex: Texture2D = null
	if cd != null and cd.portrait != null:
		var img := cd.portrait.get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		var out := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var half := 64.0
		for y in range(128):
			for x in range(128):
				if Vector2(float(x) - half, float(y) - half).length() <= half:
					out.set_pixel(x, y, img.get_pixel(x, y))
		tex = ImageTexture.create_from_image(out)
	_portrait_cache[u.char_id] = tex
	return tex
