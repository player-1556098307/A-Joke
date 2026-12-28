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
const RUSH_SKILLS := ["昼虎","夜凯","夕象","双龙戏珠","怪力","铁锤","相位滑剑","原理血戒·断头台","千鸟","须佐能乎·斩","宇智波流","蛙组手","重劈","暗杀"]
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
var _pending_hits:Array[Dictionary]=[]
var _cast_health:={}
var _cast_badges:={}
var _loading:Array[String]=[]
var _reserved:Array[Texture2D]=[]
var _fades:Array[Tween]=[]
var _cutin: SkillCutin
var portrait_visible:=false

func _ready() -> void:
	# 在角色采样与血条推进后、三维舞台提交前派发同一帧的接触。
	process_priority=6
	SettingsManager.animation_speed_changed.connect(_retime)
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
	_prepare_art()

# 只在本场保留即将用到的资源。Web 单线程包与简化模式继续按需读取。
func _prepare_art() -> void:
	_collect_art(true)
	_reserved.clear()
	var paths:Array[String]=[]
	if cards.size()>=3 and not tower:
		paths.append("res://assets/sky/stages/four/"+("stellar_court.png" if cards.size()==3 else "dusk_court.png"))
	for card:ArenaUnit in cards.values():
		var id:=card.actor._art_id
		if id=="mightgai":
			id="mightgai_gate"
			paths.append(SkyActor.sheet_path(id))
			paths.append(SkyActor.KeyArt.PATH+id+".png")
			paths.append(ProfileArt.stand_path(id))
			paths.append(SkillArt.DIR+"mightgai_skills.png")
		if id:paths.append(SkillCutin.PANELS+id+".png")
	for path in paths:reserve_art(path)

func reserve_art(path:String) -> void:
	if not stage.active or stage.mobile or OS.has_feature("web") or DisplayServer.get_name()=="headless":return
	if path in _loading or not ResourceLoader.exists(path):return
	if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:_loading.append(path)

func _collect_art(closing:=false) -> void:
	for i in range(_loading.size()-1,-1,-1):
		var path:=_loading[i]
		if not closing and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var texture:=ResourceLoader.load_threaded_get(path) as Texture2D
		if texture and not closing:_reserved.append(texture)
		_loading.remove_at(i)

func _exit_tree() -> void:
	_collect_art(true)
	_reserved.clear()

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
	if next and stage.framing.cue:skip_shot()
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

func _retime(rate:float) -> void:
	for t in _fades:
		if t.is_valid():t.set_speed_scale(rate)
	for unit:ArenaUnit in cards.values():
		unit.actor._rate=rate*.72 if stage.finale and unit.actor._move in ["finish","salute"] else rate
		for t:Tween in [unit._pose_tween,unit._death_tween]:
			if t and t.is_valid():t.set_speed_scale(rate)

func _process(delta: float) -> void:
	if _loading:_collect_art()
	if (stage.active!=(stage.enabled and not SettingsManager.reduced_fx) or SettingsManager.reduced_fx) and (_pending_hits or stage.framing.cue or portrait_visible):
		settle_actions()
	var step:=delta*SettingsManager.anim_speed
	_impact_remaining=maxf(0.,_impact_remaining-step)
	var i:=0
	while i<_pending_hits.size():
		var event:=_pending_hits[i]
		event.left-=step
		if event.left>.00001 and not SettingsManager.reduced_fx:
			i+=1
			continue
		_pending_hits.remove_at(i)
		if event.play.is_valid():event.play.call()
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

func show_signature(pid: int, key: String, target_id: int, tint: Color,contact:=ArenaFX.IMPACT) -> void:
	if SettingsManager.reduced_fx or not cards.has(pid):
		return
	var p: PlayerState = cards[pid].player
	var name_ := "宇智波流·日晕舞" if key == "日晕舞" else key
	var portrait:String=SkillArt.ITEM_CUTS.get(name_,cards[pid].actor._art_id)
	var path:=SkillCutin.PANELS+portrait+".png"
	var art:Texture2D
	if stage.active and contact>.8 and ResourceLoader.exists(path):
		art=load(path)
	else:
		var sk:=performed_skill(p,name_)
		art=SkillArt.icon(p.character,sk,p.gate_count>=8) if sk else SkillArt.named(p.character,name_,p.gate_count>=8)
		if not art is AtlasTexture:
			float_text(pid,key,S.GOLD,15)
			return
	if is_instance_valid(_cutin):
		_cutin.queue_free()
	var label: String = SkillArt.LABELS.get(name_,name_)
	var who := CharacterRegistry.short_name(p.character)
	_cutin = SkillCutin.new(art,label,who,tint,center_of(target_id).x < size.x*.5,portrait)
	_cutin.contact=contact
	add_child(_cutin)

