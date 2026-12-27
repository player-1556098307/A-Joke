## 同一片场地随人数变换光景，座位距离与选择规则由 BattleSession 决定。
class_name SkyArena
extends Control

signal selected(pid: int)
signal inspect(pid: int)
signal badge_pressed(pid: int, index: int)
signal hover(pid: int, inside: bool)

const S = preload("res://ui/sky_theme.gd")
const Lighting = preload("res://ui/four_lighting.gd")
const Notice = preload("res://ui/four_notice.gd")
const SHIFT_SECONDS := .62
const RUSH_SKILLS := ["昼虎","夜凯","夕象","双龙戏珠","怪力","铁锤","相位滑剑","原理血戒·断头台","千鸟","须佐能乎·斩","蛙组手"]
var cards := {}
var court := BattleCourt.new()
var travel := 1.0
var seats: Array[int] = []
var _origin := 0
var _start := {}
var _destination := {}
var local_id := -1
var tower := false
var night_folds := false
static var _glove_rim: ShaderMaterial
var lighting := Lighting.new()
var stage := preload("res://ui/court/stage.gd").new()
var notice := Notice.new()
var skill: SkillData
var _target := -1
var _committed := -1
var _impact_remaining:=0.
var _hold_seats:=false
var _teleport:=false
var _pending_hits:Array[Tween]=[]
var _cutin: SkillCutin
var portrait_visible:=false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(court)
	add_child(stage)
	add_child(lighting)
	add_child(notice)
	resized.connect(arrange)

func populate(players: Array[PlayerState], pid: int) -> void:
	_stop_hits()
	local_id = pid
	skill = null
	_target = -1
	_committed = -1
	notice.reset()
	_impact_remaining=0.
	_hold_seats=false
	_teleport=false
	for child in get_children():
		if child in [court,stage,lighting,notice]: continue
		child.hide()
		child.queue_free()
	cards.clear()
	seats.clear()
	court.start_count = players.size()
	for p in players:
		_add_unit(p)
	_origin = maxi(0,_alive_order().find(local_id))
	arrange()
	stage.reset()

func _add_unit(p: PlayerState) -> void:
	var card := ArenaUnit.new()
	card.court = court
	add_child(card)
	card.setup(p,local_id)
	card.activated.connect(func(id): selected.emit(id))
	card.inspect.connect(func(id): inspect.emit(id))
	card.badge_pressed.connect(badge_pressed.emit)
	card.hovered.connect(_hover)
	cards[p.player_id] = card

func _alive_order() -> Array[int]:
	var living: Array[int] = []
	if GameManager._distance_system:
		for id in GameManager._distance_system._seat_order:
			if cards.has(id) and cards[id].player.is_alive:
				living.append(id)
	for id in cards:
		if cards[id].player.is_alive and not living.has(id):
			living.append(id)
	return living

func _current_order() -> Array[int]:
	var living := _alive_order()
	if living.is_empty(): return living
	# 换位时固定观察方向；人数变化才重新对齐自己的初始站位。
	if seats.size()!=living.size():
		_origin = maxi(0,living.find(local_id))
	return living.slice(_origin)+living.slice(0,_origin)

func arrange() -> void:
	_layout_seats(_current_order(),false)

## 返回成员或角色是否改变，供界面刷新角色筛选项。
func sync_seats() -> bool:
	if cards.is_empty(): return false
	var changed := false
	# 回溯撤销新增召唤物时，该 ID 会从对局中消失。已淘汰的原成员仍需保留以便复活。
	for id in cards.keys():
		var player := GameManager.get_player(id)
		if player == null:
			cards[id].hide()
			cards[id].queue_free()
			cards.erase(id)
			changed = true
		elif cards[id].player != player:
			# 同一席位更换角色，保留站位与移动中的卡片。
			cards[id].player = player
			changed = true
	for p in GameManager._players:
		# 宙斯召唤物使用独立 ID，插入实际相邻位置。
		if p.is_alive and not cards.has(p.player_id):
			_add_unit(p)
			changed = true
	var living := _current_order()
	if living!=seats:
		_layout_seats(living,not SettingsManager.reduced_fx and is_visible_in_tree())
	return changed

