## 挂印和苦无共用战斗提示位。详情只切换所读的状态，不进入选人或行动流程。
extends PanelContainer

signal close_requested

const S = preload("res://ui/sky_theme.gd")
const Tags = preload("res://ui/four_tags.gd")
const Ink = preload("res://ui/mofeng.gd")
const PAPER := Ink.PAPER
const GOLD := Ink.GOLD
const HEADER := 32

var unit: ArenaUnit
var _face := Control.new()
var _tabs: ScrollContainer
var _buttons: HBoxContainer
var _prev: Button
var _next: Button
var _pages: Array[ScrollContainer] = []
var _title: Label
var _count: Label
var _close: Button
var _badges: Array
var _order: PackedInt32Array
var _sources: PackedStringArray
var _hits: Array
var _stock := -1
var _stock_row: BoxContainer

func setup(card: ArenaUnit, index: int) -> void:
	unit = card
	name = "BattleStatus"
	z_index = 12
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	var surface := S.flat(Ink.INK,Color.TRANSPARENT,0,0)
	surface.shadow_color = Color("#050f224d")
	surface.shadow_size = 5
	surface.shadow_offset = Vector2(0,3)
	add_theme_stylebox_override("panel",surface)
	add_child(_face)
	_title = S.label(_face,unit.player.character.character_name,16,PAPER,900)
	_title.add_theme_font_override("font",S.font(900,true))
	_close = _button(_face,"关闭详情")
	_close.text = "×"
	_close.add_theme_font_size_override("font_size",21)
	_close.add_theme_color_override("font_color",PAPER)
	_close.pressed.connect(close_requested.emit)
	_count = S.label(_face,"",13,GOLD,800,HORIZONTAL_ALIGNMENT_CENTER)
	if index<0:
		_stock = unit.player.ftg_marks
		_title.text = "苦无余量"
		_count.text = "剩余 %d 枚"%_stock
		_stock_row = BoxContainer.new()
		_page().add_child(_stock_row)
		var seal := Control.new()
		seal.custom_minimum_size = Vector2(106,30)
		seal.size_flags_vertical = SIZE_SHRINK_CENTER
		seal.size_flags_horizontal = SIZE_SHRINK_CENTER
		seal.draw.connect(func():Ink.stock(seal,Rect2(Vector2.ZERO,seal.size),_stock))
		_stock_row.add_child(seal)
		var note := S.wrapped_label(_stock_row,"飞雷神消耗 1 枚苦无标记目标。\n飞雷神聚消耗一次行动，补充 1 枚。",13,PAPER,650)
		note.size_flags_horizontal = SIZE_EXPAND_FILL
	else:
		_badges = unit.badges
		_order = unit.badge_order
		_sources = unit.mark_labels(true)
		_hits = unit.player.delayed_damages.duplicate(true)
		_tabs = ScrollContainer.new()
		_buttons = HBoxContainer.new()
		_face.add_child(_tabs)
		_tabs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		_tabs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tabs.add_child(_buttons)
		_buttons.add_theme_constant_override("separation",0)
		for i in _badges.size():_add_status(i)
		_prev=_button(_face,"上一个状态")
		_next=_button(_face,"下一个状态")
		for arrow in [_prev,_next]:
			arrow.custom_minimum_size=Vector2(21,26)
			arrow.add_theme_font_size_override("font_size",19)
			arrow.add_theme_color_override("font_color",GOLD)
		_prev.text="‹"
		_next.text="›"
		_prev.pressed.connect(_step.bind(-1))
		_next.pressed.connect(_step.bind(1))
	get_parent().hud.read_status(true)
	get_parent().resized.connect(_dock)
	_dock()
	if index>=0:_select(_order.find(index))

func stale() -> bool:
	if not unit.player.is_alive:return true
	if _stock>=0:return _stock!=unit.player.ftg_marks
	return _badges!=unit.badges or _sources!=unit.mark_labels(true) or _hits!=unit.player.delayed_damages

func clear_selection() -> void:
	get_parent().hud.read_status(false)
	if is_instance_valid(unit):
		unit.inspected_badge = -1
		unit.queue_redraw()

func _button(parent:Control, caption:String) -> Button:
	var b := Button.new()
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.accessibility_name = caption
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(30,HEADER)
	S.clear_button_surface(b)
	var selected := S.flat(Ink.INK,GOLD,0,0)
	selected.border_width_bottom = 2
	selected.set_content_margin_all(4)
	b.add_theme_stylebox_override("pressed",selected)
	b.add_theme_stylebox_override("hover_pressed",selected)
	b.add_theme_stylebox_override("hover",S.flat(Color("#ffffff22"),Color.TRANSPARENT,0,0))
	parent.add_child(b)
	return b