func skip_shot() -> void:
	if stage.finale:
		stage.finale.close()
		return
	if not stage.framing.cue:return
	settle_actions()

func settle_actions() -> void:
	cancel_actions()
	for unit:ArenaUnit in cards.values():unit.refresh()
	if travel<1.:_shift(1.)

func _input(event:InputEvent) -> void:
	if not stage.framing.isolated or stage.finale or not event.is_pressed() or event.is_echo():return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:return
		var point:Vector2=make_input_local(event).position
		var safe:=S.safe_area(size)
		if point.y<safe.position.y+84. or point.y>safe.end.y-134.:return
		var hovered:=get_viewport().gui_get_hovered_control()
		if hovered and not is_ancestor_of(hovered) and hovered!=self and hovered!=get_parent():return
	elif not event.is_action("ui_accept") and not event.is_action("ui_cancel"):return
	get_viewport().set_input_as_handled()
	skip_shot()

# 距离、解读和反击信号可先于技能明细刷新生命。记下本次结算开始时的值。
func capture_health() -> void:
	_cast_health.clear()
	_cast_badges.clear()
	for id in cards:
		_cast_health[id]=cards[id].player.hp
		_cast_badges[id]=cards[id].badges

func defer_badges(id:int,delay:float) -> void:
	if delay<=0. or not cards.has(id) or SettingsManager.reduced_fx:return
	var unit:ArenaUnit=cards[id]
	if unit.holding_badges:return
	unit.holding_badges=true
	unit.badges=_cast_badges.get(id,unit.badges)
	unit.badge_order=PackedInt32Array()
	ArenaUnit.Tags.place_badges(unit)
	unit.queue_redraw()
	_defer_hit(delay,unit.release_badges)

func paid_health(id:int) -> void:
	if not cards.has(id):return
	var card:ArenaUnit=cards[id]
	card._clear_hits()
	card.last_hp=card.player.hp
	_cast_health[id]=card.last_hp
	card.refresh()