func _layout_seats(order: Array[int], animate: bool) -> void:
	var safe := S.safe_area(size)
	_hold_seats=animate and order.size()<seats.size() and _impact_remaining>0.
	var opponents := order.duplicate()
	opponents.erase(local_id)
	var reverse := false
	_start.clear()
	_destination.clear()
	for id in cards:
		var unit: ArenaUnit = cards[id]
		if id not in order:
			if animate and id in seats:
				reverse = unit.get_rect().get_center().x>safe.get_center().x
				unit.fall()
			elif not animate:
				unit.hide()
			continue
		var index := order.find(id)
		unit.slot_key = opponents.find(id)+1
		var rect := court.seat(safe,order.size(),index,unit.player.is_zeus_boss)
		# 后排横移时从前排名牌后面经过。点击仍按原始座次和热区判断。
		unit.z_index = 1 if rect.end.y>safe.position.y+safe.size.y*.6 else 0
		var incoming: bool = id not in seats
		unit.show()
		if incoming:
			unit.refresh()
		unit.actor.left = rect.get_center().x>safe.get_center().x
		unit.actor.queue_redraw()
		if animate:
			_destination[id] = rect
			_start[id] = Rect2(rect.position+Vector2(0,39),rect.size) if incoming else unit.get_rect()
			if incoming: S.reveal(unit,.23)
		else:
			unit.size = rect.size
			unit.position = rect.position
	seats = order
	court.change(order.size(),tower,animate,reverse)
	travel = 0.0 if animate else 1.0
	if animate:
		_shift(0.0)
	else:
		ArenaUnit.arrange_moving_hud(self)
	if skill: _face_aim()
	queue_redraw()

func _shift(t: float) -> void:
	var progress := smoothstep(.08,.98,t)
	travel = t
	court.advance(t)
	for id in _destination:
		var a: Rect2 = _start[id]
		var b: Rect2 = _destination[id]
		var unit: ArenaUnit = cards[id]
		var arc := minf(28,a.position.distance_to(b.position)*.1)
		var lift := sin(progress*PI)*arc*(-1.0 if b.position.x>=a.position.x else 1.0)
		unit.size = a.size.lerp(b.size,progress)
		unit.position = a.position.lerp(b.position,progress)+Vector2(0,lift)
	ArenaUnit.arrange_moving_hud(self)
	if t>=1.0:
		_start.clear()
		_destination.clear()
	queue_redraw()

func _hover(pid: int, inside: bool) -> void:
	if skill and inside and cards[pid].valid:
		_target = pid
	elif _target == pid:
		_target = _committed
	if skill: _face_aim()
	hover.emit(pid,inside)
	queue_redraw()

func _face_aim() -> void:
	var home: ArenaUnit = cards.get(local_id)
	if not home: return
	var x := center_of(local_id).x
	var left := x>S.safe_area(size).get_center().x
	if skill and ActionRules.needs_target(skill) and cards.has(_target):
		var dx := center_of(_target).x-x
		if not is_zero_approx(dx): left = dx<0.
	home.actor.left = left
	home.actor.queue_redraw()

func highlight(pid: int) -> void:
	for unit: ArenaUnit in cards.values():
		unit.focus = unit.player.player_id == pid
		unit.queue_redraw()
	queue_redraw()

func aim(next: SkillData, center_id := -1) -> void:
	skill = next
	if next and travel<1: _shift(1.0)
	_target = center_id
	_committed = center_id
	_face_aim()
	var actor := GameManager.get_player(local_id)
	for unit: ArenaUnit in cards.values():
		if not unit.player.is_alive:
			continue
		unit.selection = skill != null
		unit.marked = _committed==unit.player.player_id
		unit.valid = false
		if skill and actor:
			if ActionRules.targets_all(skill):
				unit.valid = unit.player != actor and unit.player.untargetable_turns <= 0 and ActionRules.in_range(actor,skill,unit.player,GameManager._distance_system)
			elif ActionRules.needs_target(skill):
				unit.valid = ActionRules.target_issue(actor,skill,unit.player,GameManager._distance_system).is_empty()
			else:
				unit.valid = unit.player == actor
		unit.out_of_range = skill and actor and not ActionRules.in_range(actor,skill,unit.player,GameManager._distance_system)
		unit.modulate = Color.WHITE
		unit.refresh()
	queue_redraw()

