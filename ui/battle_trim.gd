## 庭院和尖塔共用的计时、阶段与本方名牌。输入由相邻按钮处理。
class_name BattleTrim
extends Control

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/battle_print.gd")
const Ink = preload("res://ui/mofeng.gd")
var tower := false
var compact := false
var player: PlayerState
var remaining := 0.0
var total := 0.0
var safe := Rect2()
var court: BattleCourt
var _displayed := []
var _portrait_id := ""
var _portrait_sheet: Texture2D

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if not court or not safe.has_area() or not is_visible_in_tree():return
	# 天色、头像数值和计时未变化时保留已提交的绘制指令。
	var ui:=get_parent()
	var values:=[court.scene_id,ui.round_label.text,ui.phase_label.text,ui.timer_label.visible,
		ceili(remaining),ui.hud.location.text,ui.hud.waiting.text,ui._pending_reveals.size(),
		ui.action_panel.visible,ui.target_panel.visible,ui.gesture_panel.visible,ui._odd_even_panel.visible,
		ui.players_container.visible_count()]
	if player:
		var unit:ArenaUnit=ui.players_container.cards.get(player.player_id)
		values.append_array([player.character,player.hp,player.get_max_hp(),player.energy,player.gate_count,
			player.bell_count,player.ftg_marks,player.phantom_count,player.is_alive,unit.shown_hp() if unit else player.hp,unit.trailing_hp() if unit else player.hp])
	if values!=_displayed:
		_displayed=values
		queue_redraw()

func _fade(top: float, bottom: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0,top),Vector2(size.x,top),Vector2(size.x,bottom),Vector2(0,bottom)]),PackedColorArray([a,a,b,b]))

# 同步现有阶段和限时。输入一旦开放，战果就让位给当前操作。
func _draw() -> void:
	if not court or not safe.has_area():return
	var ui := get_parent()
	var ink := Print.plate(court.scene_id)
	var tint := Print.pigment(court.scene_id)
	var gold := Print.accent(court.scene_id)
	_fade(0,safe.position.y+88,Color(Print.INK,.50),Color(Print.INK,0))
	_fade(safe.end.y-168,size.y,Color(Print.INK,0),Color(Print.INK,.83))
	var num: String = ui.round_label.text.trim_prefix("R").pad_zeros(2) if ui.round_label.text.begins_with("R") else "–"
	var living: int = ui.players_container.visible_count()
	# 两排密集站位的首张名牌从 y64 开始，回合副签收在 y60 以上。
	var dense:=living>=6
	var top:=32 if dense else 39
	var sub:=20 if dense else 26
	draw_set_transform(safe.position+Vector2(18,10 if dense else 14),-.05)
	Print.flag(Rect2(0,0,145,top),tint).draw(self)
	draw_polyline(PackedVector2Array([Vector2(67,0),Vector2(6,0),Vector2(-2,top+2),Vector2(133,top+2)]),gold,2,true)
	Print.dots(self,Vector2(119,4),false,true)
	Print.label(self,"第",Rect2(14,2,22,top-4),17 if dense else 18,Print.PAPER,900,true)
	Print.label(self,"回合",Rect2(83,2,43,top-4),17 if dense else 18,Print.PAPER,900,true)
	Print.label(self,num,Rect2(36,-2,45,top+1),27 if dense else 31,gold,950,true)
	var divider := 100 if tower else 78
	var bar := Print.Bands.new()
	bar.add(Rect2(7,top-3,divider+67,sub),8,Print.INK)
	bar.add(Rect2(divider,top-5+sub*.5,3,3),0,gold)
	bar.draw(self)
	Print.label(self,ui.hud.location.text,Rect2(14,top-3,divider-14,sub),12,Print.PAPER)
	Print.label(self,"%d 人存活"%living,Rect2(divider+6,top-3,56,sub),12,Print.PAPER)
	draw_set_transform(Vector2.ZERO)
	var title: String = ui.phase_label.text
	if title=="选择你的手势": title="选择手势"
	if title.is_empty(): title="准备开局"
	var decision := _locked_hand(ui)
	if not decision.is_empty(): title="等待揭示"
	var timed: bool = ui.timer_label.visible and remaining>0 and total>0
	var y := safe.position.y+12
	var width := clampf(S.font(900).get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+52,144,296)
	var w := width + (62 if timed else 0)
	var x := safe.get_center().x-w*.5
	var banner := Print.flag(Rect2(x,y,w,43),ink)
	banner.add(Rect2(x,y+41,w-8,2),0,gold)
	for side in [x-13,x+w-5]:
		for dx in [0,6]:
			banner.add(Rect2(side+dx,y+4,10 if dx==0 else 13,35),7,gold)
	var token := Rect2(x+w-66,y+6,58,31)
	if timed:banner.add(token,6,Color("#d63226") if remaining<=5 else gold)
	banner.draw(self)
	Print.label(self,title,Rect2(x+16,y,width-32,41),22,Print.PAPER,900)
	if timed:
		var dark := Print.PAPER if remaining<=5 else Print.INK
		var c := token.position+Vector2(15,16)
		draw_circle(c,5,dark,false,1.6,true)
		draw_line(c-Vector2(2,7),c+Vector2(2,-7),dark,1.6,true)
		draw_polyline(PackedVector2Array([c+Vector2(0,-3),c,c+Vector2(2,1)]),dark,1.3,true)
		Print.label(self,str(ceili(remaining)),Rect2(token.position+Vector2(21,0),Vector2(29,30)),20,dark,900)
	if player: _ticket()
	if ui.target_panel.visible:
		var r: Rect2 = ui.target_panel.get_rect().grow_individual(17,5,12,5)
		Print.flag(r,Color(ink,.96),9).draw(self)
		draw_line(r.position+Vector2(9,0),Vector2(r.end.x,r.position.y),gold,2)
	elif ui.action_panel.visible:
		var help := "选择技能 · 长按查看详情"
		var row: Rect2 = ui.action_panel.get_rect()
		Print.label(self,help,Rect2(row.position.x,safe.end.y-27,row.size.x,24),13,Print.PAPER,750,true)
	elif not ui.gesture_panel.visible and not ui._odd_even_panel.visible:
		var message: String = ui.hud.waiting.text
		if not decision.is_empty():
			message=decision
		elif message.is_empty() and player and player.is_alive:
			match ui._current_phase_for_timer:
				GameManager.GamePhase.RESOLVING, GameManager.GamePhase.TIEBREAK_RESOLVING:
					message="手势揭示中"
				GameManager.GamePhase.TIEBREAK_INPUT:
					message="晋级者加赛"
				GameManager.GamePhase.GESTURE_INPUT:
					message="等待其他玩家"
		if message: _notice(message,gold)