func _page() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.scroll_skin(scroll)
	_face.add_child(scroll)
	_pages.append(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER if _stock>=0 else BoxContainer.ALIGNMENT_BEGIN
	body.add_theme_constant_override("separation",2)
	scroll.add_child(body)
	return body

func _add_status(i:int) -> void:
	var badge: Array = _badges[_order[i]]
	var title: String = badge[3]
	var parts := title.replace(" ×"," · ×").split(" · ",false,1)
	var label := parts[0] if parts else ""
	var amount := parts[1] if parts.size()>1 else ""
	var source := ""
	var hits := PackedStringArray()
	match badge[5]:
		"ftg_marked_by","jiedu_by":
			var mark := _sources[0 if badge[5]=="ftg_marked_by" else -1].split("　",false,1)
			label = mark[0]
			source = mark[1]
			amount = "%d 名施术者"%maxi(1,badge[2])
		"delayed_damages":
			label = "延迟伤害"
			for hit in _hits:
				hits.append("%s 伤 · %d 回合后 · %s"%[unit._number(hit.damage),hit.trigger_in,unit.source_label(hit.get("attacker_id",-1))])
		"damage_double_next":amount = "下次 ×2"
		"immune_next_attack":amount = "剩 1 次"
		"shield":amount = "%d 点"%badge[2] if badge[2] else "抵挡 1 次"
		"gate_count":amount = "%d 门"%badge[2]
		"bell_count":amount = "%d 口钟"%badge[2]
		"clone_count":amount = "%d 个分身"%badge[2]
		"phantom_count":amount = "%d 个幻影"%badge[2]
		"fury_marks":amount = "%d 层"%badge[2]
	var glyph := Tags.glyph(badge[0])
	var b := _button(_buttons,label)
	b.custom_minimum_size=Vector2(30,26)
	b.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.material = unit.badge_canvas.material
	b.icon = glyph
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width",22)
	b.toggle_mode = true
	b.pressed.connect(_select.bind(i))
	var body := _page()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	body.add_child(row)
	var symbol := TextureRect.new()
	symbol.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	symbol.material = unit.badge_canvas.material
	symbol.texture = glyph
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	symbol.custom_minimum_size = Vector2(24,24)
	row.add_child(symbol)
	var heading := S.label(row,label,16,badge[1],900)
	heading.add_theme_font_override("font",S.font(900,true))
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	if amount:
		var number := S.label(row,amount,13,badge[1],800,HORIZONTAL_ALIGNMENT_RIGHT)
		number.clip_text = false
	if source:S.wrapped_label(body,source,12,S.MIST,650)
	if hits:S.wrapped_label(body,"\n".join(hits),12,S.MIST,650)
	var effect:=S.wrapped_label(body,badge[4],13,PAPER,650)
	effect.add_theme_constant_override("line_spacing",-1)

func _select(i:int) -> void:
	unit.inspected_badge = _order[i]
	unit.queue_redraw()
	_count.text = "%d/%d"%[i+1,_badges.size()]
	for j in _badges.size():
		_buttons.get_child(j).set_pressed_no_signal(i==j)
		_pages[j].visible = i==j
	_tabs.ensure_control_visible.call_deferred(_buttons.get_child(i))

func _input(event:InputEvent) -> void:
	if _stock>=0 or not event is InputEventMouseButton or not event.pressed:return
	if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return
	if not _tabs.get_global_rect().has_point(event.position):return
	_step(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
	get_viewport().set_input_as_handled()

func _step(step:int) -> void:
	_select(posmod(_order.find(unit.inspected_badge)+step,_badges.size()))

func _dock() -> void:
	var ui := get_parent()
	var safe := S.safe_area(ui.size)
	var left := safe.position.x+(154 if ui.hud.trim.compact else 382)
	var right := safe.end.x-(18 if ui.target_panel.visible or ui.action_panel.visible else 350)
	for bar in [ui.action_panel,ui.target_panel,ui.gesture_panel,ui._odd_even_panel]:
		if bar.visible:right = minf(right,bar.position.x-(23 if bar==ui.target_panel else 12))
	var w := minf(450,right-left)
	var narrow := w<330
	if _stock_row:
		_stock_row.vertical=narrow
		_stock_row.add_theme_constant_override("separation",3 if narrow else 12)
	var h:=118
	S.place(self,(left+right-w)*.5,safe.end.y-h-6,w,h)
	var space := 78 if _stock>=0 else (40 if narrow and _badges.size()<10 else 54)
	var split:=_stock<0 and _badges.size()*30>w-space-132
	var head:=26 if split else HEADER
	var span:=0 if split else _badges.size()*30
	S.place(_title,12,0,w-space-47-span,head)
	S.place(_count,w-space-34,0,space,head)
	var body_top:=head+2
	if _stock<0:
		var over:=_badges.size()*30>w-12
		_prev.visible=over
		_next.visible=over
		S.place(_prev,0,head,21,26)
		S.place(_next,w-21,head,21,26)
		if split:
			span=mini(_badges.size(),floori((w-(42 if over else 12))/30))*30
			S.place(_tabs,(w-span)*.5,head,span,26)
			body_top+=26
		else:
			S.place(_tabs,w-space-34-span,0,span,HEADER)
		for b in _buttons.get_children():
			b.add_theme_constant_override("icon_max_width",20 if split else 22)
	var margin:=7 if narrow else 14
	for page in _pages:
		S.place(page,margin,body_top,w-2*margin,h-body_top-2)
		if _stock>=0:continue
		var body:=page.get_child(0)
		var row:=body.get_child(0)
		body.add_theme_constant_override("separation",1 if split else 2)
		row.get_child(0).custom_minimum_size=Vector2(18,18) if split else Vector2(24,24)
		row.get_child(1).add_theme_font_size_override("font_size",14 if split else 16)
		body.get_child(-1).add_theme_font_size_override("font_size",12 if split else 13)
	_title.add_theme_font_size_override("font_size",clampi(floori(_title.size.x/_title.text.length()),10,16))
	_close.custom_minimum_size=Vector2(30,head)
	S.place(_close,w-34,0,34,head)
	if unit.inspected_badge>=0:_tabs.ensure_control_visible.call_deferred(_buttons.get_child(_order.find(unit.inspected_badge)))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0,0,size.x,_title.size.y),Color("#243555"))
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(6,0),Vector2(0,24)]),GOLD)