# 返回逐条日志的表现时刻。顺序与服务端完全一致，不修改日志或 PlayerState。
func play_skill(logs: Array[Dictionary],follow_up:=false) -> PackedFloat32Array:
	var due:=PackedFloat32Array()
	due.resize(logs.size())
	if logs.is_empty():return due
	var entry:=logs[0]
	var pid:int=entry.get("attacker_id",-1)
	var caster:ArenaUnit=cards.get(pid)
	if not caster:return due
	for hit in logs:
		var recipient:int=hit.get("target_id",pid)
		if hit.get("attacker_id",pid)==pid and recipient!=pid and cards.has(recipient):
			entry=hit
			break
	var target_id:int=entry.get("target_id",pid)
	var key:String=entry.get("skill_name","普攻")
	if entry.get("effect_type")==SkillEffect.EffectType.ZEUS_JUDGEMENT:key="神大罚"
	if not entry.has("skill_name") and entry.get("effect_type")==SkillEffect.EffectType.SHIELD:key="神盾"
	if key=="漂泊九尾":return due # 分阶段结算的攻击另有信号。
	var sk:=performed_skill(caster.player,key)
	var rank:=ArenaFX.tier(key,sk)
	var before:float=_cast_health.get(pid,caster.settled_hp())
	_cast_health.erase(pid)
	var first:=0. if SettingsManager.reduced_fx else ArenaFX.contact(key,rank)
	var prefix:=0
	if first>0.:
		# 日晕舞的中断技和原招同次结算。把后半接到正在播放的出手轨。
		if caster.actor.links_to(key):
			prefix=caster.actor._segments
			first=ArenaFX.IMPACT+(caster.actor._extra-caster.actor._elapsed)*.001
		elif follow_up:
			first=_impact_remaining+(.0 if key=="吸血" else .152)
			if key=="破败王者之刃" and stage.rush.has(pid):
				stage.rush[pid].pause+=first-_impact_remaining
				# 追加斩击延后回跳。跨排镜头和角落名牌跟随同一次收势。
				var shot:=stage.framing.cue
				if shot.get("actor",-1)==pid:shot.pause=stage.rush[pid].pause
	due.fill(first)
	# 短招若会越过同一血条的前一击，先收完旧演出。此时 player.hp 已含本次结算。
	if _impact_remaining>first and not prefix:
		for row in logs:
			var unit:ArenaUnit=cards.get(row.get("target_id",pid))
			if unit and unit.health_delay()>first+.00001:
				cancel_actions(true)
				break
	var family:="seal" if key=="飞雷神" else ArenaFX.visual(key)
	var color:=ArenaFX.cast_color(key,Color("#ffbc54") if rank==1 else SkyActor.ACCENTS[caster.actor.role])
	if rank==1 and caster.actor.weapon:color=Color(SkyActor.Item.DATA[caster.actor._art_id].tint)
	if rank==1 and caster.actor._art_id in ArenaFX.THROWS:color=Color(ArenaFX.THROWS[caster.actor._art_id][1])
	var speed:=SettingsManager.anim_speed
	var a:=center_of(pid)
	var b:=center_of(target_id) if cards.has(target_id) else a
	var support:bool=entry.get("effect_type",-1) in [SkillEffect.EffectType.SHIELD,SkillEffect.EffectType.HEAL,SkillEffect.EffectType.CLONE_SHIELD,SkillEffect.EffectType.COUNTER_STANCE,SkillEffect.EffectType.SWORD_FORGE]
	var close:=key in RUSH_SKILLS or (key=="螺旋丸" and caster.actor.identity=="minato") or (rank==1 and SkyActor.Motion.melee(caster.actor._art_id))
	if rank==4:show_signature(pid,key,target_id,color,first)
	var cue:=SFXManager.skill_cue(logs)
	if follow_up or prefix:
		_defer_hit(first-.055,SFXManager.play.bind(cue,.55))
	elif rank>=3 and not SettingsManager.reduced_fx:
		SFXManager.play("charge",.44)
		_defer_hit(first-.21,SFXManager.play.bind(cue))
	else:SFXManager.play(cue)
	if target_id==pid:
		_impact_remaining=maxf(_impact_remaining,first)
		var local_kind:="charge"
		match entry.get("effect_type",-1):
			SkillEffect.EffectType.CLONE_SHIELD:local_kind="clone"
			SkillEffect.EffectType.SHIELD,SkillEffect.EffectType.MIDSUMMER_DREAM:local_kind="shield"
			SkillEffect.EffectType.HEAL:
				local_kind="heal"
				caster.queue_hp(entry.get("result",{}).get("remaining_hp",caster.player.hp),first,true)
			SkillEffect.EffectType.COUNTER_STANCE,SkillEffect.EffectType.UCHIHA_STANCE:local_kind="parry"
		if key in ["飞雷神聚","飞雷神拔除"]:local_kind="seal"
		if family=="arsenal":local_kind=family
		if rank>=3 and stage.active:stage.aim_cast(pid,pid,local_kind,color,first,false,true,key,false,rank)
		if follow_up:
			if stage.active:_defer_hit(first,stage.pulse.bind(pid,local_kind,S.JADE,false,key))
		else:play_effect(pid,local_kind,key,first)
		return due
	var move:="attack" if rank==1 else ("rush" if close else "cast")
	if rank==4:move="ultimate_rush" if close else "ultimate"
	var damage_targets:={}
	var segments:=0
	var chain:=key in ArenaFX.CHAIN
	var group:=logs.any(func(row):return row.get("target_id",pid) not in [pid,target_id])
	for hit in logs:
		if hit.get("result",{}).has("damage_dealt") and hit.get("target_id",pid)!=pid:
			var id:int=hit.target_id
			damage_targets[id]=damage_targets.get(id,0)+1
			segments+=1
	var facing:=b.x-a.x
	# 同列从场内切入，避免沿纵深冲到目标背后，手却仍伸向画面另一侧。
	if close and absf(facing)<caster.size.x*.48:
		facing=-1. if b.x<size.x*.5 else 1.
	if prefix:
		segments+=prefix
		caster.actor._segments=segments
		caster.actor._skill_key=key
	elif not follow_up:
		caster.actor.play(move,speed,facing,first if first>0. else ArenaFX.IMPACT,key,segments if chain and first>0. else 1)
	var blocked:=_deflected(entry.get("result",{}))
	var pause:=0. if blocked else _pause(rank)
	if close:stage.approach(pid,target_id,.93,first,pause,blocked)
	if not support and not prefix and not follow_up and not a.is_equal_approx(b) and first>0. and not (close and stage.active):
		var drive:=first if rank==1 else maxf(.10,first-.168)
		var direction:=a.direction_to(b)
		if stage.active:direction.y=0.
		caster.dash(direction*(29. if rank==1 else 14.),speed,drive)
	var counts:={}
	var defeated:={}
	var index:=prefix
	var end:=first
	var drain:=0.
	var drain_at:=0.
	var changes:Array[Vector2]=[]
	var replies:={}
	for i in logs.size():
		var hit:=logs[i]
		var victim:int=hit.get("target_id",pid)
		if victim==pid:
			if hit.get("effect_type")==SkillEffect.EffectType.CLONE_SHIELD and stage.active:
				_defer_hit(first,stage.pulse.bind(pid,"clone",S.JADE,false,key))
			continue
		if not cards.has(victim):continue
		if defeated.has(victim):
			due[i]=-1.
			continue
		var amount:int=counts.get(victim,0)
		var result:Dictionary=hit.get("result",{})
		if not result.has("damage_dealt") and (amount or damage_targets.has(victim)):continue
		counts[victim]=amount+1
		var n:int=index if chain else amount
		var total:int=segments if chain else damage_targets.get(victim,1)
		var lag:=0. if SettingsManager.reduced_fx else ArenaFX.segment(first,n,total)
		if chain and n>0 and group and lag>0.:
			_defer_hit(lag-.063,caster.actor.redirect.bind(center_of(victim).x-a.x,caster.actor._track,lag))
		due[i]=lag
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
			SkillEffect.EffectType.ZEUS_SUMMON_MUTANT,SkillEffect.EffectType.ZEUS_SUMMON_CLODIA:
				actual="charge"
				tone=Color("#cb98ff")
		if _deflected(result):
			actual="ward"
			if result.get("invincible") or result.get("immune_next_attack") or result.get("counter_immune"):actual="immune"
			elif result.get("counter_stance_triggered") or result.get("uchiha_counter_triggered"):actual="parry"
			elif result.get("clone_destroyed"):actual="clone"
			tone=S.GOLD if actual!="immune" else Color("#9edbff")
		end=maxf(end,lag)
		var primary:=index==0
		var last:=total>1 and n==total-1
		var defender:ArenaUnit=cards[victim]
		var lethal:=false
		var heal:float=result.get("total_heal",0.)+result.get("lifesteal_heal",0.)
		if heal>0.:
			changes.append(Vector2(lag,heal))
			if result.get("lifesteal_heal",0.)>0.:
				drain+=result.lifesteal_heal
				drain_at=lag
		var hurt:bool=result.get("damage_dealt",0)>0. or result.has("hp_set_to")
		if hurt:
			var remaining:float=result.get("remaining_hp",result.get("hp_set_to",defender.player.hp))
			defender.queue_hp(remaining,lag)
			lethal=remaining<=0.
			if lethal:defeated[victim]=true
		elif actual=="heal":defender.queue_hp(result.get("remaining_hp",defender.player.hp),lag,true)
		var heavy:=hurt and ((rank>=3 and primary and total==1) or last)
		if stage.active:
			stage.aim_cast(pid,victim,actual,tone,lag,heavy,primary and not follow_up,key,lethal,rank,group)
		elif not SettingsManager.reduced_fx:
			add_child(ArenaFX.new(a,center_of(victim),tone,actual,maxf(0.,lag-ArenaFX.TRAVEL)))
		var power:float=[0.,6.,10.,16.,23.][rank]
		if total>1:power*=1.26 if last else .45+n*.095
		var impulse:=a.direction_to(center_of(victim))*power
		if close and primary:impulse=Vector2(signf(facing)*power,impulse.y*.22)
		var volume:=1. if primary or last else (.59+n*.083 if n else 0.)
		var reaction:=actual
		if result.has("summon_id"):reaction="summon"
		if not hurt and not _deflected(result) and not result.has("knockdown_turns") and actual not in ArenaFX.SUPPORT:
			reaction="pose" if support else "guard"
		if result.get("counter_stance_triggered") or result.get("uchiha_counter_triggered"):
			reaction="parry"
			var returned:float=result.get("counter_damage",0.)+result.get("uchiha_counter_damage",0.)
			var reply:=lag+.094 if lag>0. else 0.
			if returned>0.:
				changes.append(Vector2(reply,-returned))
				end=maxf(end,reply)
			if replies.has(reply):replies[reply].amount+=returned
			else:replies[reply]={"impulse":-impulse,"amount":returned}
		var striker:=pid if not follow_up and (not chain or last or total==1) else -1
		_respond(defender,reaction,impulse,lag,volume if hurt else 0.,heavy,striker,rank,primary or last,result)
		index+=1
	for at in replies:
		_defer_hit(at,_counter.bind(pid,replies[at].impulse,replies[at].amount))
	if changes:
		# 群攻各目标的吸血可以同帧，反击稍后落下，均按可见触点推进。
		changes.sort_custom(func(x,y):return x.x<y.x)
		if not caster.has_pending_hp():caster.last_hp=before
		var life:=caster.settled_hp()
		for change in changes:
			life+=change.y
			caster.queue_hp(minf(caster.player.get_max_hp(),life),change.x,change.y>0.)
	if drain>0.:float_text(pid,"+"+caster._number(drain),S.JADE,19,0,drain_at)
	_impact_remaining=maxf(_impact_remaining,end)
	notice.impact(logs,end)
	return due

