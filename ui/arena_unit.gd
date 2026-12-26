## 每个座位的显示与点按区域。只读取 PlayerState，动作不会改动结算。
class_name ArenaUnit
extends Control

signal activated(pid: int)
signal inspect(pid: int)
signal hovered(pid: int, inside: bool)

const Tags = preload("res://ui/four_tags.gd")
const HOLD_MS := 380
const ACTOR_TOP := 31.0
var actor := SkyActor.new()
var court: BattleCourt
var slot_key := 0
var marked := false
var out_of_range := false
var player: PlayerState:
	set(value):
		if player and player!=value:reset_pose()
		player=value
var self_id := -1
# 文字提供无障碍描述、战场检查与标记热区，绘制统一交给 Tags。
var label := Label.new()
var hp := Label.new()
var energy := Label.new()
var state := Label.new()
var marks := Label.new()
var badges := []
var visible_badges := 0
var intent_box := Rect2()
var advancing := false
var last_hp := -1.
var trail_hp := 0.
var trail_age := 0.
const TRAIL_SECONDS:=.33
var _hits:Array[Vector2]=[] # x 为 1× 命中时刻，y 为该段结算后的生命。
var _hit_time:=0.
var _display_hp:=0.
var status_box := Rect2()
var intent := Label.new()
var focus := false
var selection := false
var valid := false
var ally := false
var distance := 0
var _pressed := -1
var _inside := false
var _press_pos := Vector2.ZERO
var _pose_tween: Tween
var _death_tween: Tween
var _faded := false

var _hud_shift:=Vector2.ZERO
var _hud_side:=0
static var _offsets:Array[Vector2]=[Vector2.ZERO]

func setup(p: PlayerState, local_id: int) -> void:
	set_process(false)
	player = p
	self_id = local_id
	name = "Player_%d" % p.player_id
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(actor)
	actor.idle_offset = p.player_id*0.479
	actor.setup(p.character)
	label.name = "NameLabel"
	hp.name = "HpText"
	for field: Label in [label,hp,energy,state,marks,intent]:
		field.mouse_filter = MOUSE_FILTER_IGNORE
		field.hide()
		add_child(field)
	marks.clip_text = true
	marks.self_modulate = Color.TRANSPARENT
	set_notify_local_transform(true)
	mouse_entered.connect(func():
		_inside = true
		hovered.emit(player.player_id,true)
		queue_redraw())
	mouse_exited.connect(func():
		_inside = false
		_pressed = -1
		hovered.emit(player.player_id,false)
		queue_redraw())
	resized.connect(_arrange)
	refresh()

func _notification(what: int) -> void:
	if what==NOTIFICATION_LOCAL_TRANSFORM_CHANGED and player and player.is_alive and is_inside_tree():
		# 等尺寸的角色换边时没有 resized 通知，色签和点击区也需跟着换边。
		if get_parent()._teleport or get_parent().travel>=1.:
			Tags.place_badges(self)
			queue_redraw()

func _arrange() -> void:
	pivot_offset = Vector2(size.x*.5,size.y-20)
	actor.position = Vector2(0,ACTOR_TOP)
	actor.size = Vector2(size.x,maxf(0,size.y-ACTOR_TOP))
	if is_inside_tree() and (get_parent()._teleport or get_parent().travel>=1.):Tags.place_badges(self)

# 只在普通补位过程中求解。触控与绘制共用同一锚点，飞雷神仍锁到终点。
func _has_anchor() -> bool:
	var field:=get_parent()
	return _hud_side!=0 and not field._teleport and field.travel>0. and field.travel<1.

func hud_rect() -> Rect2:
	if _has_anchor():return Rect2(position+_hud_shift,size)
	var field:=get_parent()
	return field._destination.get(player.player_id,get_rect()) if field.travel>0. and field.travel<1. else get_rect()

func hud_left(default_left:bool) -> bool:
	return _hud_side<0 if _has_anchor() else default_left

static func arrange_moving_hud(field:Control) -> void:
	if field.travel<=0.:return
	var moving:bool=field.travel<1.
	if moving:
		var blocked:Array[Rect2]=[]
		var safe:=Tags.Print.S.safe_area(field.size)
		# 先圈出所有头脸，再从本人的头顶往外试最近的完整名牌位置。
		for id in field.seats:
			var u:ArenaUnit=field.cards[id]
			var w:=u.size.x
			blocked.append(Rect2(u.position+Vector2(w*.28,42+w*.15),Vector2(w*.44,w*.28)).grow(1))
		for id in field.seats:
			if not field.cards[id]._fit_name(blocked,safe):
				moving=false
				break
	for id in field.seats:
		var u:ArenaUnit=field.cards[id]
		if not moving:
			u._hud_side=0
			u._hud_shift=Vector2.ZERO
		Tags.place_badges(u)
		u.queue_redraw()

