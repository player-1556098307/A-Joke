## 名牌与地面印记。标记和人物共用原座位的输入热区。
extends RefCounted

const Print = preload("res://ui/battle_print.gd")
const SIGILS = preload("res://assets/sky/court/sigils.svg")
const GOLD := Color("#ffcc56")
const JADE := Color("#70f1de")
const CORAL := Color("#ff8568")
const EDGE := Color("#070e21")
const WIDTH := 144.
const BADGE_TOP := 43.
const BADGE_HEIGHT := 26.
const GAP := 2.

# 每种高亮色共享一份带透明描边的椭圆带，投影大小跟随当前站位。
static var _rings := {}

static func _ring(tint:Color) -> ArrayMesh:
	if _rings.has(tint):return _rings[tint]
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var stops:=[-2.3,-1.3,-.81,-.44,.44,.72,1.24,1.52,2.44,3.45]
	var inks:=[Color(tint,0),tint,tint,Print.PAPER,Print.PAPER,tint,tint,Print.INK,Print.INK,Color(Print.INK,0)]
	for arc:Vector2 in [Vector2(.24,2.86),Vector2(3.23,6.13)]:
		for i in 37:
			var v:=Vector2.from_angle(lerpf(arc.x,arc.y,i/36.))
			var normal:=(v*Vector2(.19,1)).normalized()*signf(v.y)*minf(1.,.22+mini(i,36-i)*.29)
			for k in stops.size():
				var idx:=points.size()
				points.append(v*Vector2(54,10.26)+normal*stops[k])
				colors.append(inks[k])
				if i and k:
					var prev:=idx-stops.size()
					indices.append_array([prev-1,prev,idx,prev-1,idx,idx-1])
	var mesh:=Print.mesh2d(points,colors,indices)
	_rings[tint]=mesh
	return mesh

static func nameplate(size:Vector2) -> Rect2:
	return Rect2(roundf(size.x*.5)-WIDTH*.5,-3,WIDTH,42)