# 已锁定仅公开自己的手势；加赛时只数本次晋级的座位。
func _locked_hand(ui: Node) -> String:
	if not player or not player.is_alive or ui.is_spectating or ui.gesture_panel.visible:
		return ""
	var extra: bool = ui._current_phase_for_timer==GameManager.GamePhase.TIEBREAK_INPUT
	if not extra and ui._current_phase_for_timer!=GameManager.GamePhase.GESTURE_INPUT:
		return ""
	var participants: Array = ui._tiebreak_candidate_ids if extra else GameManager._rps_participants
	var mine := ""
	var decided := {}
	for entry in ui._pending_reveals:
		if entry.player_id not in participants: continue
		decided[entry.player_id]=true
		if entry.player_id==player.player_id: mine=entry.gname
	if mine.is_empty(): return ""
	var left := participants.size()-decided.size()
	return "已出%s · 还差 %d 人"%[mine,left] if left>0 else "已出%s · 全员已选"%mine

func _notice(value: String, gold: Color) -> void:
	var span := clampf(S.font(800).get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,90,356)
	var r := Rect2(safe.end-Vector2(span+19,65),Vector2(span,38))
	var shape := Print.slant(r.grow_individual(96,0,21,0))
	var a := Color(Print.INK,0)
	var b := Color(Print.INK,.84)
	draw_polygon(shape,PackedColorArray([a,b,b,a]))
	StarStyle._line(get_canvas_item(),r.position+Vector2(-96,38),r.end+Vector2(14,0),Color(gold,0),gold,1.5)
	for i in 2:
		var tag := Rect2(r.position+Vector2(-23+9*i,11),Vector2(8+i*2,17))
		draw_colored_polygon(Print.slant(tag,5),gold)
	Print.label(self,value,r,17,Print.PAPER,850,true)

# 同一套选人原画按角色眼位取景，八门状态切换相应形态。
func ticket_origin() -> Vector2:
	if compact:return Vector2(safe.position.x+8,safe.end.y-122)
	return Vector2(safe.position.x+16,safe.end.y-117)

