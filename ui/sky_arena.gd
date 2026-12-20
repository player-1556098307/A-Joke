## 同一片场地随人数变换光景，座位距离与选择规则由 BattleSession 决定。
class_name SkyArena
extends Control

signal selected(pid: int)
signal inspect(pid: int)
signal hover(pid: int, inside: bool)

const S = preload("res://ui/sky_theme.gd")
const SHIFT_SECONDS := .62
var cards := {}
var court := BattleCourt.new()
var travel := 1.0
var seats: Array[int] = []
var _origin := 0
var _start := {}
var _destination := {}
var local_id := -1
var tower := false
var skill: SkillData
var _target := -1
var _hover_time := 0.0
var _zoom: Tween
var _cutin: SkillCutin

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(court)
	resized.connect(arrange)

func populate(players: Array[PlayerState], pid: int) -> void:
	local_id = pid
	skill = null
	_target = -1
	for child in get_children():
		if child==court: continue
		child.hide()
		child.queue_free()
	cards.clear()
	seats.clear()
	court.start_count = players.size()
	for p in players:
		_add_unit(p)
	_origin = maxi(0,_alive_order().find(local_id))
	arrange()

func _add_unit(p: PlayerState) -> void:
	var card := ArenaUnit.new()
	add_child(card)
	card.setup(p,local_id)
	card.activated.connect(func(id): selected.emit(id))
	card.inspect.connect(func(id): inspect.emit(id))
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
	if _zoom: _zoom.kill()
	scale = Vector2.ONE
	pivot_offset = size*.5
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
		var rect := BattleCourt.slot(safe,order.size(),index,unit.player.is_zeus_boss)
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
	if t>=1.0:
		_start.clear()
		_destination.clear()
	queue_redraw()

func _hover(pid: int, inside: bool) -> void:
	if skill and inside and cards[pid].valid:
		_target = pid
	elif _target == pid:
		_target = -1
	hover.emit(pid,inside)
	queue_redraw()

func highlight(pid: int) -> void:
	for unit: ArenaUnit in cards.values():
		unit.focus = unit.player.player_id == pid
		unit.queue_redraw()
	queue_redraw()

func aim(next: SkillData, center_id := -1) -> void:
	skill = next
	if next and travel<1: _shift(1.0)
	_target = center_id
	var actor := GameManager.get_player(local_id)
	for unit: ArenaUnit in cards.values():
		if not unit.player.is_alive:
			continue
		unit.selection = skill != null
		unit.valid = false
		if skill and actor:
			if ActionRules.targets_all(skill):
				unit.valid = unit.player != actor and unit.player.untargetable_turns <= 0 and ActionRules.in_range(actor,skill,unit.player,GameManager._distance_system)
			elif ActionRules.needs_target(skill):
				unit.valid = ActionRules.target_issue(actor,skill,unit.player,GameManager._distance_system).is_empty()
			else:
				unit.valid = unit.player == actor
		unit.modulate = Color.WHITE if not skill or unit.valid else Color(0.52,0.59,0.68,0.8)
		unit.refresh()
	queue_redraw()

func shift_remaining() -> float:
	return 0.0 if SettingsManager.reduced_fx else (1.0-travel)*SHIFT_SECONDS/SettingsManager.anim_speed

func _process(delta: float) -> void:
	if travel<1.0:
		_shift(1.0 if SettingsManager.reduced_fx else minf(1.0,travel+delta*SettingsManager.anim_speed/SHIFT_SECONDS))
	if skill:
		_hover_time += delta
		queue_redraw()

func center_of(pid: int) -> Vector2:
	var unit: ArenaUnit = cards.get(pid)
	return unit.position + unit.size * 0.5 if unit else size*0.5

func _draw() -> void:
	if not skill or not cards.has(local_id):
		return
	var a := center_of(local_id)
	for pid in cards:
		var unit: ArenaUnit = cards[pid]
		if not unit.valid or not unit.player.is_alive or pid == local_id:
			continue
		var b := center_of(pid)
		var dir := a.direction_to(b)
		var from := a + dir*32
		var to := b - dir*31
		var chosen: bool = _target == pid or ActionRules.targets_all(skill)
		if chosen:
			draw_line(from,to,Color("#905726"),5,true)
			draw_line(from,to,S.GOLD,3,true)
			draw_circle(from.lerp(to,fmod(_hover_time*1.8,1.0)),4,Color.WHITE)
		else:
			draw_dashed_line(from,to,Color("#153e65bc"),2,6)

func reveal(pid: int, gesture: int) -> void:
	var card: ArenaUnit = cards.get(pid)
	if not card or gesture not in [1,2,3,4,5]:
		return
	var mark := TextureRect.new()
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.texture = S.hand(gesture)
	mark.z_index = 5
	card.add_child(mark)
	S.place(mark,card.size.x-31,27,42,42)
	mark.pivot_offset = mark.size*0.5
	mark.scale = Vector2.ONE*0.4
	var t := mark.create_tween()
	t.tween_property(mark,"scale",Vector2.ONE,0.16).set_trans(Tween.TRANS_BACK)
	t.tween_property(mark,"modulate:a",0.0,0.15).set_delay(0.31)
	t.tween_callback(mark.queue_free)

