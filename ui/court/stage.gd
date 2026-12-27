## 透视场景只负责表现。以现有座位的脚点反投影到石板，保留原输入热区与环形距离。
extends TextureRect

const Garden=preload("res://ui/court/garden.gd")
const Effects=preload("res://ui/court/impact.gd")
const Figure=preload("res://ui/court/figure.gd")
const Finale=preload("res://ui/court/finale.gd")
var finale:Finale
var _lethal:={}
var viewport:SubViewport
var camera:Camera3D
var garden:Garden
var fx:Effects
var figures:={}
var rush:={}
var arena
var enabled:=true
var active:=false
var view:=0
var tilt:=0.
var _rear_clearance:=0.
var kick:=0.
var sky:=""
var elapsed:=0.
var clock:=0.
var action:=-1
var focus_light:OmniLight3D
var last_screen:=Vector2.ZERO
var mobile:=OS.has_feature("mobile")

func _ready() -> void:
	arena=get_parent()
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	expand_mode=EXPAND_IGNORE_SIZE
	stretch_mode=STRETCH_SCALE
	texture_filter=TEXTURE_FILTER_LINEAR
	show_behind_parent=true
	process_priority=7
	hide()

func _build() -> void:
	viewport=SubViewport.new()
	viewport.name="CourtViewport"
	viewport.own_world_3d=true
	viewport.transparent_bg=false
	viewport.gui_disable_input=true
	viewport.msaa_3d=Viewport.MSAA_DISABLED if mobile else Viewport.MSAA_2X
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	texture=viewport.get_texture()
	garden=Garden.new()
	garden.temple=arena.tower
	viewport.add_child(garden)
	camera=Camera3D.new()
	camera.current=true
	camera.near=.18
	camera.far=195.
	camera.fov=43.
	viewport.add_child(camera)
	focus_light=OmniLight3D.new()
	focus_light.omni_range=3.45
	focus_light.light_color=Color("#ffcb65")
	focus_light.light_energy=0.
	viewport.add_child(focus_light)
	fx=Effects.new()
	fx.floor_material=garden.floor_mat
	fx.wind.cinders=arena.tower
	viewport.add_child(fx)
	_resize()
	_camera()

func _resize() -> void:
	if not viewport:return
	var pixels:=size*Vector2(get_viewport().size)/get_viewport_rect().size.max(Vector2.ONE)
	if pixels==last_screen:return
	last_screen=pixels
	var factor:=minf(1.,(810. if mobile else 1440.)/maxf(1.,pixels.y))
	viewport.size=Vector2i((pixels*factor).round().max(Vector2(8,8)))

func _camera() -> void:
	var aspect:=size.aspect()
	# 接近 3:1 时进一步靠近场地，避免外侧柱脚挡住后排。
	var range_scale:=clampf((1.67-.15*smoothstep(2.25,2.94,aspect))/aspect,.46,1.1)
	# 七八席后排更靠近栏杆。召唤新增席位时随补位拉近，减员时保持构图。
	if arena.seats.size()>=7:_rear_clearance=maxf(_rear_clearance,smoothstep(.0,.9,arena.travel))
	range_scale*=lerpf(1.,.90+.10*tilt,_rear_clearance)
	var origin:=Vector3(0,.47,-.04)
	var boom:=Vector3(0,5.36,11.42)*range_scale
	var yaw:=.105*tilt+.015*sin(elapsed*.19)
	camera.position=origin+boom.rotated(Vector3.RIGHT,-.088*tilt).rotated(Vector3.UP,yaw)
	camera.look_at(origin)
	camera.h_offset=sin(clock*106.)*kick
	camera.v_offset=cos(clock*147.)*kick

func _world(at:Vector2,eye:Vector3=camera.position) -> Vector3:
	var ray:=camera.project_ray_normal(at/size*Vector2(viewport.size))
	return eye+ray*(-eye.y/minf(-.015,ray.y))

