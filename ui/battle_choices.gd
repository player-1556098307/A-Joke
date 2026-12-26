## 战斗中的技能提示与候选项。技能来源保留到预览，投影时也能认出原角色。
class_name BattleChoices
extends RefCounted

const S = preload("res://ui/sky_theme.gd")

static func prompt(panel: PanelContainer, owner: PlayerState, key: String, title: String, hint: String, gap := 9) -> VBoxContainer:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",gap)
	panel.add_child(body)
	header(body,owner,key,title,hint)
	return body

# 普通按钮的样式与尺寸由 GameUI._center_overlay 统一应用。
static func answer(parent: Control, caption: String, submit: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(submit)
	parent.add_child(button)
	return button

static func confirm(parent: Control, accept: String, decline: String, submit: Callable, horizontal := false) -> void:
	if horizontal:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation",20)
		parent.add_child(row)
		parent = row
	answer(parent,accept,submit.bind(true))
	answer(parent,decline,submit.bind(false))

static func header(parent: Control, owner: PlayerState, key: String, title: String, hint: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 394
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	if owner:
		var art := SkillArt.named(owner.character,key,owner.gate_count>=8)
		if art:
			SkillArt.framed(row,art,72)
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 294
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(body)
	S.wrapped_label(body,title,20,S.GOLD,720)
	S.wrapped_label(body,hint,14,S.IVORY)
	S.rule(parent)

class Target extends Button:
	var actor: PlayerState
	var title: String
	var relation: String
	var ally := false

	func setup(p: PlayerState, local: int, team: int) -> void:
		actor = p
		ally = local == p.player_id or (team != 0 and team == p.team_id)
		relation = "我" if local == p.player_id else ("%d 号" % (p.player_id+1))
		if ally and local != p.player_id: relation = "友方 %d" % (p.player_id+1)
		title = CharacterRegistry.short_name(p.character)
		text = "%s · %s  %s血" % [relation,title,str(p.hp).trim_suffix(".0")]
		accessibility_name = text
		tooltip_text = p.player_name+" · "+p.character.character_name
		text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		custom_minimum_size = Vector2(209,56)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		S.button_surface(self,S.Plate.Kind.ROW)
		S.custom_caption(self)

	func _draw() -> void:
		var c := Vector2(29,size.y*.5)
		var lit := is_hovered() or has_focus()
		var ink := S.JADE if ally else S.GOLD
		draw_circle(c,21.5,ink if lit else Color(ink,.74),false,1.4,true)
		var face := actor.character.portrait
		if face:
			var s := face.get_size()
			var crop := Vector2.ONE*minf(s.x,s.y)
			BattleOrb.round_art(self,face,c,19.7,Rect2((s-crop)*.5/s,crop/s))
		else:
			S.compass(self,c,15,ink)
		var compact := size.x<295
		var label := title if compact else relation+"   ·   "+title
		draw_string(S.font(690),Vector2(60,c.y-2),label,HORIZONTAL_ALIGNMENT_LEFT,size.x-82,14 if compact else 16,S.IVORY)
		var tag := (relation+"   " if compact else "")+"生命 "+str(actor.hp).trim_suffix(".0")
		draw_string(S.font(560),Vector2(60,c.y+16),tag,HORIZONTAL_ALIGNMENT_LEFT,size.x-81,12,ink)
		if not compact:
			var start := Vector2(132,c.y+11)
			var bar := Vector2(size.x-174,0)
			draw_line(start,start+bar,Color("#8ab2d545"),4)
			draw_line(start,start+bar*clampf(actor.hp/maxf(.01,actor.get_max_hp()),0,1),ink,3.2)
		var a := Vector2(size.x-(11 if lit else 15),c.y)
		draw_polyline(PackedVector2Array([a+Vector2(-5,-6),a,a+Vector2(-5,6)]),S.GOLD if lit else S.MIST,1.7,true)

static func targets(parent: Control, ids: Array, local: int, choose: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 2 if ids.size() >= 4 else 1
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",6)
	parent.add_child(grid)
	var me := GameManager.get_player(local)
	for id in ids:
		var p := GameManager.get_player(id)
		if not p:
			continue
		var btn := Target.new()
		btn.setup(p,local,me.team_id if me else 0)
		grid.add_child(btn)
		btn.pressed.connect(choose.bind(id))

static func list(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(430,242)
	parent.add_child(scroll)
	S.scroll_skin(scroll)
	var entries := VBoxContainer.new()
	entries.add_theme_constant_override("separation",6)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(entries)
	return entries

static func option(parent: Control, actor: PlayerState, skill: SkillData, price: String) -> Button:
	var button := S.button(parent,"")
	S.button_surface(button,S.Plate.Kind.ROW)
	button.set_meta("choice_row",true)
	button.accessibility_name = skill.skill_name+" "+price
	button.custom_minimum_size = Vector2(400,74)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = skill.description
	var row := HBoxContainer.new()
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,8)
	row.add_theme_constant_override("separation",10)
	SkillArt.framed(row,SkillArt.icon(actor.character,skill,actor.gate_count>=8),55)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var headline := HBoxContainer.new()
	text.add_child(headline)
	S.label(headline,SkillArt.short_name(skill),15,S.IVORY,700).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status := S.label(headline,price,13,S.JADE,600,HORIZONTAL_ALIGNMENT_RIGHT)
	status.clip_text = false
	var desc := S.label(text,skill.description,12,S.MIST)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.y = 36
	desc.max_lines_visible = 2
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for child: Control in button.find_children("*","Control",true,false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button