static func _blocked(rect:Rect2,occupied:Array[Rect2]) -> bool:
	for r in occupied:
		if rect.intersects(r):return true
	return false

func _fit_name(occupied:Array[Rect2],safe:Rect2) -> bool:
	if _offsets.size()==1:
		for radius in range(16,129,16):
			for k in 12:_offsets.append((Vector2.from_angle(k*TAU/12.)*radius).round())
	var tag:=Tags._intent(self,player.player_id==self_id,selection and valid)
	var span:=Tags.badge_span(badges,116.).x
	var gap:=maxf(34.,size.x*.34)
	var base:=Tags.nameplate(size)
	var t:float=get_parent().travel
	# 沿用上一帧避让方向，接近落点时把偏移平滑还给头顶。
	var prior:=_hud_shift*(.84*(1.-smoothstep(.61,.95,t))) if t>.08 else Vector2.ZERO
	var previous:=_hud_side
	for step in _offsets:
		var p:=base
		p.position+=position+prior+step
		p.position.y=maxf(p.position.y,safe.position.y+62.)
		if not safe.encloses(p) or p.end.y>safe.end.y-148 or _blocked(p,occupied):continue
		var c:=p.get_center().x
		var dir:=-1 if c<safe.get_center().x else 1
		if previous and t>.08 and t<.85:dir=previous
		for side in [dir,-dir]:
			_hud_side=side
			var badge:=Rect2(c-gap-span if side<0 else c+gap,p.position.y+Tags.BADGE_TOP+3,span,Tags.BADGE_HEIGHT)
			if span and (badge.position.x<safe.position.x+2 or badge.end.x>safe.end.x-2 or _blocked(badge,occupied)):continue
			var stamp:=Tags._intent_box(self,p.position-position,tag)
			stamp.position+=position
			if tag and (stamp.intersects(p) or _blocked(stamp,occupied)):continue
			_hud_shift=p.position-position-base.position
			intent_box=Rect2(stamp.position-position,stamp.size)
			occupied.append(p.grow(2))
			if tag:occupied.append(stamp.grow(2))
			if span:occupied.append(badge.grow(2))
			return true
	return false

func plate_rect() -> Rect2:
	var seat:=hud_rect()
	var plate:=Tags.nameplate(seat.size)
	plate.position+=seat.position-position
	return plate

func _hud_hit(point:Vector2) -> bool:
	return status_box.has_point(point) or plate_rect().has_point(point) or (selection and valid and intent_box.has_point(point))

func _body_hit(point:Vector2) -> bool:
	if point.y<ACTOR_TOP and get_parent().travel<1.:return false
	var offset := point-Vector2(size.x*.5,size.y-3)
	if absf(offset.x)<=size.x*.54 and offset.y>=-size.x*.12 and offset.y<=10: return true
	return Rect2(Vector2.ZERO,size).has_point(point)

func _has_point(point: Vector2) -> bool:
	if not player or not player.is_alive:return false
	if _hud_hit(point):return true
	if not _body_hit(point):return false
	var field:=get_parent()
	if field.travel<1.:
		# 交错时优先可读名牌，手指下同时有两个移动中的人物则不猜目标。
		for other in field.cards.values():
			if other==self or not other.visible or not other.player.is_alive:continue
			var local:Vector2=position+point-other.position
			if other._hud_hit(local) or other._body_hit(local):return false
	return true

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = Time.get_ticks_msec()
			_press_pos = position+event.position
			set_process(true)
		elif _pressed >= 0:
			_pressed = -1
			if _press_pos.distance_to(position+event.position)<=14 and _has_point(event.position):
				if status_box.has_point(event.position):
					inspect.emit(player.player_id)
				else:
					activated.emit(player.player_id)
		accept_event()
	elif event is InputEventMouseMotion and _pressed >= 0 and _press_pos.distance_to(position+event.position)>14:
		_pressed = -1