static func _deflected(result:Dictionary) -> bool:
	return (result.has("damage_dealt") and result.damage_dealt<=0.) or (result.get("counter_immune",false) and not result.has("hp_set_to"))

static func _pause(rank:int) -> float:
	return [0.,.018,.032,.062,.104][rank]

func _counter(id:int,impulse:Vector2,amount:float) -> void:
	if not cards.has(id):return
	var unit:ArenaUnit=cards[id]
	if amount<=0.:
		react(id,"immune","免疫反击",S.GOLD)
		return
	float_text(id,"反击 −"+unit._number(amount),S.RUBY,16)
	if unit.actor._segments<=1 or unit.actor._move.is_empty():
		unit.actor.play("hit",SettingsManager.anim_speed,-impulse.x)
	unit.recoil(impulse.limit_length(11.),SettingsManager.anim_speed)
	SFXManager.play("hit",.78)
	if stage.active:stage.pulse(id,"counter",S.RUBY)

func _defer_hit(lag:float,callback:Callable) -> void:
	if lag<=0. or SettingsManager.reduced_fx:
		callback.call()
		return
	_pending_hits.append({"left":lag,"play":callback})

func elimination_sound(id:int) -> void:
	var unit:ArenaUnit=cards[id]
	_defer_hit(unit.health_delay()+.095,SFXManager.play.bind("eliminate"))

