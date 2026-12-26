## 角色与主题共用舞台，技能在右侧独立滚动。展开立绘保留技能位置。
class_name CharacterPreview
extends Panel

const S = preload("res://ui/sky_theme.gd")
const C = preload("res://ui/menu/selection_style.gd")
var _portrait := SkyActor.new()
var _gallery := ProfileArt.new()
var _hero := Control.new()
var _bill := Control.new()
var _art: Texture2D
var _expand: Button
var _character: CharacterData
var _skills := ScrollContainer.new()
var _rows := VBoxContainer.new()
var _name: Label
var _edition: Label
var _class_text: Label
var _stats := Control.new()
var _stage: Button
var _skill_count: Label
var _drag_y := 0.0
var footer_height := 0

static func info_width(width: float) -> float:
	return clampf(roundf(width*.57),308,410)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_hero.mouse_filter = MOUSE_FILTER_IGNORE
	_hero.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_hero)
	_hero.draw.connect(_draw_hero)
	_stage = C.button(self,"",_draw_stage)
	_stage.pressed.connect(_play)
	_stage.add_child(_portrait)
	_portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,4)
	add_child(_bill)
	_bill.mouse_filter = MOUSE_FILTER_IGNORE
	_bill.rotation_degrees = -5
	_bill.draw.connect(_draw_bill)
	_name = C.title(_bill,"",32)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.visible_characters_behavior = TextServer.VC_CHARS_BEFORE_SHAPING
	_name.add_theme_color_override("font_outline_color",C.INK)
	_name.add_theme_constant_override("outline_size",4)
	_edition = S.label(_bill,"",15,C.INK,800,HORIZONTAL_ALIGNMENT_CENTER)
	_class_text = S.label(self,"",17,C.WHITE,750)
	add_child(_stats)
	_stats.mouse_filter = MOUSE_FILTER_IGNORE
	_stats.draw.connect(_draw_stats)
	_skill_count = S.label(self,"",16,C.WHITE,850)
	add_child(_skills)
	_skills.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_skills.focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
	_skills.focus_entered.connect(queue_redraw)
	_skills.focus_exited.connect(queue_redraw)
	_skills.gui_input.connect(_read_skills)
	_skills.accessibility_name = "技能详情"
	C.scroll_skin(_skills)
	_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation",0)
	_skills.add_child(_rows)
	_expand = C.button(self,"立绘",C.link.bind(C.Print.Icon.COVER))
	_expand.pressed.connect(_open_art)
	_stage.focus_neighbor_bottom = _stage.get_path_to(_skills)
	_expand.focus_neighbor_bottom = _expand.get_path_to(_skills)
	_expand.focus_neighbor_left = _expand.get_path_to(_stage)
	add_child(_gallery)
	_gallery.hide()
	_gallery.closed.connect(close_art)
	resized.connect(_layout)
	_layout()
	set_process(false)

func _layout() -> void:
	var d := size.x
	if d<310 or size.y<1: return
	var h := size.y-footer_height
	S.place(_gallery,0,0,d,h)
	var panel := info_width(d)
	var left := d-panel
	var compact := h<362
	var sky := 41 if compact else roundi(h*.19)
	S.place(_hero,0,sky,left-5,h-sky+minf(footer_height,32))
	var stamp_h := (96 if _edition.visible else 78) if footer_height else 71
	var stamp_w := minf(left-3,110+43*_name.visible_characters)
	S.place(_bill,(left-stamp_w)*.5,size.y-stamp_h-8,stamp_w,stamp_h)
	_bill.pivot_offset = _bill.size*.5
	_layout_bill()
	_class_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _character else HORIZONTAL_ALIGNMENT_CENTER
	if not _character:
		S.place(_class_text,left,h*.48,panel,28)
		queue_redraw()
		return
	var side := 76 if compact else clampi(roundi(h*.22),90,102)
	var x := left+side+8
	var width := d-x
	_class_text.add_theme_font_size_override("font_size",16 if width<225 else 18)
	_class_text.add_theme_font_override("font",S.font(800))
	S.place(_stage,left,1,side,side)
	S.place(_class_text,x+46,1,width-118,39)
	S.place(_expand,d-70,0,70,44)
	S.place(_stats,x,44,width,40 if compact else 50)
	_stats.queue_redraw()
	var rule := maxi(side+7,91)
	S.place(_skill_count,left+15,rule,76,25)
	S.place(_skills,left+3,rule+38,panel-3,h-rule-42)
	var row_height := clampf(floorf(_skills.size.y/_character.skills.size())-10,56,102)
	for row in _rows.get_children():
		row.custom_minimum_size.y = row_height
		row.get_child(0).custom_minimum_size = Vector2.ONE*clampf(row_height*.64,44,56)
	queue_redraw()