static func paint(unit:Control, over:bool) -> void:
	var p:PlayerState=unit.player
	if not p.is_alive and not unit.has_pending_hp():return
	var stage:String=unit.court.scene_id
	var me:bool=p.player_id==unit.self_id
	var hot:bool=unit.selection and unit.valid
	var accent:=Print.accent(stage)
	var face:=Print.pigment(stage)
	if hot:face=Color("#ba263b")
	var panel:=Print.Bands.new()
	var ground := unit.size*Vector2(.5,1.)
	if (me or unit.focus or hot or over or unit.advancing) and not unit.get_parent().portrait_visible:
		var light := Color("#ff6342") if unit.marked else accent
		var radius := ground.x*.92
		unit.draw_mesh(_ring(light),null,Transform2D(0,Vector2.ONE*radius/54.,0,ground))
		if me:
			var tip := ground+Vector2(0,radius*.19+5)
			panel.polygon(PackedVector2Array([tip+Vector2(-9,-5),tip,tip+Vector2(9,-5),tip+Vector2(0,5)]),accent)
	var plate:Rect2=unit.plate_rect()
	if over:plate.position.y-=2
	var a:=plate.position
	var flag:="我" if me else ("友" if unit.ally else ("敌" if p.team_id else ""))
	var team:=JADE if me or unit.ally else CORAL
	var title:=CharacterRegistry.short_name(p.character)
	var title_color:=face if me or hot else Print.plate(stage)
	var trim:=accent if unit.focus or me or over else Color("#90a8c6")
	if unit.marked:trim=Color("#ffef87")
	panel.add(Rect2(a+Vector2(-1,1),plate.size+Vector2(1,1)),7,EDGE)
	panel.add(plate,7,trim,EDGE)
	panel.add(plate.grow(-1),7,title_color.lightened(.06),EDGE)
	panel.add(Rect2(a+Vector2(3,22),Vector2(136,18)),3,EDGE,Print.INK)
	if not flag.is_empty():
		panel.add(Rect2(a+Vector2(6,2),Vector2(23,19)),3,GOLD if me else team)
	else:
		panel.add(Rect2(a+Vector2(7,3),Vector2(7,17)),3,team)
	var energy:=p.energy>0
	var reserve:=energy_width(p.energy)
	var slot:=a+Vector2(142-reserve,2)
	panel.add(Rect2(slot,Vector2(reserve,19)),4,Color("#ffea98") if energy else EDGE,GOLD if energy else Color("#233559"))
	var life:float=unit.shown_hp()
	var maximum:=p.get_max_hp()
	var low:=life<=maximum*.25
	var amount:=Print.hp_text(life,maximum)
	var number_width:=health_width(amount)
	panel.meter(Rect2(a+Vector2(6,25),Vector2(129-number_width,12)),life,maximum,Color("#ff493d") if low else team,unit.trailing_hp())
	if low:
		panel.add(Rect2(a+Vector2(137-number_width,23),Vector2(number_width,16)),3,Color("#ac1933"))
		var warning:=a+Vector2(127-number_width,26)
		panel.add(Rect2(warning,Vector2(4,6)),1,Print.PAPER)
		panel.add(Rect2(warning+Vector2(-1,8),Vector2(3,3)),0,Print.PAPER)
	var text:=_intent(unit,me,hot)
	var inverse:bool=not unit.selection and (unit.intent.text=="就绪" or (unit.focus and not unit.advancing))
	unit.intent_box=_intent_box(unit,a,text)
	if text:
		var cell:Rect2=unit.intent_box
		panel.add(Rect2(cell.position+Vector2(-1,2),cell.size),4,EDGE)
		panel.add(cell,4,accent if inverse else (face if hot or unit.advancing else Print.plate(stage)))
	place_badges(unit)
	_badge_backgrounds(panel,unit,plate)
	var ink:=EDGE if energy else GOLD
	panel.bolt(slot+Vector2(10,9.5),12,ink)
	panel.draw(unit)
	var start:=30 if flag else 16
	Print.label(unit,title,Rect2(a+Vector2(start,1),Vector2(minf(142-reserve-start,title.length()*15+1),21)),15,Print.PAPER,900)
	if flag:Print.label(unit,flag,Rect2(a+Vector2(6,2),Vector2(22,19)),13,EDGE,900)
	Print.label(unit,str(p.energy)+"气",Rect2(slot+Vector2(16,0),Vector2(reserve-18,19)),13,ink,900)
	Print.label(unit,amount,Rect2(a+Vector2(137-number_width,22),Vector2(number_width,18)),13,Print.PAPER,900)
	if text:Print.label(unit,text,unit.intent_box.grow_individual(-3,0,-3,0),12,Print.INK if inverse else Print.PAPER,850)
	_badge_symbols(unit)

static func health_width(text:String) -> float:
	return maxf(41,Print.S.font(900).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+4)

static func energy_width(energy:int) -> float:
	return 44.+maxi(0,str(energy).length()-1)*7

static func _intent(unit:Control,me:bool,hot:bool) -> String:
	if unit.selection:
		if hot:return "%d  %s" % [unit.slot_key,"已瞄准" if unit.marked else "可选"]
		if me:return ""
		return "超出射程" if unit.out_of_range else "不可选"
	if unit.intent.text=="就绪":return "晋级·已选" if unit.advancing else "已选"
	if unit.advancing:return "晋级出拳"
	if unit.focus:return "行动"
	return "托管" if unit.player.is_ai_controlled else ""

static func _intent_box(unit:Control,a:Vector2,text:String) -> Rect2:
	if not text:return Rect2()
	var safe:=Print.S.safe_area(unit.get_parent().size)
	var width:=clampf(text.length()*12+10,37,61)
	var x:=a.x-width-4 if unit.hud_left(unit.position.x+a.x+WIDTH*.5<safe.get_center().x) else a.x+WIDTH+3
	x=clampf(x,safe.position.x+3-unit.position.x,safe.end.x-unit.position.x-width-3)
	return Rect2(x,a.y+13,width,21)

# 顺序、图形、数值单位和说明均供网页端复用。状态只读取权威快照。
static var schema:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_status.json"))