func blessing(card:ArenaUnit,title:String) -> void:
	var id:=card.player.player_id
	var lag:=card.health_delay()
	if title in ["免死金牌","涅槃"]:
		stage.survived(id)
		# 客户端先收到祝福，再收到新生命值。只补显示队列，完整帧仍可随时纠正。
		var hp:=card.player.hp
		if hp<=0.:hp=1. if title=="免死金牌" else card.player.get_max_hp()*.5
		if lag>0.:card.queue_hp(hp,lag,true)
		_defer_hit(lag,SFXManager.play.bind("revive"))
		if stage.active:_defer_hit(lag+.06,stage.pulse.bind(id,"heal" if title=="涅槃" else "ward",S.GOLD))
	float_text(id,title+" 生效",S.GOLD,16,1,lag)

func _fade(node:Node) -> Tween:
	var t:=node.create_tween().set_speed_scale(SettingsManager.anim_speed)
	_fades=_fades.filter(func(old:Tween):return old.is_valid())
	_fades.append(t)
	return t

const DEFENSE_AND_SUPPORT:=["shield","clone","heal","ward","parry","immune","pose","guard","summon"]

func _respond(defender:ArenaUnit,kind:String,impulse:Vector2,lag:float,volume:float,heavy:bool,pid:=-1,rank:=2,accent:=true,result:Dictionary={}) -> void:
	var id:=defender.player.player_id
	var wounded:bool=result.get("remaining_hp",defender.player.hp)<=defender.player.get_max_hp()*.25
	if accent and cards.has(pid) and not SettingsManager.reduced_fx and kind not in DEFENSE_AND_SUPPORT:
		var caster:SkyActor=cards[pid].actor
		_defer_hit(lag,caster.hold.bind(_pause(rank),caster._track,caster._segments))
	_defer_hit(lag,_contact.bind(id,kind,impulse,volume,heavy,rank,accent,wounded))

