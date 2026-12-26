## 庭院和尖塔共用的计时、阶段与本方名牌。输入由相邻按钮处理。
class_name BattleTrim
extends Control

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/battle_print.gd")
var tower := false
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
			player.bell_count,player.ftg_marks,player.phantom_count,player.is_alive,minf(unit.trail_age,.34) if unit else 0.])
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
	draw_set_transform(safe.position+Vector2(18,14),-.05)
	Print.flag(Rect2(0,0,145,39),tint).draw(self)
	draw_polyline(PackedVector2Array([Vector2(67,0),Vector2(6,0),Vector2(-2,41),Vector2(133,41)]),gold,2,true)
	Print.dots(self,Vector2(119,4),false,true)
	Print.label(self,"第",Rect2(14,2,22,35),18,Print.PAPER,900,true)
	Print.label(self,"回合",Rect2(83,2,43,35),18,Print.PAPER,900,true)
	Print.label(self,num,Rect2(36,-2,45,40),31,gold,950,true)
	var divider := 100 if tower else 78
	var bar := Print.Bands.new()
	bar.add(Rect2(7,36,divider+67,26),8,Print.INK)
	bar.add(Rect2(divider,47,3,3),0,gold)
	bar.draw(self)
	Print.label(self,ui.hud.location.text,Rect2(14,36,divider-14,26),12,Print.PAPER)
	Print.label(self,"%d 人存活"%living,Rect2(divider+6,36,56,26),12,Print.PAPER)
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
	if player: _ticket(tint,ink,gold)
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
func _ticket(tint: Color, ink: Color, gold: Color) -> void:
	var id := CharacterRegistry.id_for(player.character)
	if id=="mightgai" and player.gate_count>=8: id="mightgai_gate"
	if _portrait_id!=id:
		_portrait_id=id
		_portrait_sheet=ProfileArt.sheet_for(id)
	var at := Vector2(safe.position.x+14,safe.end.y-123)
	draw_set_transform(at)
	draw_colored_polygon(Print.slant(Rect2(52,27,258,65),12),ink)
	var c := Vector2(54,61)
	draw_circle(c+Vector2(-2,3),50,Print.INK,true,-1,true)
	draw_circle(c,48,tint,true,-1,true)
	draw_circle(c,48,gold,false,2,true)
	if _portrait_sheet:
		var face: Vector3 = SkyRoster.PortraitTile.FACES.get(id,Vector3(904,250,448))
		var span := face.z*1.13
		var source := Vector2(face.x-span*.55,maxf(0,face.y-span*.31))
		var dims := _portrait_sheet.get_size()
		if source.y>0:
			BattleOrb.round_art(self,_portrait_sheet,c,47,Rect2(source/dims,Vector2.ONE*span/dims))
		else:
			var shape := PackedVector2Array([Vector2(2,0),Vector2(106,0),Vector2(105,73),Vector2(93,92),Vector2(75,104),Vector2(54,108),Vector2(34,104),Vector2(14,92),Vector2(1,73)])
			var uv := PackedVector2Array()
			for p in shape: uv.append((source+p*span/108.0)/dims)
			draw_colored_polygon(shape,Color.WHITE,uv,_portrait_sheet)
	elif player.character.portrait:
		BattleOrb.round_art(self,player.character.portrait,c,45)
	var parts := player.character.character_name.trim_suffix("）").split("（")
	var extra := "八门全开" if id=="mightgai_gate" else (parts[1] if parts.size()>1 else "")
	var name_w := clampf(parts[0].length()*20+30,90,195 if extra.is_empty() else 115)
	draw_set_transform(at+Vector2(96,18),-.045)
	var name_tag := Print.flag(Rect2(0,0,name_w,34),tint)
	name_tag.add(Rect2(0,32,name_w-7,2),0,gold)
	name_tag.draw(self)
	Print.label(self,parts[0],Rect2(10,0,name_w-20,31),20,Print.PAPER,900,true)
	if extra: Print.label(self,extra,Rect2(name_w+4,11,192-name_w,23),12,Print.PAPER)
	draw_set_transform(at)
	var unit:ArenaUnit=get_parent().players_container.cards.get(player.player_id)
	var life:=unit.shown_hp() if unit else player.hp
	var maximum:=player.get_max_hp()
	var hp:=Print.hp_text(life,maximum)
	var width:=maxf(56,S.font(900).get_string_size(hp,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+5)
	var critical:=life<=maximum*.25
	var meter:=Print.Bands.new()
	meter.meter(Rect2(104,55,186-width,14),life,maximum,Print.RIVAL if critical else Print.LIFE,unit.trailing_hp() if unit else life)
	meter.add(Rect2(98,74,58,31),8,Print.INK)
	meter.bolt(Vector2(112,89),15,gold)
	var detail := ""
	match id:
		"mightgai","mightgai_gate": detail="八门 · %d"%player.gate_count
		"hashirama": detail="钟 · %d"%player.bell_count
		"minato": detail="苦无 · %d"%player.ftg_marks
		"shisui_new": detail="幻影 · %d"%player.phantom_count
	if detail:meter.add(Rect2(158,75,63,27),8,ink)
	meter.draw(self)
	Print.label(self,hp,Rect2(294-width,50,width,22),16,Color("#ff927d") if critical else Print.PAPER,900)
	Print.label(self,"%d 气"%player.energy,Rect2(120,74,31,31),15,gold)
	if detail:Print.label(self,detail,Rect2(164,75,50,26),12,gold)
	draw_set_transform(Vector2.ZERO)