func _ticket() -> void:
	var id := CharacterRegistry.id_for(player.character)
	if id=="mightgai" and player.gate_count>=8:id="mightgai_gate"
	if _portrait_id!=id:
		_portrait_id=id
		_portrait_sheet=ProfileArt.sheet_for(id)
	var unit:ArenaUnit=get_parent().players_container.cards.get(player.player_id)
	var life:=unit.shown_hp() if unit else player.hp
	var trail:=unit.trailing_hp() if unit else life
	var detail:=""
	match id:
		"mightgai","mightgai_gate":detail="八门 · %d"%player.gate_count
		"hashirama":detail="钟 · %d"%player.bell_count
		"shisui_new":detail="幻影 · %d"%player.phantom_count
	var grid:=Ink.new(self,ticket_origin())
	if compact:
		_small_ticket(grid,id,life,trail,detail)
	else:
		grid.art(Rect2(0,0,364,104),Rect2(0,100,364,104))
		_portrait(grid)
		var parts:=player.character.character_name.trim_suffix("）").split("（")
		var extra:="八门全开" if id=="mightgai_gate" else (parts[1] if parts.size()>1 else "")
		grid.label(parts[0],Rect2(104,4,103,26),20,Ink.heading)
		if extra:grid.label(extra,Rect2(210,10,122,21),14,Ink.minor,Color("#cfdbed"))
		grid.meter(Rect2(111,41,145,13),life,player.get_max_hp(),trail,true)
		grid.health(Rect2(262,34,64,26),life,player.get_max_hp(),true)
		grid.energy(Vector2(122 if player.energy>=100 else 124,74),player.energy,true)
		grid.label("气",Rect2(142 if player.energy>=10 else 138,64,13,20),13,Ink.names,Ink.GOLD)
		if id=="minato":grid.kunai(Rect2(165,60,106,30),player.ftg_marks)
		if detail:grid.label(detail,Rect2(165,60,106,30),15,Ink.names,Ink.GOLD)
	grid.finish()

func _portrait(grid:Ink) -> void:
	var factor:=.51 if compact else .93
	var offset:=Vector2(0,1 if compact else 0)
	var c:=((offset+Vector2(58,58)*factor)*grid.scale).round()
	var unit:=factor*grid.scale.y
	draw_circle(c,53*unit,Ink.INK,true,-1,true)
	draw_circle(c,51*unit,Color("#204887"),true,-1,true)
	if _portrait_sheet:
		var face:Vector3=SkyRoster.PortraitTile.FACES.get(_portrait_id,Vector3(904,250,448))
		var span:=face.z*1.13
		var source:=Vector2(face.x-span*.55,maxf(0,face.y-span*.31))
		var dims:=_portrait_sheet.get_size()
		BattleOrb.round_art(self,_portrait_sheet,c,50*unit,Rect2(source/dims,Vector2.ONE*span/dims))
	elif player.character.portrait:
		BattleOrb.round_art(self,player.character.portrait,c,50*unit)
	Ink.piece(self,grid.rect(Rect2(offset,Vector2(119,119)*factor)),Rect2(0,216,119,119))

func _small_ticket(grid:Ink,id:String,life:float,trail:float,detail:String) -> void:
	draw_colored_polygon(Print.slant(grid.rect(Rect2(0,6,140,106)),6*grid.scale.x),Ink.INK)
	grid.art(Rect2(42,0,104,26),Rect2(200,0,186,44))
	grid.label(CharacterRegistry.short_name(player.character),Rect2(58,2,74,21),15,Ink.names)
	var maximum:=player.get_max_hp()
	grid.label(Print.hp_text(life,maximum),Rect2(60,24,70,22),15,Ink.digits,Ink.CORAL if life<=maximum*.25 else Ink.PAPER)
	grid.meter(Rect2(63,48,64,7),life,maximum,trail,true)
	grid.energy(Vector2(27,72),player.energy,true)
	if id=="minato":grid.kunai(Rect2(49,60,86,24),player.ftg_marks)
	if detail:grid.label(detail,Rect2(48,60,84,24),14,Ink.names,Ink.GOLD)
	draw_rect(grid.rect(Rect2(10,86,118,1)),Color("#52627b"))
	_portrait(grid)