func _contact(id:int,kind:String,impulse:Vector2,volume:float,heavy:bool,rank:int,accent:bool,wounded:bool) -> void:
	var defender:ArenaUnit=cards.get(id)
	if not defender:return
	var speed:=SettingsManager.anim_speed
	var actor:=defender.actor
	if kind in DEFENSE_AND_SUPPORT:
		if kind=="summon":
			actor.play("revive",speed,-impulse.x)
			if stage.active:stage.pulse(id,"charge",Color("#cb98ff"))
			return
		if kind=="immune":
			SFXManager.play("dodge",.63)
			return
		var block:=kind in ["ward","parry"]
		actor.play("pose" if kind in ["heal","pose"] else ("block" if block else "guard"),speed,-impulse.x)
		if block:
			SFXManager.play("shield",.77)
			defender.recoil(impulse.limit_length(3.7),speed)
			if kind=="parry" and volume>0. and stage.active:stage.pulse(id,"parry",S.GOLD)
		return
	var pause:=_pause(rank) if accent else .012
	actor.play("wound" if wounded else "hit",speed,-impulse.x)
	if volume>0.:SFXManager.play("hit",volume)
	if SettingsManager.reduced_fx:return
	actor.hold(pause*.57)
	defender.recoil(impulse,speed,pause*.57)
	if stage.active and accent and volume>0.:
		stage.framing.hit(impulse,(.086 if heavy else .024) if rank>1 else .011)
	actor.modulate=Color(1.32,1.13,1.08) if heavy else Color(1.17,1.08,1.04)
	var t:=_fade(defender)
	t.tween_property(actor,"modulate",Color.WHITE,.092).set_delay(pause*.6)

func _stop_hits() -> void:
	for t in _fades:
		if t.is_valid():t.kill()
	_fades.clear()
	_pending_hits.clear()
	_cast_health.clear()
	_cast_badges.clear()
	if is_instance_valid(_cutin):
		_cutin._set_band(false)
		if is_instance_valid(_cutin._portrait):_cutin._portrait.hide()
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

func cancel_actions(keep_health:=false) -> void:
	_stop_hits()
	notice.reset()
	_impact_remaining=0.
	stage.cancel_actions()
	for unit:ArenaUnit in cards.values():
		var prior:=unit.settled_hp()
		unit.reset_pose()
		if keep_health:unit.last_hp=prior

func reconcile_actions() -> void:
	for unit:ArenaUnit in cards.values():
		if not unit.has_pending_hp():continue
		var current:=GameManager.get_player(unit.player.player_id)
		if current!=unit.player or not is_equal_approx(maxf(0.,current.hp),unit.settled_hp()):
			cancel_actions()
			return

func rewind() -> void:
	cancel_actions()
	if stage.active:
		stage.garden.domain=0.
		for id in seats:stage.pulse(id,"charge",Color("#cbb4ff"),false,"别天神")
	notice.tell("回溯","恢复上轮战况",1.08)