func _process(delta: float) -> void:
	if trail_age>0. or _hits:
		_advance_hp(delta*SettingsManager.anim_speed)
		if trail_age<=TRAIL_SECONDS:queue_redraw()
	if _pressed >= 0 and Time.get_ticks_msec() - _pressed >= HOLD_MS:
		_pressed = -1
		inspect.emit(player.player_id)
	if _pressed<0 and not _hits and trail_age<=0.:set_process(false)

func _draw() -> void:
	if player and size.x>=10:
		Tags.paint(self,_inside)

# 战场与左下角的生命槽共用命中时刻，结算与读屏仍读取实时数据。
func queue_hp(remaining:float,delay:float) -> bool:
	var before:float=_hits[-1].y if _hits else (trail_hp if trail_age>TRAIL_SECONDS else last_hp)
	var after:=maxf(0.,remaining)
	if after>=before:return false
	if SettingsManager.reduced_fx or delay<=0.:
		_clear_hits()
		last_hp=after
		return true
	if not _hits:
		_hit_time=0.
		_display_hp=before
		trail_hp=before
		trail_age=delay+TRAIL_SECONDS
		set_process(true)
	_hits.append(Vector2(_hit_time+delay,after))
	return true

func has_pending_hp() -> bool:
	return not _hits.is_empty() and _display_hp>0. and not SettingsManager.reduced_fx

func _clear_hits() -> void:
	_hits.clear()
	trail_age=0.

func _advance_hp(dt:float) -> void:
	if SettingsManager.reduced_fx:
		_clear_hits()
		if _faded:hide()
		return
	trail_age=maxf(0.,trail_age-dt)
	if not _hits:return
	_hit_time+=dt
	while _hits and _hits[0].x<=_hit_time+.00001:
		trail_hp=trailing_hp()
		var hit:Vector2=_hits.pop_front()
		_display_hp=hit.y
		trail_age=clampf(TRAIL_SECONDS-(_hit_time-hit.x),0.,TRAIL_SECONDS)
	if _faded and not _hits and not _death_tween:_play_fall(0.)

func shown_hp() -> float:
	if SettingsManager.reduced_fx:return player.hp
	if _hits:return _display_hp
	return trail_hp if trail_age>TRAIL_SECONDS else player.hp

func trailing_hp() -> float:
	return lerpf(shown_hp(),trail_hp,smoothstep(0.,TRAIL_SECONDS,trail_age)) if not SettingsManager.reduced_fx else player.hp

func refresh() -> void:
	var me := GameManager.get_player(self_id)
	ally = me != null and me.team_id != 0 and me.team_id == player.team_id
	if self_id >= 0:
		distance = GameManager.get_distance(self_id, player.player_id)
	var short_name := CharacterRegistry.short_name(player.character)
	var prefix := "我 · " if player.player_id == self_id else ("友 · " if ally else "")
	label.text = prefix + short_name
	hp.text = "HP "+Tags.Print.hp_text(player.hp,player.get_max_hp())
	energy.text = str(player.energy)
	actor.set_identity(player.character, player.gate_count >= 8)
	if _hits:
		# 相同终值的整帧同步不重排命中。不同的权威生命值取代旧演出。
		if not is_equal_approx(maxf(0.,player.hp),_hits[-1].y) and player.hp!=last_hp:_clear_hits()
	elif last_hp>player.hp and not SettingsManager.reduced_fx:
		trail_hp=maxf(last_hp,trail_hp if trail_age>0. else 0.)
		trail_age=ArenaFX.IMPACT+TRAIL_SECONDS
		set_process(true)
	elif player.hp>last_hp:
		trail_age=0.
	last_hp=player.hp
	badges=Tags.badges_for(player)
	var effects:=statuses(false)
	marks.text = " · ".join(mark_labels())
	marks.visible = not marks.text.is_empty()
	state.text = effects[0] if not effects.is_empty() else ""
	if effects.size() > 1:
		state.text += "  +%d" % (effects.size()-1)
	if selection:
		state.text = ("自己" if player.player_id == self_id else ("队友 " if ally else "距离 ") + str(distance)) if valid else "不可选"
	effects.append_array(mark_labels(true))
	accessibility_name = "%s，生命 %s，%s 气，%s" % [label.text,hp.text.trim_prefix("HP "),energy.text,"，".join(effects)]
	Tags.place_badges(self)
	if not player.is_alive:
		intent.hide()
		if not _death_tween and not has_pending_hp():hide()
	elif _faded or _death_tween:
		reset_pose()
		last_hp=player.hp
		_faded = false
		show()
		mouse_filter = MOUSE_FILTER_STOP
		actor.setup(player.character, actor.left, player.gate_count >= 8)
		scale = Vector2.ONE
		modulate = Color.WHITE
	queue_redraw()