func shift_remaining() -> float:
	return 0.0 if SettingsManager.reduced_fx else ((1.0-travel)*SHIFT_SECONDS+(_impact_remaining if _hold_seats else 0.))/SettingsManager.anim_speed

func visible_count() -> int:
	var count:=seats.size()
	if _hold_seats:
		for unit:ArenaUnit in cards.values():
			if not unit.player.is_alive and unit.has_pending_hp():count+=1
	return count

func _process(delta: float) -> void:
	_impact_remaining=maxf(0.,_impact_remaining-delta*SettingsManager.anim_speed)
	if stage.finale:return
	# 折页跟随实际天色和夜幕领域，避免每帧重绘整套名牌。
	var night := court.scene_id=="stellar_court"
	if stage.active and not tower:
		night = stage.garden.period()==2 or stage.garden.domain>=.18
	if night_folds!=night:
		night_folds=night
		for unit:ArenaUnit in cards.values():
			if unit.badges.size()>unit.visible_badges:unit.queue_redraw()
	if travel<1.0:
		if _hold_seats and _impact_remaining>0. and not SettingsManager.reduced_fx:return
		var length:=.18 if _teleport else SHIFT_SECONDS
		_shift(1.0 if SettingsManager.reduced_fx else minf(1.0,travel+delta*SettingsManager.anim_speed/length))
	if travel>=1.:
		_teleport=false
		_hold_seats=false

func center_of(pid: int) -> Vector2:
	var unit: ArenaUnit = cards.get(pid)
	if not unit: return size*.5
	# 飞雷神换位和技能结算可能同帧到达，朝向与弹道都取换位后的落点。
	var rect: Rect2 = _destination.get(pid,unit.get_rect())
	return rect.position+Vector2(rect.size.x*.5,rect.size.y-rect.size.x*.44)

func _draw() -> void:
	if not skill or not cards.has(local_id):
		return
	var a := center_of(local_id)
	for pid in cards:
		var unit: ArenaUnit = cards[pid]
		if not unit.valid or not unit.player.is_alive or pid == local_id:
			continue
		if _target != pid and not ActionRules.targets_all(skill):
			continue
		var b := center_of(pid)
		var side := a.direction_to(b)
		var from := a+side*43
		var to := b-side*40
		var curve := PackedVector2Array()
		for i in 25:
			var u := i/24.
			curve.append(from.lerp(to,u)-Vector2(0,96.*u*(1.-u)))
		draw_polyline(curve,Color("#a52337"),6,true)
		draw_multiline(curve.slice(0,24),Color("#fff3bf"),2,true)
		var head := curve[-3].direction_to(to)
		var fan := PackedVector2Array([to+head*8,to-head*12+head.orthogonal()*9,to-head*6,to-head*12-head.orthogonal()*9])
		draw_colored_polygon(fan,Color("#ffe5ac"))
		fan.append(fan[0])
		draw_polyline(fan,Color("#a52337"),2,true)

func reveal(pid: int, gesture: int) -> void:
	var card: ArenaUnit = cards.get(pid)
	if not card or gesture not in [1,2,3,4,5]:
		return
	var mark := TextureRect.new()
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.texture = S.hand(gesture)
	mark.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if gesture>=4:
		if not _glove_rim:
			_glove_rim=ShaderMaterial.new()
			_glove_rim.shader=preload("res://ui/reveal_glove.gdshader")
		mark.material=_glove_rim
	mark.z_index = 5
	card.add_child(mark)
	var left := card.get_rect().get_center().x<size.x*.5
	var inset := -9. if left else card.size.x-33.
	S.place(mark,inset,card.plate_rect().end.y+10,42,42)
	mark.pivot_offset = mark.size*0.5
	mark.scale = Vector2.ONE*0.4
	var t := mark.create_tween()
	t.tween_property(mark,"scale",Vector2.ONE,0.16).set_trans(Tween.TRANS_BACK)
	t.tween_property(mark,"modulate:a",0.0,0.15).set_delay(0.31)
	t.tween_callback(mark.queue_free)