func nine_tails(pid:int,level:int,targets:Array[int]) -> void:
	if not cards.has(pid):return
	var hue:=Color("#ff7742") if level<3 else Color("#e08aff")
	var title:String=["","咆哮","大爪","尾兽玉"][clampi(level,1,3)]
	var rank:=4 if level==1 else 3
	var lag:float=0. if SettingsManager.reduced_fx else [0.,ArenaFX.ULTIMATE_TIMES["漂泊九尾"],.49,.78][level]
	# 回合末的第二、三阶段可能紧跟另一人的技能与延迟伤害，不越过前一段生命变化。
	var queued:=level>1 and _impact_remaining>0. and lag>0.
	var start:=_impact_remaining if queued else 0.
	if queued:lag=.28
	_defer_hit(start,_tails_cue.bind(pid,level,lag,title,targets.size()))
	lag+=start
	if level==1:show_signature(pid,"漂泊九尾",pid,hue,lag)
	if stage.active:stage.garden.domain=1.
	_impact_remaining=maxf(_impact_remaining,lag)
	var kind:String=["","ember","phase","nova"][level]
	_defer_hit(lag-.18,SFXManager.play.bind(kind))
	var source:ArenaUnit=cards[pid]
	var drain:=source.player.hp-source.settled_hp()
	if drain>0. and source.queue_hp(source.player.hp,lag,true):
		float_text(pid,"+"+source._number(drain),S.JADE,19,0,lag)
	for i in targets.size():
		var id:=targets[i]
		if not cards.has(id):continue
		var card:ArenaUnit=cards[id]
		# 九尾按阶段同步剩余血量，单次基础伤害不能代表整段的实际扣血。
		var loss:=maxf(0.,card.settled_hp()-card.player.hp)
		if loss>0.:card.queue_hp(card.player.hp,lag)
		var immune:=card.player.invincible_turns>0 or card.player.nine_tails_invincible
		var outcome:=kind if loss>0. else ("immune" if immune else "ward")
		var heavy:=level==3 and i==0 and loss>0.
		if stage.active:
			stage.aim_cast(pid,id,outcome,hue,lag,heavy,i==0 and not queued,"漂泊九尾",loss>0. and card.player.hp<=0.,rank,targets.size()>1)
		elif not SettingsManager.reduced_fx:
			add_child(ArenaFX.new(center_of(pid),center_of(id),hue,outcome,lag-ArenaFX.TRAVEL))
		if loss>0.:
			float_text(id,"−"+card._number(loss),S.RUBY,23,0,lag)
		else:float_text(id,"无敌" if immune else "抵挡",S.GOLD,16,0,lag)
		_respond(card,outcome,center_of(pid).direction_to(center_of(id))*11.,lag,1. if i==0 else 0.,heavy,pid,rank,i==0)

func _tails_cue(pid:int,level:int,lag:float,title:String,count:int) -> void:
	if not cards.has(pid):return
	notice.tell("九尾 · "+title,"%d 人受到波及"%count)
	cards[pid].actor.play("ultimate" if level==1 else "cast",SettingsManager.anim_speed,0.,lag if lag else ArenaFX.IMPACT,"漂泊九尾")

# 回合末可能紧跟一次出招。按显示顺序结清生命与飘字，避免燃烧覆盖主动技能。
func late_damage(id:int,text:String,amount:float,remaining:float) -> void:
	if not cards.has(id):return
	var delay:=_impact_remaining+.135 if _impact_remaining>0. and not SettingsManager.reduced_fx else 0.
	if amount>0.:
		cards[id].queue_hp(remaining,delay)
		_impact_remaining=maxf(_impact_remaining,delay)
		_defer_hit(delay,play_effect.bind(id,"strike"))
	float_text(id,text,S.RUBY if amount>0. else S.GOLD,16,1 if delay>0. else 0,delay)
	_defer_hit(delay,SFXManager.play.bind("hit" if amount>0. else "shield",.58))

func forged(caster:int,target:int) -> void:
	if not cards.has(caster) or not cards.has(target):return
	var source:ArenaUnit=cards[caster]
	if caster!=target:
		source.actor.play("cast",SettingsManager.anim_speed,center_of(target).x-center_of(caster).x,ArenaFX.IMPACT,"圣剑锻造")
	if stage.active:stage.pulse(target,"charge",S.GOLD,false,"圣剑锻造")
	elif not SettingsManager.reduced_fx:
		var at:=center_of(target)
		add_child(ArenaFX.new(at,at,S.GOLD,"charge"))
	float_text(target,"圣剑锻造",S.GOLD,16)