func _scale_at(foot:Vector3,cam:Transform3D=camera.transform) -> float:
	return (foot-cam.origin).dot(-cam.basis.z)*2.*tan(deg_to_rad(camera.fov*.5))/size.y

func station(id:int) -> Vector3:
	var unit:ArenaUnit=arena.cards[id]
	var rect:Rect2=arena._destination.get(id,unit.get_rect())
	return _world(rect.position+Vector2(rect.size.x*.5,rect.size.y))

func _add_figure(id:int) -> Figure:
	var root:=Figure.new()
	root.name="Seat_%d"%id
	viewport.add_child(root)
	figures[id]=root
	return root

func _sync_actor(id:int,unit:ArenaUnit,night:float,cam:Transform3D) -> void:
	var actor:=unit.actor
	var root:Figure=figures.get(id)
	var art:=actor.sheet if actor.sheet else actor._portrait
	actor.self_modulate.a=0. if art else 1.
	var striker:bool=finale!=null and finale.cue.actor==id
	var victim:bool=finale!=null and finale.cue.target==id
	if (not unit.visible and not victim) or (finale and not (striker or victim)) or unit.size.x<=1.:
		if root:root.hide()
		return
	if not root:root=_add_figure(id)
	root.show()
	var model:=root.model
	var foot:=_world(unit.position+Vector2(unit.size.x*.5,unit.size.y),cam.origin)
	var tint:=unit.modulate
	var opacity:=tint.a if not unit.player.is_alive or unit._faded else 1.
	var exposure:=clampf(minf(tint.a,tint.r),.3,1.)
	var lift_y:=0.
	if striker:foot=finale.cue.start
	if victim:
		var u:=clampf((finale.phase-.115)/.58,0.,1.)
		foot=finale.cue.end+finale.axis*finale.sign_x*finale.cue.target_size*.68*(1.-pow(1.-u,3.))
		lift_y=.22*sin(u*PI)*finale.cue.target_size
		opacity=1.-smoothstep(.38,.94,u)
		exposure=1.
	# 冲到对手身前再回位，点击区和环形座次始终按对局状态。
	var travel:=0.
	if striker and finale.phase>=0.:
		foot+=finale.cue.reach
	elif rush.has(id):
		var motion:Dictionary=rush[id]
		var t:float=clock-motion.start
		travel=Effects.approach_fraction(t)
		if t>.64:
			rush.erase(id)
		elif t>.166 and t<.47 and t>motion.next:
			motion.next=t+.057
			fx.afterimage(model,actor)
		foot+=motion.offset*travel
	var scale_unit:=_scale_at(foot,cam)
	var side:=minf(actor.size.x,actor.size.y)*scale_unit*unit.scale.x
	if finale:
		side=finale.cue.source_size if striker else finale.cue.target_size
		scale_unit=side/maxf(1.,actor.size.x)
	var dx:=actor.position.x*scale_unit
	var dy:=(actor.position.y-ArenaUnit.ACTOR_TOP)*scale_unit
	root.position=foot+cam.basis.x*dx
	root.contact.scale=Vector3.ONE*(side*.85)
	model.visible=art!=null
	if not art:return
	actor.sync_rig(model)
	var sign_x:=1.
	var phase:=elapsed+actor.idle_offset
	var pos:Vector3
	if actor.sheet:
		var pad:=actor.frame_offset()
		sign_x=-1. if actor.left else 1.
		if finale:sign_x=finale.sign_x if striker else -finale.sign_x
		var lift:=.17*sin(PI*travel)
		pos=cam.basis.y*(side*(.5-pad.y)+lift-dy)+cam.basis.x*side*pad.x*sign_x
		if id==action and not fx.shots.is_empty():
			var wrist:=actor.anchor("front_hand")
			var offset:=cam.basis.y*clampf(wrist.y,.33,.6)+cam.basis.x*(wrist.x+.113*sign_x)
			fx.grip(id,root.position+cam.basis.y*(lift-dy),offset*side,get_process_delta_time()*SettingsManager.anim_speed)
	else:
		# 仅有肖像的尖塔敌人保留原画，悬浮徽记也跟随动作、受光和投影。
		# 缩短带状态圆像的待机振幅，脚印与热区留在圆框下方的固定位置。
		var bob:=.8/maxf(actor.size.x,1.) if unit.visible_badges else .028
		var lift:=.54+bob*sin(phase*2.7)
		if actor.frame in [3,4,5]:lift+=.064
		if actor.frame in [6,7]:lift-=.07
		pos=cam.basis.y*(side*lift-dy)
		side*=.84 if actor.frame!=5 else .94
	model.transform=Transform3D(cam.basis.scaled(Vector3.ONE*side),pos+cam.basis.y*lift_y)
	root.update_art(actor,art,sign_x)
	var flash:=maxf(0.,actor.modulate.r-1.)*(.36 if victim else 1.)
	root.update_light(Vector4(opacity,exposure,night,flash),fx.focus.z if id==action else 0.,
		actor.identity=="mightgai_gate" or unit.player.burning,phase,not actor.sheet)

