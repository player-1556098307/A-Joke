## 名牌与地面印记。标记和人物共用原座位的输入热区。
extends RefCounted

const Print = preload("res://ui/battle_print.gd")
const SIGILS = preload("res://assets/sky/court/return_sigils.svg")
const BRUSH = preload("res://assets/sky/court/sole_brush.svg")
const Ink = preload("res://ui/mofeng.gd")
const GOLD := Ink.GOLD
const BADGE_HEIGHT := 24.
const BADGE_WIDTH := 108.
const FOLD_DAY := Color("#e1c893")
const FOLD_NIGHT := Color("#a39375")

# 窄屏两排共用可见宽度，给相邻座位的瞄准序号留出一列。
static func nameplate(size:Vector2, safe_width:=960.) -> Rect2:
	var width:=clampf(floorf(safe_width*.22)-67.,144.,178.)
	return Rect2(roundf(size.x*.5)-width*.5,-5,width,42)

static func paint(unit:Control, over:bool) -> void:
	var p:PlayerState=unit.player
	if not p.is_alive and not unit.has_pending_hp():return
	var me:bool=p.player_id==unit.self_id
	var hot:bool=unit.selection and unit.valid
	var stage:String=unit.court.scene_id
	var accent:=Print.accent(stage)
	var field:=unit.get_parent()
	var close:bool=field.stage.framing.isolated
	if not field.stage.active and not field.portrait_visible and unit.marker()!=0.:
		var origin:=unit.size*Vector2(.5,1.)
		var scale:float=unit.size.x/118.
		var ring:=Rect2(origin-Vector2(61,19)*scale,Vector2(122,44)*scale)
		if unit.visible_badges:ring=Rect2(origin-Vector2(61,18)*scale,Vector2(122,25)*scale)
		Ink.piece(unit,ring,Rect2(122,216,122,44),Color("#ff7958") if unit.marked else Color.WHITE)

	var plate:Rect2=unit.plate_rect()
	if close:
		var shot:Dictionary=field.stage.framing.cue
		if p.player_id!=shot.actor and p.player_id!=shot.target:return
		var safe:=Print.S.safe_area(field.size)
		var left:bool=(shot.actor==p.player_id)==(shot.sign_x>0.)
		plate.position=Vector2(safe.position.x+24. if left else safe.end.x-24.-plate.size.x,safe.position.y+82.)-unit.position
	var flag:="我" if me else ("友" if unit.ally else ("敌" if p.team_id else ""))
	var title:=CharacterRegistry.short_name(p.character)
	var a:=plate.position
	var width:=plate.size.x+8.
	var grid:=Ink.new(unit,a-Vector2(4,3 if over else 1))
	grid.art(Rect2(0,0,width,44),Rect2(200 if me else 0,0,186,44))
	var lit:bool=unit.focus or hot or over or unit.inspected_badge>=0
	if lit:unit.draw_rect(grid.rect(Rect2(14,41,width-26,1)),GOLD)
	if flag:
		var chip:=Rect2(12,4,19,18)
		grid.art(chip,Rect2(120 if me else (144 if unit.ally else 168),216,19,18))
		grid.label(flag,chip,13,Ink.names,Ink.INK)
	var right:=grid.energy(Vector2(width-12,13.5),p.energy)
	var left:=36. if flag else 14.
	grid.label(title,Rect2(left,4,right-left-4,19),16 if width>=176. else 15,Ink.names,Ink.PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	var life:float=unit.shown_hp()
	var maximum:=p.get_max_hp()
	var room:=Ink.health_room(maximum)
	grid.meter(Rect2(14,26,width-30-room,10),life,maximum,unit.trailing_hp(),me or unit.ally)
	grid.health(Rect2(width-12-room,22,room,18),life,maximum)
	if life<=maximum*.25:grid.art(Rect2(-7,22,18,18),Rect2(208,216,18,18))
	grid.finish()
	if close:return
	var text:=_intent(unit,me,hot)
	unit.intent_box=_intent_box(unit,a,text)
	if text:
		var inverse:bool=not unit.selection and (unit.intent.text=="就绪" or unit.focus and not unit.advancing)
		var face:=Color("#ba263b") if hot else (Print.pigment(stage) if unit.advancing else Print.plate(stage))
		var cell:Rect2=unit.intent_box
		var narrow:=cell.size.x<56.
		var pad:=2. if narrow else 3.
		if narrow:text=text.replace("·","").replace("  "," ")
		Print.flag(cell,accent if inverse else face,2 if narrow else 4).draw(unit)
		Print.label(unit,text,cell.grow_individual(-pad,0,-pad,0),12,Print.INK if inverse else Print.PAPER,850)
	place_badges(unit)
	unit.badge_canvas.queue_redraw()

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
	var w:=nameplate(unit.size,safe.size.x).size.x
	var left:bool=unit.hud_left(unit.position.x+a.x+w*.5<safe.get_center().x)
	var inset:=15. if unit.shown_hp()<=unit.player.get_max_hp()*.25 else 7.
	var x:=a.x-width-inset if left else a.x+w+7
	x=clampf(x,safe.position.x+3-unit.position.x,safe.end.x-unit.position.x-width-3)
	var tag:=Rect2(x,a.y+13,width,21)
	var arena:=unit.get_parent()
	if arena.travel>=1.:
		# 高窗口的侧排脚点可能正对前排瞄准签，提前给完整印记留位。
		for id in arena.seats:
			var other:Control=arena.cards[id]
			if other==unit:continue
			# 同排印记共用名牌间的空位，左右两侧都为危血菱形留白。
			var plate:Rect2=other.plate_rect()
			plate.position+=other.position-unit.position
			if tag.position.y<plate.end.y and tag.end.y>plate.position.y:
				if left and plate.end.x<a.x:
					var cut:=clampf(plate.end.x+8.-tag.position.x,0.,maxf(0.,tag.size.x-44.))
					tag.position.x+=cut
					tag.size.x-=cut
				elif not left and plate.position.x>a.x+w:
					tag.size.x=minf(tag.size.x,maxf(44.,plate.position.x-15.-tag.position.x))
			# 斜后方是另一张脸时，只回收危血签的左沿，右沿与菱形保持原间隔。
			if left and inset>7. and tag.size.x>50. and tag.position.y>=plate.end.y:
				var side:=other.size.x
				var face:=Rect2(other.position-unit.position+Vector2(side*.28,42+side*.15),Vector2(side*.44,side*.28))
				if tag.intersects(face):
					tag.position.x=tag.end.x-50.
					tag.size.x=50.
			var foot:=Rect2(other.foot_anchor()-unit.position-Vector2(BADGE_WIDTH*.5,0),Vector2(BADGE_WIDTH,BADGE_HEIGHT))
			if tag.grow(3).intersects(foot):
				tag.position.y=foot.position.y-25. if tag.get_center().y<=foot.get_center().y else foot.end.y+4.
		if tag.size.x<56. and text.ends_with("  可选"):tag=tag.grow_individual(-2,0,-2,0)
	return tag

# 顺序、图形、数值单位和说明均供网页端复用。状态只读取权威快照。
static var schema:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_status.json"))

static func badges_for(p:PlayerState) -> Array:
	var out:=[]
	for rule:Dictionary in schema.items:
		var raw:Variant=p.get(rule.field)
		if not raw:continue
		var tint:=Color(schema.colors[rule.tone])
		var title:String=rule.label
		var icon:int=rule.icon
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
					icon=schema.singleShield.icon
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
		out.append([icon,tint,n,title,note,rule.field])
	return out

static func icon_cell(icon:int) -> Rect2:
	var cell:=SIGILS.get_size()/Vector2(schema.columns,schema.rows)
	return Rect2(Vector2(icon%int(schema.columns),icon/int(schema.columns))*cell,cell)

static func glyph(icon:int) -> AtlasTexture:
	var tile:=AtlasTexture.new()
	tile.atlas=SIGILS
	tile.region=icon_cell(icon)
	tile.filter_clip=true
	return tile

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
		var icon:=TextureRect.new()
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.texture=glyph(badge[0])
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(28,28)
		row.add_child(icon)
		var text:=VBoxContainer.new()
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(text)
		Print.S.wrapped_label(text,heading,14,badge[1],850)
		Print.S.wrapped_label(text,badge[4],13,Print.PAPER)
		Print.S.rule(list)
	if CharacterRegistry.id_for(unit.player.character)=="minato":Print.S.label(list,"飞雷神余量　×%d"%unit.player.ftg_marks,13,GOLD,750)
	if unit.player.is_ai_controlled:Print.S.label(list,"托管",13,Print.PAPER,750)

# 各座位共用脚下宽度。提位只改变显示顺序，详情和命中沿用原始索引。
static func _capacity(badges:Array) -> int:
	var used:=4.
	for i in mini(badges.size(),3):
		var count:int=badges[i][2]
		used+=20.+7*str(count).length() if count else 23.
		var extra:=badges.size()-i-1
		var fold:=14.+7*str(extra).length() if extra else 0.
		if i and used+fold>BADGE_WIDTH:return i
	return mini(3,badges.size())

static func _rank(field:String) -> int:
	match field:
		"paralyze_turns","knockdown_turns","skill_disabled_turns":return 4
		"shield":return 3
		"ftg_marked_by":return 2
		"jiedu_by":return 1
	return 0

static func _order(badges:Array,n:int) -> PackedInt32Array:
	var slots:=PackedInt32Array(range(n))
	for index in range(n,badges.size()):
		var victim:=n-1
		for i in n:
			if _rank(badges[slots[i]][5])<_rank(badges[slots[victim]][5]):victim=i
		if _rank(badges[index][5])>_rank(badges[slots[victim]][5]):slots[victim]=index
	for i in badges.size():
		if not slots.has(i):slots.append(i)
	return slots

static func _basis(badge:Array,last:bool) -> float:
	if not badge[2]:return 26.
	return (28. if last else 24.)+str(badge[2]).length()*5.

static func badge_at(unit:Control,point:Vector2) -> int:
	if not unit.status_box.has_point(point):return -1
	var x:float=point.x-unit.status_box.position.x
	for i in unit.badge_widths.size():
		x-=unit.badge_widths[i]
		if x<0. or i==unit.badge_widths.size()-1:return unit.badge_order[i]
	return -1

# 与网页的 flex 布局共用同一套基准宽度。折页按 0.35 倍收缩，每个入口至少 23。
static func _fit_slots(unit:Control) -> float:
	var n:=_capacity(unit.badges)
	if unit.visible_badges!=n or unit.badge_order.is_empty():
		unit.badge_order=_order(unit.badges,n)
		unit.visible_badges=n
	var extra:int=unit.badges.size()-n
	var widths:=PackedFloat32Array()
	var weights:=PackedFloat32Array()
	var total:=0.
	var weight:=0.
	for i in n+int(extra>0):
		var fold:=i==n
		var badge:Array=unit.badges[unit.badge_order[i]]
		var width:float=(36. if extra>9 else 27.) if fold else _basis(badge,i==unit.badges.size()-1)
		if unit.badges.size()==1:width=34.
		var pad:=1. if badge[2]>=10 else (2. if badge[2] else 0.)
		var shrink:float=(width-2.)*.35 if fold else width-pad
		widths.append(width)
		weights.append(shrink)
		total+=width
		weight+=shrink
	var w:=minf(BADGE_WIDTH,total)
	var loss:=total-w
	if loss>0.:
		for i in widths.size():
			if widths[i]-loss*weights[i]/weight<23.:
				loss-=widths[i]-23.
				weight-=weights[i]
				widths[i]=23.
				weights[i]=0.
		for i in widths.size():widths[i]-=loss*weights[i]/weight
	unit.badge_widths=widths
	return w

static func place_badges(unit:Control) -> void:
	var count:int=unit.badges.size()
	if not count or not unit.visible or unit.size.x<1. or (not unit.player.is_alive and not unit.has_pending_hp()):
		unit.status_box=Rect2()
		unit.visible_badges=0
		unit.badge_canvas.hide()
		unit.badge_order=PackedInt32Array()
		unit.badge_widths=PackedFloat32Array()
		return
	var width:float=_fit_slots(unit) if unit.badge_order.size()!=count else unit.status_box.size.x
	var foot:Vector2=unit.foot_anchor()
	unit.status_box=Rect2(foot-unit.position-Vector2(width*.5,0.),Vector2(width,BADGE_HEIGHT))
	unit.badge_canvas.position=unit.status_box.position
	unit.badge_canvas.show()
	if unit.marks.visible:
		unit.marks.position=unit.status_box.position
		unit.marks.size=unit.status_box.size

static func _fold(unit:Control,x:float,w:float,extra:int) -> void:
	var a:=x+3.
	var b:=x+w-1.
	var tint:=FOLD_NIGHT if unit.get_parent().night_folds else FOLD_DAY
	unit.badge_canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(a+3,3),Vector2(b,1),Vector2(b-1,10.35),Vector2(b-5,17.15),
		Vector2(a,18),Vector2(a+2,10.52),Vector2(a,11.71)]),tint)
	Print.label(unit.badge_canvas,"+"+str(extra),Rect2(a,2,b-a,17),12,Ink.INK,900)

