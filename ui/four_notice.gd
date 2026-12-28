## 伤害、退场和下一阶段可能同帧到达。仅排序反馈，绝不等待或占用下一次输入。
extends Control

const Print = preload("res://ui/battle_print.gd")
const S = preload("res://ui/sky_theme.gd")
var headline := ""
var detail := ""
var _elapsed := 0.0
var _duration := 0.0
var _hit_at:=ArenaFX.IMPACT
var _accent := Color.WHITE
var _ink := Color.WHITE
var _deaths: Array[String] = []
var _drawn := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 8
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	reset()

func reset() -> void:
	_deaths.clear()
	headline = ""
	detail = ""
	hide()
	set_process(false)

func tell(text: String, note := "", seconds := .86, lethal := false) -> void:
	var sky: String = get_parent().court.scene_id
	headline = text
	detail = note
	_accent = Print.accent(sky)
	_ink = Color("#aa1837") if lethal else Print.pigment(sky)
	_duration = seconds
	_hit_at=ArenaFX.IMPACT
	_elapsed = 0.
	show()
	set_process(true)
	queue_redraw()

func cast(action: SkillAction) -> void:
	if not action: return
	var title := CharacterRegistry.short_name(action.actor.character)+" · "+SkillArt.short_name(action.skill)
	if action.targets.size()==1 and action.targets[0]!=action.actor:
		title+=" → "+CharacterRegistry.short_name(action.targets[0].character)
	elif action.targets.size()>1:
		title+=" · 全场"
	tell(title)

func impact(logs: Array[Dictionary],delay:=ArenaFX.IMPACT) -> void:
	var targets:={}
	var total:=0.
	var hits:=0
	for hit in logs:
		var outcome:Dictionary=hit.get("result",{})
		if outcome.has("damage_dealt") and hit.get("attacker_id",-1)!=hit.get("target_id",-1):
			targets[hit.target_id]=true
			total+=outcome.damage_dealt
			hits+=1
	for entry in logs:
		var res: Dictionary = entry.get("result",{})
		if not res.has("damage_dealt") or entry.attacker_id==entry.target_id: continue
		var a := GameManager.get_player(entry.attacker_id)
		var b := GameManager.get_player(entry.target_id)
		if not a or not b: continue
		var who := CharacterRegistry.short_name(b.character)
		var amount: float = res.damage_dealt
		var description := ArenaFX.defense(res) if amount<=0. else "−"+str(amount).trim_suffix(".0")+" 生命"
		var name_ := CharacterRegistry.short_name(a.character)
		var title: String = name_+" · "+SkillArt.LABELS.get(entry.skill_name,entry.skill_name)+" → "+who
		if hits>1:
			var count:="%d 人"%targets.size() if targets.size()>1 else "%d 击"%hits
			tell(title.get_slice(" → ",0)+" · "+count,"合计 −"+str(total).trim_suffix(".0")+" 生命",1.09)
		else:tell(title,who+"  "+description,1.09)
		_hit_at=delay
		_duration=maxf(_duration,delay+.5)
		break

func eliminated(player: PlayerState) -> String:
	var victim := CharacterRegistry.short_name(player.character)
	var source := GameManager.get_player(player.last_hit_by_id)
	var message := victim+" 退场"
	if source and source!=player:
		message=CharacterRegistry.short_name(source.character)+" 击杀 "+victim
	_deaths.append(message)
	set_process(true)
	return message

# 文字与底板在入场后保持不动。命中、人数、遮挡或操作区变化时重新排版。
func _appearance() -> Array:
	var field := get_parent()
	var ui := field.get_parent()
	var id:int=field.stage.action
	var sword:bool=field.stage.rush.has(id) and field.cards.has(id) and field.cards[id].actor._art_id=="ruined_king"
	var dense: bool = field.seats.size()>=5 or field.stage.framing.isolated or sword
	return [S.safe_area(size),field.seats.size(),field.portrait_visible,
		dense and is_instance_valid(field._cutin) and field._cutin.visible,
		dense and (ui.action_panel.visible or ui.target_panel.visible),
		SettingsManager.reduced_fx,_elapsed>=_hit_at,dense]

func _process(delta: float) -> void:
	var entering:=_elapsed<.11
	_elapsed += delta*SettingsManager.anim_speed
	if not _deaths.is_empty() and (not visible or _elapsed>=_hit_at+.16):
		var message := _deaths[0] if _deaths.size()==1 else "%d 人退场" % _deaths.size()
		_deaths.clear()
		tell(message,"还剩 %d 人" % GameManager.get_alive_players().size(),1.13,true)
	if _elapsed>=_duration: reset()
	elif visible and (entering or _drawn!=_appearance()): queue_redraw()

func _draw() -> void:
	_drawn=_appearance()
	var safe:Rect2=_drawn[0]
	var center := Vector2(safe.get_center().x+safe.size.x*.038,minf(safe.end.y-170,safe.position.y+safe.size.y*.68))
	var width := clampf(S.font(850).get_string_size(headline,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+36,145,263)
	var arena := get_parent()
	if arena.portrait_visible:return
	if arena.tower and arena.seats.size()==2 and not arena.get_parent().action_panel.visible:
		center.y+=9.
	if _drawn[-1]:
		if is_instance_valid(arena._cutin) and arena._cutin.visible:return
		var ui := arena.get_parent()
		# 手势阶段利用头像和手牌之间的空隙。行动栏展开后，短签放在前排两人之间。
		if ui.action_panel.visible or ui.target_panel.visible:
			center.x = safe.position.x+safe.size.x*(.35 if arena.seats.size()==7 else .50)
		else:
			center = Vector2(safe.get_center().x-9,safe.end.y-75)
			width = minf(width,maxf(145,safe.size.x-750))
	var body := Rect2(-width*.5,-16,width,32)
	var pulse := 0. if SettingsManager.reduced_fx else 1.-smoothstep(0.,.11,_elapsed)
	draw_set_transform(center-Vector2(8*pulse,0),-.041,Vector2.ONE*(1.+.09*pulse))
	var banner:=Print.flag(body,_ink,8)
	for i in 2:
		banner.add(Rect2(-width*.5-7-6*i,-16,11,32),8,_accent)
	banner.draw(self)
	var line := body.position+Vector2(3,30)
	draw_line(line,line+Vector2(width-16,0),_accent,1.6,true)
	Print.label(self,headline,body.grow_individual(-8,0,-8,0),16,Print.PAPER,850,true)
	if not detail.is_empty() and (SettingsManager.reduced_fx or _elapsed>=_hit_at):
		var note := Rect2(-72,17,144,21)
		draw_colored_polygon(Print.slant(note,6),Print.INK)
		Print.label(self,detail,note,12,_accent)