func reset() -> void:
	_lethal.clear()
	_rear_clearance=1. if arena.court.start_count>=7 else 0.
	if finale:finale.close()
	for figure in figures.values():figure.queue_free()
	figures.clear()
	rush.clear()
	action=-1
	kick=0.
	sky=""
	if fx:fx.reset()
	if garden:
		garden.domain=0.
		garden.seek=-1.
		garden.time_of_day=.06
		garden.eclipse=0.
		garden.eclipse_goal=0.
	_switch()

func _switch() -> void:
	var on:bool=enabled and not SettingsManager.reduced_fx and not arena.cards.is_empty()
	if on==active:return
	if on and not viewport:_build()
	active=on
	visible=on
	arena.court.visible=not on
	arena.lighting.visible=not on
	if viewport:viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for card:ArenaUnit in arena.cards.values():
		card.actor.material=null
		card.actor.self_modulate.a=0. if on and (card.actor.sheet or card.actor._portrait) else 1.
		if not card.actor.sheet and card.actor._portrait:card.queue_redraw()
	if not on and fx:
		_lethal.clear()
		if finale:finale.close()
		fx.reset()
		rush.clear()

func _process(dt:float) -> void:
	_switch()
	if not active or not is_visible_in_tree() or size.y<1:return
	_resize()
	var frame:=minf(.15,dt)
	elapsed+=frame
	var tick:=frame*SettingsManager.anim_speed
	if finale:
		finale.advance(tick)
		if not finale:return
		tick*=finale.weight
	clock+=tick
	kick=move_toward(kick,0.,tick*.48)
	tilt=lerpf(tilt,[0.,1.,-.74][view],1.-exp(-dt*5.))
	if finale:finale.place_camera(camera)
	else:_camera()
	if sky!=arena.court.scene_id:
		var initial:=sky.is_empty()
		sky=arena.court.scene_id
		if garden.temple:
			garden.eclipse_goal=1. if sky=="spire_eclipse" else 0.
			if initial:garden.eclipse=garden.eclipse_goal
		else:
			var phase:float={"sun_court":.06,"dusk_court":.25,"stellar_court":.5}.get(sky,.06)
			if initial:garden.time_of_day=phase
			else:garden.seek=phase+roundf(garden.time_of_day-phase)
	var night:=.72 if garden.temple else 1.-smoothstep(-.68,-.02,cos(garden.time_of_day*TAU))
	var cam:=camera.transform
	var lit:=false
	for id in figures.keys():
		if not arena.cards.has(id):
			figures[id].queue_free()
			figures.erase(id)
	for id in arena.cards:
		var unit:ArenaUnit=arena.cards[id]
		_sync_actor(id,unit,night,cam)
		if not finale and unit.visible and (unit.focus if not arena.skill else unit.valid and arena._target==id):
			focus_light.position=station(id)+Vector3.UP*1.17
			lit=true
	focus_light.light_energy=(.97+.24*sin(clock*5.)) if lit else 0.
	fx.advance(tick,camera,garden.wind)
	garden.advance(frame,fx.focus,fx.wave,fx.gust)