func play_effect(id: int, type: String, key:="",contact:=.0) -> void:
	var c: ArenaUnit = cards.get(id)
	if not c:
		return
	var color := S.JADE
	match type:
		"aura","charge":
			c.actor.play("charge",SettingsManager.anim_speed)
			color = Color("#ffca4b")
		"bell","shield","clone","parry":
			if key=="Around Caliburn":
				c.actor.play("cast",SettingsManager.anim_speed,0.,contact if contact>0. else ArenaFX.IMPACT,key)
			else:c.actor.play("guard",SettingsManager.anim_speed)
			color = S.GOLD if type == "bell" else Color("#43b8ff")
		"heal":
			if contact>.8:
				c.actor.play("charge",SettingsManager.anim_speed)
				_defer_hit(contact-.26,c.actor.play.bind("pose",SettingsManager.anim_speed))
			else:c.actor.play("pose",SettingsManager.anim_speed)
		"seal","arsenal":
			c.actor.play("cast",SettingsManager.anim_speed,0.,contact if contact>0. else ArenaFX.IMPACT,key)
			color=S.GOLD if type=="seal" else ArenaFX.COLORS[type]
		"strike":
			# 同一帧的燃烧与延迟伤害只提示损失，不抢走尚未完成的出招姿势。
			if c.actor._move in ["attack","rush","cast","ultimate","ultimate_rush","transform"]:return
			c.actor.play("hit",SettingsManager.anim_speed)
			color = S.RUBY
	if stage.active:
		_defer_hit(maxf(0.,contact-.26),stage.pulse.bind(id,"charge" if type=="aura" else type,color,false,key))
	elif not SettingsManager.reduced_fx:
		var anchor := center_of(id)+Vector2(0,c.size.y*(0.17 if type=="strike" else 0.08))
		add_child(ArenaFX.new(anchor,anchor,color,type,maxf(0.,contact-.26)))

func float_text(id: int, text: String, color: Color, points := 23, hit := 0, delay:=.0) -> void:
	var p := center_of(id)
	var span := 220.
	if cards.has(id):
		var side:=(-1. if p.x<size.x*.5 else 1.)
		p.x += side*cards[id].size.x*.61
		span = clampf(S.font(800).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+22,80,220)
	if hit > 0:
		p += Vector2(31 if hit%2 else -31,24 if points<23 else -9*hit)
	var popup := S.label(self,text,points,color,800,HORIZONTAL_ALIGNMENT_CENTER)
	popup.add_theme_color_override("font_outline_color",S.NIGHT)
	popup.add_theme_constant_override("outline_size",5)
	popup.z_index = 8
	S.place(popup,clampf(p.x-span*.5,0,size.x-span),p.y-28,span,39)
	if not SettingsManager.reduced_fx:
		popup.hide()
	_defer_hit(delay,_rise.bind(popup,id,hit,points>=23))

func _rise(popup:Label,id:int,index:int,numeric:bool) -> void:
	if not is_instance_valid(popup) or popup.is_queued_for_deletion():return
	var t:=_fade(popup)
	t.set_parallel()
	if stage.framing.isolated and stage.figures.has(id):
		var shot:=stage.framing.cue
		var side:float=shot.sign_x*(-1. if shot.actor==id else 1.)
		t.tween_method(_track_number.bind(popup,id,index,side),0.,1.,.60)
		if numeric:
			popup.pivot_offset=popup.size*.5
			popup.rotation=-side*.092
			popup.add_theme_color_override("font_color",Color("#fff3db"))
			popup.add_theme_color_override("font_shadow_color",Color("#b0273e") if popup.text.begins_with("−") else S.JADE)
			popup.add_theme_constant_override("shadow_offset_x",-2)
			popup.add_theme_constant_override("shadow_offset_y",2)
			popup.scale=Vector2.ONE*(1.8 if stage.framing.cue.tier==4 else 1.5)
			t.tween_property(popup,"scale",Vector2.ONE*1.12,.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		t.tween_property(popup,"position:y",maxf(5,popup.position.y-39),0.47).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	popup.show()
	t.tween_property(popup,"modulate:a",0.0,0.26).set_delay(0.34)
	t.chain().tween_callback(popup.queue_free)

func _track_number(age:float,popup:Label,id:int,index:int,side:float) -> void:
	if not stage.active or not stage.figures.has(id):return
	var model:MeshInstance3D=stage.figures[id].model
	var p:=stage.screen_point(model.global_position)
	var width:=p.distance_to(stage.screen_point(model.global_position+model.global_basis.x))
	var x:=p.x+side*minf(width*.645,180.)-popup.size.x*.5
	if index>0:x+=side*(28. if index%2 else -26.)
	# 靠屏幕边缘时横向错位会被裁掉，后续数字从较低一行追入。
	var y:=p.y-22.-width*.084+minf(3.,index)*29.-36.*(1.-pow(1.-age,3.))
	popup.position=Vector2(clampf(x,10.,size.x-popup.size.x-10.),clampf(y,76.,size.y-155.))