static func _stamp(canvas:Node2D,badge:Array,x:float,w:float,last:bool,solo:bool) -> void:
	var field:String=badge[5]
	var key:=_rank(field)>0 or field in ["invincible_turns","nine_tails_invincible","immune_next_attack",
		"counter_stance","uchiha_stance","untargetable_turns","delayed_damages","niepan_active","burning","immortal_medal"]
	var side:=21. if key else 19.
	if not badge[2]:
		canvas.draw_texture_rect_region(SIGILS,Rect2(x+(w-side)*.5,(BADGE_HEIGHT-side)*.5,side,side),icon_cell(badge[0]))
		return
	if not solo:w-=7. if last else (1. if badge[2]>=10 else 2.)
	var text:=str(badge[2])
	var points:=12 if text.length()>1 else 13
	var font:=Print.S.font(900)
	var digits:=7. if text.length()==1 else text.length()*6.1
	side=clampf(w-digits,15.5,side-2.)
	x+=(w-side-digits)*.5
	canvas.draw_texture_rect_region(SIGILS,Rect2(x,10.5-side*.5,side,side),icon_cell(badge[0]))
	var y:float=(14.5 if last else 16.)+(font.get_ascent(points)-font.get_descent(points))*.5-1.
	var scale:=digits/font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	canvas.draw_set_transform(Vector2(x+side,y).round(),0,Vector2(scale,1.))
	canvas.draw_string_outline(font,Vector2.ZERO,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,1,Color("#080f21"))
	canvas.draw_string(font,Vector2.ZERO,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,Ink.PAPER)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_badges(unit:Control) -> void:
	if not unit.visible_badges:return
	var canvas:Node2D=unit.badge_canvas
	var r:Rect2=unit.status_box
	var solo:bool=unit.badges.size()==1
	var row:=int(unit.player.player_id==unit.self_id)+2*int(solo)
	var cell:=BRUSH.get_size()/Vector2(1,4)
	if solo:cell.x=cell.x*34./BADGE_WIDTH
	var pad:=2. if solo else 4.
	var brush:=Rect2(-pad,-5,r.size.x+pad*2.,33.)
	canvas.draw_texture_rect_region(BRUSH,brush,Rect2(Vector2(0,cell.y*row),cell))
	var inspected:int=unit.badge_order.find(unit.inspected_badge)
	var x:=0.
	for i in unit.badge_widths.size():
		var w:float=unit.badge_widths[i]
		var badge:Array=unit.badges[unit.badge_order[i]]
		var fold:bool=i==unit.visible_badges
		if i==inspected or fold and inspected>=i:
			var tone:Color=GOLD if fold else badge[1]
			canvas.draw_colored_polygon(Print.slant(Rect2(x,0,w,23),3),Color(tone,.22))
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(x,21),Vector2(x+w,20),Vector2(x+w*.88,22),Vector2(x,24)]),tone)
		if fold:_fold(unit,x,w,unit.badges.size()-i)
		else:_stamp(canvas,badge,x,w,i==unit.badges.size()-1,solo)
		x+=w