func approach(pid:int,dst:int,ratio:float) -> void:
	if not active or not arena.cards.has(dst):return
	var end:=station(dst)
	var delta:=end-station(pid)
	var gap:float=arena.cards[dst].size.x*_scale_at(end)*.66
	rush[pid]={"offset":delta.limit_length(clampf(delta.length()-gap,0.,delta.length()*ratio)),
		"start":clock,"next":.18}

func aim_cast(pid:int,dst:int,kind:String,tint:Color,delay:float,heavy:bool,primary:bool,skill_name:="",lethal:=false) -> void:
	if not active or not arena.cards.has(dst) or not arena.cards.has(pid):return
	var start:=station(pid)
	var end:=station(dst)
	var sign_x:=signf(camera.basis.x.dot(end-start))
	var h:float=arena.cards[pid].size.x*_scale_at(start)
	var a:=start+Vector3.UP*h*.49+camera.basis.x*sign_x*h*.38
	var target_scale:=_scale_at(end)
	var b:=end+Vector3.UP*float(arena.cards[dst].size.x)*target_scale*.43
	if primary:action=pid
	var reach:Vector3=rush[pid].offset if primary and rush.has(pid) else Vector3.ZERO
	fx.cast(a,b,end,kind,tint,delay,heavy,primary,reach,false,skill_name,pid)
	if lethal:
		_lethal[dst]={"actor":pid,"target":dst,"name":skill_name,"color":tint,"at":clock+delay,
			"start":start,"end":end,"reach":reach,"source_size":h,"round":GameManager._current_round_number,
			"target_size":float(arena.cards[dst].size.x)*target_scale,"out":false}

func confirm_elimination(id:int) -> void:
	if not _lethal.has(id):return
	var strike:Dictionary=_lethal[id]
	var actor:=GameManager.get_player(strike.actor)
	if not actor or strike.round!=GameManager._current_round_number:return
	# 只有最后一名对手的离场可以触发镜头，避免延迟伤害借用前一击。
	for survivor in GameManager.get_alive_players():
		if survivor!=actor and (not actor.team_id or survivor.team_id!=actor.team_id):return
	strike.out=true

func survived(id:int) -> void:
	_lethal.erase(id)

func finish(winner:int,team:int) -> Finale:
	if not active or finale or SettingsManager.reduced_fx or (winner<0 and team==0):return null
	var candidates:=_lethal.values()
	_lethal.clear()
	candidates.sort_custom(func(a,b):return a.at>b.at)
	for strike:Dictionary in candidates:
		if not strike.out or strike.round!=GameManager._current_round_number or clock-strike.at>.48:continue
		var actor:=GameManager.get_player(strike.actor)
		var victim:=GameManager.get_player(strike.target)
		if not actor or not victim or not actor.is_alive or victim.is_alive:continue
		if actor.team_id and actor.team_id==victim.team_id:continue
		if actor.player_id!=winner and (team==0 or actor.team_id!=team):continue
		if victim.last_hit_by_id>=0 and victim.last_hit_by_id!=actor.player_id:continue
		if not arena.cards.has(strike.actor) or not arena.cards.has(strike.target):continue
		if strike.start.is_equal_approx(strike.end):continue
		if not fx.confirm_finish(strike.end,strike.at-clock):continue
		finale=Finale.new()
		finale.start(self,strike)
		break
	return finale

func cancel_actions() -> void:
	_lethal.clear()
	rush.clear()
	if fx:fx.reset()
	if finale:finale.close()

func pulse(id:int,kind:String,tint:Color,strong:=false) -> void:
	if not active or not arena.cards.has(id):return
	if kind in ["blink","clone"] and figures.has(id):
		fx.afterimage(figures[id].get_child(0),arena.cards[id].actor)
	fx.burst(station(id),kind,tint,strong)
	if strong:kick=.067