func _number(n: float) -> String:
	return str(n).trim_suffix(".0")

func source_label(id:int) -> String:
	if id<0:return "来源未知"
	var owner:=GameManager.get_player(id)
	var who:="我" if id==self_id else (owner.player_name if owner else "")
	return "%d 号 %s"%[id+1,who]

func mark_labels(detailed := false) -> PackedStringArray:
	var result := PackedStringArray()
	for kind in ["飞雷神","解"]:
		var owners := player.ftg_marked_by if kind=="飞雷神" else player.jiedu_by
		if owners.is_empty():
			continue
		if not detailed:
			result.append(kind if owners.size()==1 else "%s×%d" % [kind,owners.size()])
			continue
		var sources := PackedStringArray()
		for id in owners:sources.append(source_label(id))
		result.append(("飞雷神标记" if kind=="飞雷神" else "【解】")+"　来自 "+"、".join(sources))
	return result

func statuses(include_marks := true) -> PackedStringArray:
	var s := PackedStringArray()
	for badge in badges:
		if badge[3]: s.append(badge[3])
	if player.ftg_marks: s.append("飞雷神余量 ×%d" % player.ftg_marks)
	if include_marks: s.append_array(mark_labels())
	if player.is_ai_controlled: s.append("托管")
	for hit in player.delayed_damages:
		s.append("延迟 %s 伤 · %d 回合" % [_number(hit.damage),hit.trigger_in])
	return s

func set_intent(text_: String) -> void:
	intent.text = text_
	queue_redraw()

func reset_pose() -> void:
	if _pose_tween:
		_pose_tween.kill()
		_pose_tween = null
	actor.position = Vector2(0,ACTOR_TOP)
	actor.modulate = Color.WHITE
	_clear_hits()
	last_hp = -1.
	if _death_tween:
		_death_tween.kill()
		_death_tween = null
	# 倒地状态留给 setup 识别，复活时再恢复缩放并播放起身动作。
	if _faded:hide()
	else:
		scale = Vector2.ONE
		actor.reset_motion()
	queue_redraw()

func dash(direction: Vector2, speed: float) -> void:
	if _pose_tween:
		_pose_tween.kill()
	actor.position = Vector2(0,ACTOR_TOP)
	_pose_tween = create_tween().set_speed_scale(speed)
	_pose_tween.tween_property(actor,"position",actor.position-direction*.22+Vector2(0,3),.08).set_trans(Tween.TRANS_QUAD)
	_pose_tween.tween_property(actor,"position",actor.position+direction,.129).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_pose_tween.tween_interval(.142)
	_pose_tween.tween_property(actor,"position",Vector2(0,ACTOR_TOP),0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func recoil(impulse:Vector2,speed:float) -> void:
	if (_faded and not has_pending_hp()) or SettingsManager.reduced_fx:return
	if _pose_tween:_pose_tween.kill()
	var base:=Vector2(0,ACTOR_TOP)
	_pose_tween=create_tween().set_speed_scale(speed)
	_pose_tween.tween_property(actor,"position",base+impulse,.068).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(actor,"position",base,.235).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func fall() -> void:
	if _faded:return
	_faded = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_pressed = -1
	focus = false
	selection = false
	intent.hide()
	if SettingsManager.reduced_fx:
		_clear_hits()
		hide()
		return
	show()
	if not _hits or _hits[-1].y>0.:_play_fall(ArenaFX.IMPACT)

func _play_fall(delay:float) -> void:
	# 结算先移除点击目标，等弹道到达才播放倒地帧。
	_death_tween = create_tween().set_speed_scale(SettingsManager.anim_speed)
	if delay>0.:_death_tween.tween_property(self,"scale",Vector2.ONE*1.045,.09).set_delay(delay-.09)
	_death_tween.tween_callback(actor.play.bind("fall",SettingsManager.anim_speed))
	_death_tween.tween_property(self,"modulate",Color("#ffb698"),.105)
	if delay<=0.:_death_tween.parallel().tween_property(self,"scale",Vector2.ONE*1.045,.09)
	_death_tween.tween_property(self,"scale",Vector2.ONE*.64,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.parallel().tween_property(self,"modulate",Color(.28,.31,.36,0),.32)
	_death_tween.tween_callback(hide)