func _layout_bill() -> void:
	var w := _bill.size.x
	var h := _bill.size.y
	var count := maxi(1,_name.visible_characters)
	var px := clampi(int((w-42)/count)-1,18,42 if footer_height else 31)
	var cut := 20 if _edition.visible else 0
	_name.add_theme_font_size_override("font_size",px)
	_name.add_theme_constant_override("outline_size",3 if px<30 else 4)
	S.place(_name,6,0,w-12,h-cut)
	var label_w := _edition.text.length()*15+24
	S.place(_edition,(w-label_w)*.54,h-25,label_w,23)
	_bill.queue_redraw()

func _draw_bill() -> void:
	var w := _bill.size.x
	var h := _bill.size.y-(20 if _edition.visible else 0)
	var body := PackedVector2Array([Vector2(20,6),Vector2(w-2,11),Vector2(w-23,h-7),Vector2(2,h-3)])
	_bill.draw_colored_polygon(Transform2D(0,Vector2(-2,4))*body,C.INK)
	_bill.draw_colored_polygon(body,C.pigment())
	for i in 7:
		_bill.draw_line(Vector2(19+3*i,11),Vector2(7+3*i,h-9),Color(C.WHITE,.19),.8,true)
	_bill.draw_colored_polygon(PackedVector2Array([Vector2(19,h-5),Vector2(w,h-20),Vector2(w-4,h-12),Vector2(23,h)]),C.accent())
	if _edition.visible:
		C.flag(_bill,_edition.get_rect(),C.accent(),6)

func _draw_hero() -> void:
	ProfileArt.draw_actor(_hero,_art,_portrait.identity,Rect2(Vector2.ZERO,_hero.size))

func _draw() -> void:
	if not _character or _gallery.visible: return
	var rank := _class_text.position+Vector2(-46,6)
	C.flag(self,Rect2(rank,Vector2(40,27)),C.accent(),5)
	draw_string(S.font(900),rank+Vector2(0,19),(_character.grade if _character.grade!="" else "C")+" 级",HORIZONTAL_ALIGNMENT_CENTER,40,14,C.INK)
	var p := _skill_count.position-Vector2(14,1)
	draw_line(p+Vector2(24,22),Vector2(size.x-4,p.y+22),Color(C.accent(),.63),1.6,true)
	C.flag(self,Rect2(p,Vector2(98,27)),C.pigment())
	for i in 3:
		draw_colored_polygon(C.slant(Rect2(p+Vector2(93+6*i,0),Vector2(11,18)),7),C.accent())
	if _skills.has_focus():
		draw_rect(_skills.get_rect().grow(3),C.accent(),false,1.5)