func show_signature(pid: int, key: String, target_id: int, tint: Color) -> void:
	if SettingsManager.reduced_fx or not cards.has(pid):
		return
	var p: PlayerState = cards[pid].player
	var name_ := "宇智波流·日晕舞" if key == "日晕舞" else key
	var art: Texture2D
	for sk in p.get_all_skills():
		if sk.skill_name == name_:
			art = SkillArt.icon(p.character,sk,p.gate_count>=8)
			break
	if not art:
		art = SkillArt.named(p.character,name_,p.gate_count>=8)
	if not art is AtlasTexture:
		float_text(pid,key,S.GOLD,15)
		return
	if is_instance_valid(_cutin):
		_cutin.queue_free()
	var label: String = SkillArt.LABELS.get(name_,name_)
	var who := CharacterRegistry.short_name(p.character)
	_cutin = SkillCutin.new(art,label,who,tint,center_of(target_id).x < size.x*.5)
	add_child(_cutin)

func play_skill(logs: Array[Dictionary]) -> void:
	if logs.is_empty():
		return
	var entry := logs[0]
	var pid: int = entry.get("attacker_id",-1)
	var caster: ArenaUnit = cards.get(pid)
	if not caster:
		return
	var target_id: int = entry.get("target_id",pid)
	var key: String = entry.get("skill_name","普攻")
	var basic := key in ["","普攻"]
	var family := ArenaFX.element(key)
	var fx_color: Color = Color("#ffb24e") if basic else ArenaFX.COLORS.get(family,SkyActor.ACCENTS[caster.actor.role])
	var effect: int = entry.get("effect_type", -1)
	var support := effect in [SkillEffect.EffectType.SHIELD,SkillEffect.EffectType.HEAL,SkillEffect.EffectType.CLONE_SHIELD]
	var a := center_of(pid)
	var b := center_of(target_id)
	var speed := SettingsManager.anim_speed
	caster.actor.play("attack" if basic else "cast",speed)
	if not support and not a.is_equal_approx(b) and not SettingsManager.reduced_fx:
		caster.actor.left = b.x < a.x
		caster.actor.queue_redraw()
		caster.dash(a.direction_to(b)*(29.0 if basic else 16.0),speed)
	if not basic and not SettingsManager.reduced_fx:
		if _zoom:
			_zoom.kill()
		pivot_offset = a.lerp(b,0.5)
		scale = Vector2.ONE
		_zoom = create_tween().set_speed_scale(speed)
		_zoom.tween_property(self,"scale",Vector2.ONE*1.065,0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_zoom.tween_property(self,"scale",Vector2.ONE,0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		show_signature(pid,key,target_id,fx_color)
	if support:
		play_effect(target_id,"shield" if effect != SkillEffect.EffectType.HEAL else "heal")
		return
	var counts := {}
	for hit in logs:
		var victim: int = hit.get("target_id",pid)
		if victim == pid or not cards.has(victim):
			continue
		var amount: int = counts.get(victim,0)
		if amount > 0 and hit.get("effect_type",-1) not in [SkillEffect.EffectType.DAMAGE,SkillEffect.EffectType.TRUE_DAMAGE,SkillEffect.EffectType.PIERCE_DAMAGE]:
			continue
		counts[victim] = amount+1
		var wait := amount*0.118
		if not SettingsManager.reduced_fx:
			var chest := center_of(victim)+Vector2(0,cards[victim].size.y*0.17)
			add_child(ArenaFX.new(a,chest,fx_color,family,0.03+wait))
		var actor: SkyActor = cards[victim].actor
		var t := actor.create_tween().set_speed_scale(speed)
		t.tween_callback(actor.play.bind("hit",speed)).set_delay(0.2+wait)
		if amount and not SettingsManager.reduced_fx:
			t.tween_callback(SFXManager.play.bind("attack",0.52))
		t.tween_property(actor,"modulate",Color(1.65,1.18,1.18),0.05)
		t.tween_property(actor,"modulate",Color.WHITE,0.08)

func play_effect(id: int, type: String) -> void:
	var c: ArenaUnit = cards.get(id)
	if not c:
		return
	var color := S.JADE
	match type:
		"aura":
			c.actor.play("charge",SettingsManager.anim_speed)
			color = Color("#ffca4b")
		"bell","shield":
			c.actor.play("guard",SettingsManager.anim_speed)
			color = S.GOLD if type == "bell" else Color("#43b8ff")
		"strike":
			c.actor.play("hit",SettingsManager.anim_speed)
			color = S.RUBY
	if not SettingsManager.reduced_fx:
		var anchor := center_of(id)+Vector2(0,c.size.y*(0.17 if type=="strike" else 0.08))
		add_child(ArenaFX.new(anchor,anchor,color,type))

func float_text(id: int, text: String, color: Color, points := 23, hit := 0) -> void:
	var p := center_of(id)
	if hit > 0:
		p += Vector2(31 if hit%2 else -31,-9*hit)
	var popup := S.label(self,text,points,color,800,HORIZONTAL_ALIGNMENT_CENTER)
	popup.add_theme_color_override("font_outline_color",S.NIGHT)
	popup.add_theme_constant_override("outline_size",5)
	popup.z_index = 8
	S.place(popup,clampf(p.x-110,0,size.x-220),p.y-28,220,39)
	var t := popup.create_tween().set_speed_scale(SettingsManager.anim_speed)
	if not SettingsManager.reduced_fx:
		popup.hide()
		t.tween_callback(popup.show).set_delay(0.18+hit*0.118)
	t.tween_property(popup,"position:y",maxf(5,popup.position.y-39),0.47).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(popup,"modulate:a",0.0,0.26).set_delay(0.34)
	t.tween_callback(popup.queue_free)
