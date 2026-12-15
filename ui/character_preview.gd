## 经典、尖塔和联机使用相同的角色资料与技能卷页。
class_name CharacterPreview
extends Panel

const S = preload("res://ui/sky_theme.gd")
var _portrait := SkyActor.new()
var _gallery := ProfileArt.new()
var _expand: Button
var _character: CharacterData
var _skills := ScrollContainer.new()
var _rows := VBoxContainer.new()
var _name: Label
var _class_text: Label
var _stats: Label
var _stage: Button
var _skill_count: Label
var _rule: Control
var _orbit := 0.0
var _accent := S.GOLD

func _ready() -> void:
	add_theme_stylebox_override("panel",S.plate(S.Plate.Kind.COVER))
	_stage = S.button(self,"")
	for key in ["normal","hover","pressed","disabled"]:
		_stage.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	_stage.draw.connect(_draw_stage)
	_stage.pressed.connect(func(): _portrait.play("cast"))
	_stage.add_child(_portrait)
	_portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,6)
	_name = S.label(self,"",22,S.IVORY,750)
	_class_text = S.label(self,"",14,S.GOLD,700)
	_stats = S.label(self,"",14,Color("#d1e3f7"))
	_skill_count = S.label(self,"",14,S.GOLD,700)
	_rule = S.rule(self)
	add_child(_skills)
	_skills.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.scroll_skin(_skills)
	_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation",0)
	_skills.add_child(_rows)
	_expand = S.button(self,"立绘")
	S.button_surface(_expand,S.Plate.Kind.SLOT,true,14)
	_expand.pressed.connect(_toggle_art)
	add_child(_gallery)
	_gallery.hide()
	_gallery.closed.connect(_toggle_art)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var d := size.x
	var compact := d < 390 or size.y < 352
	var side := 94 if compact else 108
	var x := side+26
	S.place(_stage,10,6,side,side)
	S.place(_name,x,10,d-x-10,36)
	S.place(_class_text,x,44,d-x-83,24)
	S.place(_expand,d-72,34,58,42)
	S.place(_gallery,0,0,d,size.y)
	S.place(_stats,x,68 if compact else 77,d-x-10,26)
	_stats.add_theme_font_size_override("font_size",12 if compact else 14)
	S.place(_skill_count,18,side+4,80,24)
	S.place(_rule,91,side+12,d-110,8)
	S.place(_skills,14,side+31,d-28,size.y-side-41)

func _process(delta: float) -> void:
	if SettingsManager.reduced_fx or not _stage.is_visible_in_tree(): return
	var tick := int(_orbit*24)
	_orbit = fmod(_orbit+delta,TAU*6.0)
	if tick != int(_orbit*24): _stage.queue_redraw()

func _draw_stage() -> void:
	var c := _stage.size*.5
	var r := c.x*.91
	var t := _orbit/6.0
	for i in 9:
		_stage.draw_circle(c,r*(1.08-i*.096),Color(_accent,.044))
	_stage.draw_circle(c,r,Color(S.GOLD,.32),false,1.0,true)
	for i in 4:
		var a := t+i*PI*.5
		_stage.draw_arc(c,r-3,a+.07,a+1.15,24,Color(_accent,.65),1.0,true)
		var p := c+Vector2.from_angle(a)*r
		S.compass(_stage,p,5.0 if i%2 else 3.2,S.GOLD)
	_stage.draw_set_transform(Vector2(c.x,_stage.size.y-8),0,Vector2(1,.21))
	_stage.draw_circle(Vector2.ZERO,r*.82,Color("#03112795"))
	for radius in [.65,.9]:
		_stage.draw_circle(Vector2.ZERO,r*radius,Color(_accent,.78),false,1.35,true)

func _toggle_art() -> void:
	_show_art(not _gallery.visible)

func _show_art(on: bool) -> void:
	for node in [_stage,_name,_class_text,_stats,_skill_count,_rule,_skills,_expand]:
		node.visible = not on
	_expand.visible = not on and _character!=null and _portrait.identity in ProfileArt.IDS
	if on:
		_gallery.display(_character,_range(_character.skills[0]))
	else:
		_gallery.close()

func display(cd: CharacterData) -> void:
	var keep_art := _gallery.visible
	_character = cd
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_skills.scroll_vertical = 0
	if not cd:
		_show_art(false)
		_stage.hide()
		_rule.hide()
		_name.text = "选择角色"
		_class_text.text = "点选左侧角色加入队伍"
		_stats.text = ""
		_skill_count.text = ""
		return
	_portrait.setup(cd)
	_stage.disabled = _portrait.sheet == null
	_stage.tooltip_text = "点击预览角色动作" if _portrait.sheet else cd.character_name
	_accent = SkyActor.ACCENTS[_portrait.role]
	_stage.queue_redraw()
	if not SettingsManager.reduced_fx:
		_portrait.play("pose")
		S.reveal(_portrait,.16)
		S.reveal(_rows,.17)
	_name.text = cd.character_name
	_name.add_theme_font_size_override("font_size",17 if _name.text.length() > 10 else 21)
	_class_text.text = "  /  ".join(cd.tags) + "     ·     " + (cd.grade if cd.grade != "" else "C") + " 级"
	var basic := cd.skills[0]
	_stats.text = "生命 %s    普攻 %d 气    射程 %s" % [str(float(cd.max_hp)).trim_suffix(".0"),basic.energy_cost,_range(basic)]
	_skill_count.text = "技能    %02d" % cd.skills.size()
	for sk in cd.skills:
		var cost := SkillArt.cost(null,sk)
		if sk.is_limited: cost += "  ·  限定"
		if sk.skill_name == "投影": cost += "  ·  准备"
		_skill_row(SkillArt.short_name(sk),cost,sk.description,SkillArt.icon(cd,sk))
	_show_art(keep_art and _portrait.identity in ProfileArt.IDS)

func _range(skill: SkillData) -> String:
	if skill.max_range >= 999: return "全场"
	return str(skill.max_range) if skill.min_range == skill.max_range else "%d–%d" % [skill.min_range,skill.max_range]

func _skill_row(title: String, price: String, description: String, icon: Texture2D) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	row.custom_minimum_size.y = 55
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.draw.connect(_underline.bind(row))
	_rows.add_child(row)
	SkillArt.framed(row,icon,48)
	var space := MarginContainer.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	space.size_flags_vertical = SIZE_SHRINK_CENTER
	for margin in ["top","bottom","right"]:
		space.add_theme_constant_override("margin_"+margin,7 if margin=="right" else 4)
	row.add_child(space)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",2)
	space.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var name_label := S.label(header,title,16,S.IVORY,700)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	var cost := S.label(header,price,13,S.JADE,650,HORIZONTAL_ALIGNMENT_RIGHT)
	cost.clip_text = false
	var desc := S.label(body,description,13,Color("#c8daef"))
	desc.clip_text = false
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _underline(row: Control) -> void:
	var p := Vector2(65,row.size.y-1)
	StarStyle._line(row.get_canvas_item(),p,Vector2(row.size.x,p.y),Color("#7ba1cd72"),Color("#7ba1cd0c"))