static func badges_for(p:PlayerState) -> Array:
	var out:=[]
	for rule:Dictionary in schema.items:
		var raw:Variant=p.get(rule.field)
		if not raw:continue
		var tint:=Color(schema.colors[rule.tone])
		var title:String=rule.label
		var note:String=rule.effect
		var n:=0
		match rule.value:
			"owners":
				n=raw.size() if raw.size()>1 else 0
				title=""
			"turns":
				n=int(raw)
				title+=" · 剩 %d 回合"%n
			"shield":
				if raw<0:
					tint=GOLD
					title=schema.singleShield.label
					note=schema.singleShield.effect
				else:
					n=int(raw)
					title+=" ×%d"%n
			"count":
				n=int(raw)
				title+=" ×%d"%n
			"glory":
				n=int(raw)
				title+=" · 已解锁" if p.glory_unlocked else " · %d/%d"%[n,PlayerState.GLORY_REQUIRED]
			"phase":
				n=int(raw)
				title+=" · 第 %d 阶段"%n
			"once":n=1
			"double":n=2
			"copy":title+=" · "+p.projected_skill.skill_name
			"delayed":
				n=int(raw[0].trigger_in)
				title=""
		out.append([int(rule.icon),tint,n,title,note])
	return out

static func icon_cell(icon:int) -> Rect2:
	var cell:=SIGILS.get_size()/Vector2(schema.columns,schema.rows)
	return Rect2(Vector2(icon%int(schema.columns),icon/int(schema.columns))*cell,cell)

static func show_details(list:VBoxContainer,unit:Control) -> void:
	var owners:PackedStringArray=unit.mark_labels(true)
	for badge:Array in unit.badges:
		var heading:String=badge[3]
		if heading.is_empty():
			if badge[0]==5:
				var ticks:=PackedStringArray()
				for hit in unit.player.delayed_damages:
					ticks.append("%s 伤 · %d 回合后 · %s"%[unit._number(hit.damage),hit.trigger_in,unit.source_label(hit.get("attacker_id",-1))])
				heading="延迟伤害\n"+"\n".join(ticks)
			else:
				heading=owners[0]
				owners.remove_at(0)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		list.add_child(row)
		var glyph:=AtlasTexture.new()
		glyph.atlas=SIGILS
		glyph.region=icon_cell(badge[0])
		var icon:=TextureRect.new()
		icon.texture=glyph
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(28,28)
		icon.self_modulate=badge[1]
		row.add_child(icon)
		var text:=VBoxContainer.new()
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(text)
		Print.S.wrapped_label(text,heading,14,badge[1],850)
		Print.S.wrapped_label(text,badge[4],13,Print.PAPER)
		Print.S.rule(list)
	if unit.player.ftg_marks:Print.S.label(list,"飞雷神余量　×%d"%unit.player.ftg_marks,13,GOLD,750)
	if unit.player.is_ai_controlled:Print.S.label(list,"托管",13,Print.PAPER,750)

static func _width(badge:Array) -> float:
	return 26. if badge[2]<=0 else 29.+str(badge[2]).length()*8

static func _more(count:int) -> float:
	return 14.+str(count).length()*8 if count>0 else 0.

static func badge_span(badges:Array,space:float) -> Vector2:
	var width:=0.
	var n:=0
	for i in mini(badges.size(),3):
		var w:=_width(badges[i])
		if i and width+w+_more(badges.size()-i-1)>space:break
		width+=w+GAP
		n+=1
	return Vector2(width+_more(badges.size()-n)-GAP,n) if n else Vector2.ZERO