# 结算时限定技已经从可点选列表消失，演出从招式原始定义取图与费用。
static func performed_skill(p:PlayerState, key:String) -> SkillData:
	for pool in [p.character.skills,p.unlocked_skills,p.binding_field_skills]:
		for sk:SkillData in pool:
			if sk.skill_name==key or sk.rule_name()==key:return sk
	if p.projected_skill and p.projected_skill.skill_name==key:return p.projected_skill
	return null

func show_signature(pid: int, key: String, target_id: int, tint: Color) -> void:
	if SettingsManager.reduced_fx or not cards.has(pid):
		return
	var p: PlayerState = cards[pid].player
	var name_ := "宇智波流·日晕舞" if key == "日晕舞" else key
	var sk:=performed_skill(p,name_)
	var art:=SkillArt.icon(p.character,sk,p.gate_count>=8) if sk else SkillArt.named(p.character,name_,p.gate_count>=8)
	if not art is AtlasTexture:
		float_text(pid,key,S.GOLD,15)
		return
	if is_instance_valid(_cutin):
		_cutin.queue_free()
	var label: String = SkillArt.LABELS.get(name_,name_)
	var who := CharacterRegistry.short_name(p.character)
	_cutin = SkillCutin.new(art,label,who,tint,center_of(target_id).x < size.x*.5,cards[pid].actor.identity)
	add_child(_cutin)

func play_skill(logs: Array[Dictionary]) -> void:
	if logs.is_empty():return
	var entry:=logs[0]
	var pid:int=entry.get("attacker_id",-1)
	var caster:ArenaUnit=cards.get(pid)
	if not caster:return
	for hit in logs:
		var recipient:int=hit.get("target_id",pid)
		if hit.get("attacker_id",pid)==pid and recipient!=pid and cards.has(recipient):
			entry=hit
			break
	var target_id:int=entry.get("target_id",pid)
	var key:String=entry.get("skill_name","普攻")
	if key=="漂泊九尾":return # 三阶段各自发出九尾攻击信号。
	var basic:=key in ["","普攻"]
	var family:=ArenaFX.visual(key)
	if key=="飞雷神":family="seal"
	var color:Color=Color("#ffbc54") if basic else ArenaFX.COLORS.get(family,Color("#ffcf55") if family=="seal" else SkyActor.ACCENTS[caster.actor.role])
	var skill_data:=performed_skill(caster.player,key)
	var heavy:=skill_data!=null and (skill_data.energy_cost>=4 or skill_data.is_limited)
	if skill_data and skill_data.is_limited:show_signature(pid,key,target_id,color)
	var a:=center_of(pid)
	var b:=center_of(target_id) if cards.has(target_id) else a
	var speed:=SettingsManager.anim_speed
	var support:bool=entry.get("effect_type",-1) in [SkillEffect.EffectType.SHIELD,SkillEffect.EffectType.HEAL,SkillEffect.EffectType.CLONE_SHIELD,SkillEffect.EffectType.COUNTER_STANCE]
	var close:=key in RUSH_SKILLS or (key=="螺旋丸" and caster.actor.identity=="minato")
	caster.actor.play("attack" if basic else ("rush" if close else "cast"),speed,b.x-a.x)
	if close and pid!=target_id:stage.approach(pid,target_id,.86)
	if not support and not a.is_equal_approx(b) and not SettingsManager.reduced_fx:
		caster.dash(a.direction_to(b)*(29. if basic else 16.),speed)
	if target_id==pid:
		var local_kind:="charge"
		match entry.get("effect_type",-1):
			SkillEffect.EffectType.CLONE_SHIELD:local_kind="clone"
			SkillEffect.EffectType.SHIELD:local_kind="shield"
			SkillEffect.EffectType.HEAL:local_kind="heal"
			SkillEffect.EffectType.COUNTER_STANCE:local_kind="parry"
		if key=="飞雷神聚" or key=="飞雷神拔除":local_kind="seal"
		if family=="arsenal":local_kind=family
		play_effect(pid,local_kind)
		return
	var counts:={}
	var defeated:={}
	var damage_targets:={}
	for hit in logs:
		if hit.get("result",{}).has("damage_dealt"):damage_targets[hit.get("target_id",pid)]=true
	for hit in logs:
		var victim:int=hit.get("target_id",pid)
		if victim==pid or not cards.has(victim) or defeated.has(victim):continue
		var amount:int=counts.get(victim,0)
		var result:Dictionary=hit.get("result",{})
		if not result.has("damage_dealt") and (amount or damage_targets.has(victim)):continue
		counts[victim]=amount+1
		var lag:=0. if SettingsManager.reduced_fx else ArenaFX.IMPACT+amount*ArenaFX.INTERVAL
		var actual:String=family
		var tone:=color
		match hit.get("effect_type",-1):
			SkillEffect.EffectType.SHIELD:
				actual="shield"
				tone=S.GOLD if result.get("shield_value",0)<0 else Color("#60caff")
			SkillEffect.EffectType.HEAL:
				actual="heal"
				tone=S.JADE
			SkillEffect.EffectType.CLONE_SHIELD:
				actual="clone"
				tone=S.JADE
		var blocked:bool=result.has("damage_dealt") and result.damage_dealt<=0.
		if blocked:
			actual="ward"
			tone=S.GOLD
		_impact_remaining=maxf(_impact_remaining,lag)
		var primary:bool=counts.size()==1 and not amount
		var defender:ArenaUnit=cards[victim]
		var lethal:=false
		if result.get("damage_dealt",0)>0.:
			var remaining:float=result.get("remaining_hp",defender.player.hp)
			defender.queue_hp(remaining,lag)
			lethal=remaining<=0.
			if lethal:defeated[victim]=true
		if stage.active:
			stage.aim_cast(pid,victim,actual,tone,lag,heavy and primary,primary,key,lethal)
		elif not SettingsManager.reduced_fx:
			var effect:=ArenaFX.new(a,center_of(victim),tone,actual,maxf(0.,lag-ArenaFX.TRAVEL))
			add_child(effect)
		var impulse:=a.direction_to(center_of(victim))*(15. if heavy else 9.)
		var volume:=.6 if amount else 1.
		_respond(defender,actual,impulse,lag,volume if result.get("damage_dealt",0)>0 else 0.,heavy and primary)
	notice.impact(logs,_impact_remaining)