func _draw_stats() -> void:
	if not _character: return
	var attack := _character.skills[0]
	var values := [str(_character.max_hp).trim_suffix(".0"),"%d 气" % attack.energy_cost,SkillArt.reach(attack)]
	var w := _stats.size.x/3
	var h := _stats.size.y
	for i in 3:
		var x := w*i
		if i: _stats.draw_line(Vector2(x+2,4),Vector2(x-2,h-4),Color(C.WHITE,.26))
		_stats.draw_string(S.font(650),Vector2(x,12),["生命","普攻","射程"][i],HORIZONTAL_ALIGNMENT_CENTER,w,13,C.SOFT)
		_stats.draw_string(S.font(850),Vector2(x,h-5),values[i],HORIZONTAL_ALIGNMENT_CENTER,w,19 if h>43 else 17,C.accent())

func _draw_stage(b: Button) -> void:
	if not _character: return
	var p := b.size*.5
	var r := p.x-7
	var hot := (b.is_hovered() or b.has_focus()) and not b.disabled
	if b.disabled:
		var face := _character.portrait
		if face:
			var original := face.get_size()
			var crop := Vector2.ONE*minf(original.x,original.y)*.68
			BattleOrb.round_art(b,face,p,r,Rect2((original-crop)*.5/original,crop/original))
			b.draw_circle(p,r,C.INK,false,1.4,true)
		return
	var seal := PackedVector2Array()
	for i in 29:
		seal.append(p+Vector2.from_angle(.32+i*.16)*r)
	b.draw_colored_polygon(seal,C.pigment())
	b.draw_arc(p,r+3,1.83,4.55,28,C.accent(),2.4,true)
	b.draw_arc(p,r-4,2.16,4.18,22,Color(C.WHITE,.68),1.15,true)
	if hot: b.draw_circle(p,r+5,C.accent(),false,2 if b.has_focus() else 1,true)
	var at := p+Vector2(.84,.65)*r
	b.draw_circle(at,10,C.INK,true,-1,true)
	b.draw_circle(at,9,C.accent(),false,1.3,true)
	C.Print.glyph(b,C.Print.Icon.PLAY,at,12,C.WHITE if b.button_pressed else C.accent())

func _play() -> void:
	_portrait.play("cast")
	_portrait.set_process(true)
	set_process(SettingsManager.reduced_fx)

func _process(_delta: float) -> void:
	# 简化特效下仅在玩家点击后播放一次动作。
	if _portrait._move.is_empty():
		_portrait.set_process(false)
		set_process(false)

func _open_art() -> void:
	var focus := _expand.has_focus()
	_show_art(true)
	if focus: _gallery._return.grab_focus()

func close_art() -> bool:
	if not _gallery.visible: return false
	var focus := _gallery._return.has_focus() or _gallery._form.has_focus()
	_show_art(false)
	if focus: _expand.grab_focus()
	return true

func _show_art(on: bool) -> void:
	for node in [_bill,_class_text]:
		node.visible = not on
	for node in [_hero,_stage,_stats,_skill_count,_skills]:
		node.visible = not on and _character!=null
	_expand.visible = not on and _character!=null and _portrait.identity in ProfileArt.IDS
	_stage.focus_neighbor_right = _stage.get_path_to(_expand) if _expand.visible else NodePath()
	_skills.focus_neighbor_top = _skills.get_path_to(_expand) if _expand.visible else NodePath()
	if on:
		_gallery.display(_character,SkillArt.reach(_character.skills[0]))
	else:
		_gallery.close()
	queue_redraw()