static func place_badges(unit:Control) -> void:
	var count:int=unit.badges.size()
	unit.status_box=Rect2()
	unit.visible_badges=0
	if not count or unit.size.x<1.:return
	var arena:=unit.get_parent()
	var safe:=Print.S.safe_area(arena.size)
	var seat:Rect2=unit.hud_rect()
	var center:=seat.get_center().x
	var left:bool=unit.hud_left(center<arena.size.x*.5)
	var gap:=maxf(34,seat.size.x*.34)
	var edge:float=center+(-gap if left else gap)
	var space:=minf(116.,(edge-safe.position.x if left else safe.end.x-edge)-4.)
	# 前排贴近后排脚点时优先缩短徽章列，避免盖住相邻人物。
	for other:Control in arena.cards.values():
		if other==unit or not other.visible or not other.player.is_alive:continue
		var r:Rect2=other.hud_rect()
		var top:=seat.position.y+BADGE_TOP
		if r.end.y<=top or r.position.y-5>=top+BADGE_HEIGHT:continue
		var dist:=edge-r.get_center().x if left else r.get_center().x-edge
		if dist>0.:space=minf(space,dist-(WIDTH*.5+3 if top<r.position.y+42 else r.size.x*.44))
	var span:=badge_span(unit.badges,space)
	var width:=span.x
	unit.visible_badges=int(span.y)
	var x:=clampf(edge-width if left else edge,safe.position.x+3,safe.end.x-width-3)
	unit.status_box=Rect2(Vector2(roundf(x),seat.position.y+BADGE_TOP)-unit.position,Vector2(width,BADGE_HEIGHT))
	if unit.marks.visible:
		unit.marks.position=unit.status_box.position
		unit.marks.size=unit.status_box.size

static func _badge_backgrounds(panel:Print.Bands,unit:Control,plate:Rect2) -> void:
	if not unit.visible_badges:return
	var at:Vector2=unit.status_box.position
	# 上沿沿用名札切角，以小铆扣联结，不占用图案与数字的空间。
	var left:=at.x<plate.get_center().x
	var stud:float=unit.status_box.end.x-10 if left else at.x+10
	var tint:Color=unit.badges[unit.visible_badges-1 if left else 0][1]
	var grip:=Rect2(stud-5,plate.end.y-2,10,at.y-plate.end.y+4)
	panel.add(grip,1,EDGE)
	panel.add(grip.grow(-1),1,tint,tint.darkened(.42))
	panel.add(Rect2(at+Vector2(4,-1),Vector2(unit.status_box.size.x-6,2)),1,EDGE)
	panel.add(Rect2(at+Vector2(5,-1),Vector2(unit.status_box.size.x-8,1)),1,tint)
	for i in unit.visible_badges:
		var badge:Array=unit.badges[i]
		var tone:Color=badge[1]
		var w:=_width(badge)
		var cell:=Rect2(at,Vector2(w,BADGE_HEIGHT))
		panel.add(cell,4,EDGE)
		panel.add(cell.grow(-1),4,tone,Color("#536584"))
		if badge[2]>0:panel.add(cell.grow(-2),3,Print.plate(unit.court.scene_id),EDGE)
		panel.add(Rect2(at+Vector2(2,2),Vector2(22,22)),3,tone.lightened(.37),tone.darkened(.05))
		panel.add(Rect2(at+Vector2(5,2),Vector2(17,1)),0,Color(1,1,1,.67))
		at.x+=w+GAP
	var extra:int=unit.badges.size()-unit.visible_badges
	if extra:
		var cell:=Rect2(at,Vector2(_more(extra)-GAP,BADGE_HEIGHT))
		panel.add(cell,3,EDGE)
		panel.add(cell.grow(-1),3,Print.plate(unit.court.scene_id))

static func _badge_symbols(unit:Control) -> void:
	var at:Vector2=unit.status_box.position
	for i in unit.visible_badges:
		var badge:Array=unit.badges[i]
		var icon:int=badge[0]
		var source:=icon_cell(icon)
		unit.draw_texture_rect_region(SIGILS,Rect2(at+Vector2(3,3),Vector2(20,20)),source,EDGE)
		var w:=_width(badge)
		if badge[2]>0:
			Print.label(unit,str(badge[2]),Rect2(at+Vector2(22,1),Vector2(w-25,24)),14,Print.PAPER,900)
		at.x+=w+GAP
	var extra:int=unit.badges.size()-unit.visible_badges
	if extra:Print.label(unit,"+"+str(extra),Rect2(at,Vector2(_more(extra)-GAP,BADGE_HEIGHT)),12,GOLD,900)