func _respond(defender:ArenaUnit,kind:String,impulse:Vector2,lag:float,volume:float,shake:bool) -> void:
	var speed:=SettingsManager.anim_speed
	var t:=defender.create_tween().set_speed_scale(speed)
	_pending_hits=_pending_hits.filter(func(value:Tween):return value.is_valid())
	_pending_hits.append(t)
	t.tween_interval(lag)
	if kind in ["shield","clone","heal","ward"]:
		t.tween_callback(defender.actor.play.bind("pose" if kind=="heal" else "guard",speed))
	else:
		t.tween_callback(defender.actor.play.bind("hit",speed))
		t.tween_callback(defender.recoil.bind(impulse,speed))
	if volume>0.:t.tween_callback(SFXManager.play.bind("hit",volume))
	if shake:t.tween_callback(_kick)
	t.tween_property(defender.actor,"modulate",Color(1.32,1.13,1.08),.05)
	t.tween_property(defender.actor,"modulate",Color.WHITE,.08)

func _kick() -> void:
	if stage.active:stage.kick=.059

func _stop_hits() -> void:
	for t in _pending_hits:
		if t.is_valid():t.kill()
	_pending_hits.clear()
	for child in get_children():
		if child is ArenaFX or child is SkillCutin or child is Label:
			child.hide()
			child.queue_free()

func react(id:int,kind:String,description:String,color:Color) -> void:
	if not cards.has(id):return
	var unit:ArenaUnit=cards[id]
	if kind=="blink":
		unit.actor.play("evade",SettingsManager.anim_speed)
		unit.recoil(Vector2(23. if unit.actor.left else -23.,-9.),SettingsManager.anim_speed)
	elif kind in ["ward","parry","counter","clone"]:unit.actor.play("guard",SettingsManager.anim_speed)
	if stage.active:stage.pulse(id,kind,color)
	elif not SettingsManager.reduced_fx:
		var point:=center_of(id)
		add_child(ArenaFX.new(point,point,color,kind))
	if description:float_text(id,description,color,16)

func exchange(a:int,b:int) -> void:
	_teleport=true
	for id in [a,b]:react(id,"blink","换位",S.GOLD)

func cancel_actions() -> void:
	_stop_hits()
	notice.reset()
	_impact_remaining=0.
	stage.cancel_actions()
	for unit:ArenaUnit in cards.values():unit.reset_pose()