func display(cd: CharacterData) -> void:
	var keep_art := _gallery.visible
	_character = cd
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_skills.scroll_vertical = 0
	set_process(false)
	if not cd:
		_art = null
		_show_art(false)
		_name.text = "选择角色"
		_name.visible_characters = 4
		_edition.hide()
		_class_text.text = "点选左侧头像，查看角色与技能"
		_stats.accessibility_name = ""
		_skill_count.text = ""
		_layout()
		return
	_portrait.setup(cd)
	_art = ProfileArt.sheet_for(_portrait.identity)
	_hero.queue_redraw()
	_stage.disabled = _portrait.sheet == null
	_portrait.visible = not _stage.disabled
	_portrait.set_process(not SettingsManager.reduced_fx)
	_stage.focus_mode = FOCUS_NONE if OS.has_feature("mobile") or _stage.disabled else FOCUS_ALL
	_stage.mouse_default_cursor_shape = CURSOR_ARROW if _stage.disabled else CURSOR_POINTING_HAND
	_stage.tooltip_text = cd.character_name if _stage.disabled else "点击预览角色动作"
	_stage.accessibility_name = _stage.tooltip_text
	_stage.queue_redraw()
	if not SettingsManager.reduced_fx:
		_portrait.play("pose")
		for item in [_hero,_bill,_portrait,_rows]:
			S.reveal(item,.17)
	_name.text = cd.character_name
	var parts := cd.character_name.trim_suffix("）").split("（")
	_name.visible_characters = parts[0].length()
	_edition.text = parts[1] if parts.size()>1 else ""
	_edition.visible = not _edition.text.is_empty()
	_class_text.text = " / ".join(cd.tags.slice(0,2))
	var basic := cd.skills[0]
	_stats.accessibility_name = "生命 %s    普攻 %d 气    射程 %s" % [str(float(cd.max_hp)).trim_suffix(".0"),basic.energy_cost,SkillArt.reach(basic)]
	_skill_count.text = "技能  %02d" % cd.skills.size()
	for sk in cd.skills:
		var price := SkillArt.cost(null,sk)
		if sk.is_limited: price = "限定   ·   "+price
		if sk.skill_name=="投影": price = "准备   ·   "+price
		if not sk.is_passive and (ActionRules.needs_target(sk) or ActionRules.targets_all(sk)):
			price = "射程 "+SkillArt.reach(sk)+"   ·   "+price
		var title := SkillArt.short_name(sk) if sk.skill_name in ["Around Caliburn","genjutsu"] else sk.skill_name
		_skill_row(title,price,sk.description,SkillArt.icon(cd,sk))
	_layout()
	_show_art(keep_art and _portrait.identity in ProfileArt.IDS)

func _skill_row(title: String, price: String, description: String, icon: Texture2D) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	row.draw.connect(_underline.bind(row))
	_rows.add_child(row)
	# 说明换行后，缩略图会重新居中；底片应跟随最终图标位置重绘。
	SkillArt.thumbnail(row,icon,44).item_rect_changed.connect(row.queue_redraw)
	var space := MarginContainer.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	space.size_flags_vertical = SIZE_SHRINK_CENTER
	for margin in ["top","bottom","right"]:
		space.add_theme_constant_override("margin_"+margin,6 if margin=="right" else 5)
	row.add_child(space)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",2)
	space.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	S.wrapped_label(header,title,15,C.WHITE,800).size_flags_horizontal = SIZE_EXPAND_FILL
	var cost := S.label(header,price,13,C.accent(),700,HORIZONTAL_ALIGNMENT_RIGHT)
	cost.clip_text = false
	S.wrapped_label(body,description,13,C.SOFT)

func _underline(row: Control) -> void:
	var thumb: Control = row.get_child(0)
	row.draw_colored_polygon(C.slant(thumb.get_rect().grow_individual(0,1,5,2),4),C.pigment())
	if row.get_index()<_rows.get_child_count()-1:
		row.draw_line(Vector2(0,row.size.y-1),row.size-Vector2(6,1),Color(C.WHITE,.18))

func _read_skills(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)) and event.pressed:
		_drag_y = event.position.y+_skills.scroll_vertical
	elif event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		_skills.scroll_vertical = roundi(_drag_y-event.position.y)
	elif event.is_action_pressed("ui_down",true) or event.is_action_pressed("ui_up",true):
		var before := _skills.scroll_vertical
		_skills.scroll_vertical += 58 if event.is_action_pressed("ui_down",true) else -58
		if before!=_skills.scroll_vertical: _skills.accept_event()