func rewind() -> void:
	cancel_actions()
	if stage.active:
		stage.garden.domain=0.
		for id in seats:stage.pulse(id,"charge",Color("#cbb4ff"))
	notice.tell("回溯","恢复上轮战况",1.08)

func nine_tails(pid:int,level:int,targets:Array[int]) -> void:
	if not cards.has(pid):return
	var hue:=Color("#ff7742") if level<3 else Color("#e08aff")
	var title:String=["","咆哮","大爪","尾兽玉"][clampi(level,1,3)]
	notice.tell("九尾 · "+title,"%d 人受到波及"%targets.size())
	cards[pid].actor.play("cast",SettingsManager.anim_speed)
	if level==1:show_signature(pid,"漂泊九尾",pid,hue)
	if stage.active:stage.garden.domain=1.
	var lag:=0. if SettingsManager.reduced_fx else ArenaFX.IMPACT
	_impact_remaining=maxf(_impact_remaining,lag)
	var kind:String=["","ember","phase","nova"][level]
	for i in targets.size():
		var id:=targets[i]
		if not cards.has(id):continue
		var card:ArenaUnit=cards[id]
		# 九尾按阶段同步剩余血量，单次基础伤害不能代表整段的实际扣血。
		var loss:=maxf(0.,card.last_hp-card.player.hp)
		if loss>0.:card.queue_hp(card.player.hp,lag)
		var heavy:=level==3 and i==0
		if stage.active:
			stage.aim_cast(pid,id,kind,hue,lag,heavy,i==0,"漂泊九尾",loss>0. and card.player.hp<=0.)
		elif not SettingsManager.reduced_fx:
			add_child(ArenaFX.new(center_of(pid),center_of(id),hue,kind,lag-ArenaFX.TRAVEL))
		if loss>0.:
			float_text(id,"−"+card._number(loss),S.RUBY,23,0,lag)
			_respond(card,kind,center_of(pid).direction_to(center_of(id))*11.,lag,1. if i==0 else 0.,heavy)

func play_effect(id: int, type: String) -> void:
	var c: ArenaUnit = cards.get(id)
	if not c:
		return
	var color := S.JADE
	match type:
		"aura","charge":
			c.actor.play("charge",SettingsManager.anim_speed)
			color = Color("#ffca4b")
		"bell","shield","clone","parry":
			c.actor.play("guard",SettingsManager.anim_speed)
			color = S.GOLD if type == "bell" else Color("#43b8ff")
		"seal":color=S.GOLD
		"arsenal":color=ArenaFX.COLORS[type]
		"strike":
			c.actor.play("hit",SettingsManager.anim_speed)
			color = S.RUBY
	if stage.active:
		stage.pulse(id,"charge" if type=="aura" else type,color)
	elif not SettingsManager.reduced_fx:
		var anchor := center_of(id)+Vector2(0,c.size.y*(0.17 if type=="strike" else 0.08))
		add_child(ArenaFX.new(anchor,anchor,color,type))

func float_text(id: int, text: String, color: Color, points := 23, hit := 0, delay:=.0) -> void:
	var p := center_of(id)
	var span := 220.
	if cards.has(id):
		var side:=(-1. if p.x<size.x*.5 else 1.)
		p.x += side*cards[id].size.x*.61
		span = clampf(S.font(800).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+22,80,220)
	if hit > 0:
		p += Vector2(31 if hit%2 else -31,-9*hit)
	var popup := S.label(self,text,points,color,800,HORIZONTAL_ALIGNMENT_CENTER)
	popup.add_theme_color_override("font_outline_color",S.NIGHT)
	popup.add_theme_constant_override("outline_size",5)
	popup.z_index = 8
	S.place(popup,clampf(p.x-span*.5,0,size.x-span),p.y-28,span,39)
	var t := popup.create_tween().set_speed_scale(SettingsManager.anim_speed)
	if not SettingsManager.reduced_fx:
		popup.hide()
		t.tween_callback(popup.show).set_delay(delay+hit*ArenaFX.INTERVAL)
	t.tween_property(popup,"position:y",maxf(5,popup.position.y-39),0.47).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(popup,"modulate:a",0.0,0.26).set_delay(0.34)
	t.tween_callback(popup.queue_free)
