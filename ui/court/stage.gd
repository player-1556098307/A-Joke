## 透视场景只负责表现。以现有座位的脚点反投影到石板，保留原输入热区与环形距离。
extends TextureRect

const Garden=preload("res://ui/court/garden.gd")
const Effects=preload("res://ui/court/impact.gd")
const Figure=preload("res://ui/court/figure.gd")
const Finale=preload("res://ui/court/finale.gd")
const Framing=preload("res://ui/court/framing.gd")
var framing:=Framing.new()
var _lens:=ShaderMaterial.new()
var _wide:=Transform3D.IDENTITY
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
	camera.fov=Framing.BASE_FOV
	_lens.shader=preload("res://ui/court/lens.gdshader")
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
	range_scale*=lerpf(1.,.90+.10*tilt-.07*absf(tilt),_rear_clearance)
	var origin:=Vector3(0,.47,-.04)
	var boom:=Vector3(0,5.36,11.42)*range_scale
	var yaw:=.105*tilt+.015*sin(elapsed*.19)
	camera.position=origin+boom.rotated(Vector3.RIGHT,-.088*tilt).rotated(Vector3.UP,yaw)
	camera.look_at(origin)
	_wide=camera.transform
	camera.fov=Framing.BASE_FOV
	camera.h_offset=0.
	camera.v_offset=0.

# 反投影始终使用常规机位。镜头推近后发出的连段仍落在同一个世界坐标。
func _world(at:Vector2) -> Vector3:
	var ndc:=(at/size*2.-Vector2.ONE)*tan(deg_to_rad(Framing.BASE_FOV*.5))
	var ray:=_wide.basis*Vector3(ndc.x*Vector2(viewport.size).aspect(),-ndc.y,-1.)
	return _wide.origin+ray*(-_wide.origin.y/minf(-.015,ray.y))

func _scale_at(foot:Vector3) -> float:
	return (foot-_wide.origin).dot(-_wide.basis.z)*2.*tan(deg_to_rad(Framing.BASE_FOV*.5))/size.y

func screen_point(at:Vector3) -> Vector2:
	return camera.unproject_position(at)*size/Vector2(viewport.size)

func _refresh_tags() -> void:
	for unit:ArenaUnit in arena.cards.values():
		unit.badge_canvas.self_modulate.a=0. if framing.isolated else 1.
		unit.queue_redraw()
	arena.notice.queue_redraw()

func _clear_camera() -> void:
	var framed:=framing.isolated
	framing.reset()
	material=null
	if camera:
		camera.transform=_wide
		camera.h_offset=0.
		camera.v_offset=0.
		camera.fov=Framing.BASE_FOV
	if framed:_refresh_tags()

func _light_and_lens() -> void:
	var point:=fx.lantern.position
	var hue:=fx.lantern.light_color
	var strength:=minf(1.,fx.lamp_strength*.54)
	garden.update_source(point,hue,strength,framing.exposure)
	var reach:=maxf(1.6,fx.light_span*3.6)
	for root:Figure in figures.values():
		if not root.visible:continue
		var ray:=point-root.model.global_position
		var brightness:=strength*(1.-smoothstep(.12,1.,ray.length()/reach))
		root.update_source(ray*camera.basis,hue,brightness)
	if finale or (strength<=0. and framing.exposure<=0.):
		if material:material=null
		return
	if not material:material=_lens
	var p:=screen_point(point)/size
	var projection:=maxf(.1,(point-camera.position).dot(-camera.basis.z))*2.*tan(deg_to_rad(camera.fov*.5))
	var span:=fx.light_span*lerpf(.62,1.72,smoothstep(-.06,.22,fx.light_age))/projection
	var bend:=0.
	match fx.light_kind:
		"ember","comet":bend=1.
		"vortex","pressure","pinwheel":bend=2.
		"phase","blink","seal","nova":bend=3.
	var kick:=minf(1.,framing.strength*11.)
	_lens.set_shader_parameter("source",Vector4(p.x,p.y,span,strength))
	_lens.set_shader_parameter("tint",hue)
	_lens.set_shader_parameter("aspect",size.aspect())
	_lens.set_shader_parameter("beat",Vector4(framing.exposure,fx.light_age,kick,bend))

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
	var mark:bool=not finale and not framing.isolated and not rush.has(id) and not arena.portrait_visible
	root.mark(unit.marker() if mark else 0.,unit.visible_badges>0)
	var model:=root.model
	var foot:=_world(unit.position+Vector2(unit.size.x*.5,unit.size.y))
	var tint:=unit.modulate
	var opacity:=tint.a if not unit.player.is_alive or unit._faded else 1.
	var exposure:=clampf(minf(tint.a,tint.r),.3,1.)
	if framing.isolated and id!=framing.cue.actor and id!=framing.cue.target:
		exposure*=1.-framing.weight*.61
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
	var hop:=0.
	if striker and finale.phase>=0.:
		foot+=finale.cue.reach
	elif rush.has(id):
		var motion:Dictionary=rush[id]
		var t:float=clock-motion.start
		var beat:float=t-motion.contact
		travel=Effects.approach_fraction(t-clampf(beat,0.,motion.pause),motion.contact)
		if beat>motion.pause:
			hop=(.105 if actor.frame==4 else .034)*sin(PI*travel)
		elif actor.frame==4 or actor.cel==1:
			hop=.067*sin(PI*travel)
		if beat>.26+motion.pause:
			rush.erase(id)
		elif beat>-.193 and beat<-.02 and beat>motion.next and motion.offset.length()>.8:
			motion.next=beat+.061
			fx.afterimage(model,actor)
		foot+=motion.offset*travel
	var scale_unit:=_scale_at(foot)
	var side:=minf(actor.size.x,actor.size.y)*scale_unit*unit.scale.x
	if finale:
		var emphasis:float=1. if finale.phase>=0. else travel
		side=lerpf(finale.cue.source_size,finale.cue.strike_size,emphasis) if striker else finale.cue.target_size
		scale_unit=side/maxf(1.,actor.size.x)
	var dx:=actor.position.x*scale_unit
	var dy:=(actor.position.y-ArenaUnit.ACTOR_TOP)*scale_unit
	root.position=foot+cam.basis.x*dx
	# 屏幕向下的受力沿地面移向镜头，不能把脚推进石板。
	if dy>0.:
		root.position+=cam.basis.z.slide(Vector3.UP).normalized()*dy
		dy=0.
	if not finale and not is_zero_approx(dx):
		var margin:=maxf(7.64,absf(foot.x))
		root.position.x=clampf(root.position.x,-margin,margin)
	root.contact.scale=Vector3.ONE*(side*.85)
	model.visible=art!=null
	if not art:return
	actor.sync_rig(model)
	var sign_x:=1.
	var phase:=elapsed+actor.idle_offset
	var pos:Vector3
	var emit_item:bool=actor.weapon!=null and (actor._art_id=="ruined_king" or not rush.has(id))
	if actor.sheet:
		var pad:=actor.frame_offset()
		sign_x=-1. if actor.left else 1.
		if finale:sign_x=finale.sign_x if striker else -finale.sign_x
		actor._rig.deflect(foot,cam.basis.x*sign_x,fx.gust if id!=action else Vector3.ZERO)
		# hero 的 UV 每端收进 0.5%，将原图鞋底和同一帧掌点一起抬回地面。
		var lift:=side*(hop+(.5-pad.y)*(1./.99-1.))
		pos=cam.basis.y*(side*(.5-pad.y)+lift-dy)+cam.basis.x*side*pad.x*sign_x
		if id==action and not emit_item and not fx.shots.is_empty():
			var wrist:=actor.anchor("front_hand")
			if actor._art_id=="shisui" and actor._move=="attack" and actor.cel==2:
				wrist+=Vector2(.051*sign_x,.152) # 上挑普攻的着力处在握点前上方的刃口。
			# 专属近身格已标记掌缘、靴底或盾面，不再向前延长一拳。
			var edge:=.0 if actor.cel==2 and rush.has(id) else .058
			var offset:=cam.basis.y*wrist.y+cam.basis.x*(wrist.x+edge*sign_x)
			fx.grip(id,root.position+cam.basis.y*(lift-dy),offset*side)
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
	if striker and finale.phase<=.29:
		var head:=actor.anchor("head")
		var offset:=cam.basis.x*head.x*sign_x*(-1. if actor.left else 1.)+cam.basis.y*head.y
		finale.face_focus(root.position+offset*side,side)
	if id==action and emit_item and not fx.shots.is_empty():
		# 杖尖积蓄，离手前沿前臂转入张开的掌心，避免弹道反穿施法者的脸。
		var held:Dictionary=SkyActor.Item.DATA[actor._art_id]
		var blade:=actor._art_id=="ruined_king"
		var origin:Vector3=root.item.global_position+root.item.global_basis.y*held.emit*held.height
		if not blade:
			var palm:=actor.anchor("front_hand")
			var hand:=root.position+(cam.basis.y*palm.y+cam.basis.x*(palm.x+.058*sign_x))*side
			var charge:=smoothstep(43.,187.,actor._time)
			origin=origin.lerp(hand,charge)-cam.basis.y*side*.19*sin(PI*charge)
		fx.grip(id,origin,Vector3.ZERO,blade)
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
	_clear_camera()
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
		card.queue_redraw()
	if not on and fx:
		_lethal.clear()
		if finale:finale.close()
		_clear_camera()
		fx.reset()
		rush.clear()

func _process(dt:float) -> void:
	_switch()
	if not active or not is_visible_in_tree() or size.y<1:return
	_resize()
	var frame:=minf(.15,dt)
	elapsed+=frame
	var tick:=dt*SettingsManager.anim_speed
	if finale:
		finale.advance(tick)
		if not finale:return
		tick*=finale.weight
	clock+=tick
	tilt=lerpf(tilt,[0.,1.,-.74][view],1.-exp(-dt*5.))
	if finale:finale.place_camera(camera)
	else:
		_camera()
		var close:=framing.isolated
		framing.apply(camera,_wide,clock,tick)
		if framing.isolated!=close:_refresh_tags()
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
	# 保留镜头倾斜。朝向镜头的骨架自身始终踩在水平面上。
	if not is_zero_approx(cam.basis.x.y):cam.basis=Basis.looking_at(-cam.basis.z,Vector3.UP)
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
	fx.wind.solver.set_shader_parameter("viewer",camera.position)
	fx.advance(tick,camera,garden.wind)
	garden.advance(frame,fx.focus,fx.wave,fx.gust)
	_light_and_lens()

func approach(pid:int,dst:int,ratio:float,contact:=ArenaFX.IMPACT,pause:=0.,blocked:=false) -> void:
	if not active or not arena.cards.has(dst):return
	var end:=station(dst)
	var start:=station(pid)
	var unit:ArenaUnit=arena.cards[pid]
	var forward:=_wide.basis.x*(-1. if unit.actor.left else 1.)
	var gap:float=(unit.size.x*.48+arena.cards[dst].size.x*(.40 if blocked else .18))*_scale_at(end)
	if unit.actor._art_id=="ruined_king":gap+=unit.size.x*.44*_scale_at(end)
	var reach:=end-forward*gap-start
	reach+=_wide.basis.z.slide(Vector3.UP)*gap*.137
	# 只限制沿水平线的越位。同列必须完整走过纵深，落在同一排。
	var length:=(end-start).dot(forward)
	if length>gap:reach-=forward*maxf(0.,length*(1.-ratio)-gap)
	rush[pid]={"offset":reach,
		"start":clock,"next":-.20,"contact":contact,"pause":pause}

func aim_cast(pid:int,dst:int,kind:String,tint:Color,delay:float,heavy:bool,primary:bool,skill_name:="",lethal:=false,rank:=2,group:=false) -> void:
	if not active or not arena.cards.has(dst) or not arena.cards.has(pid):return
	var start:=station(pid)
	var end:=station(dst)
	var sign_x:=-1. if _wide.basis.x.dot(end-start)<0. else 1.
	var h:float=arena.cards[pid].size.x*_scale_at(start)
	var a:=start+Vector3.UP*h*.49+_wide.basis.x*sign_x*h*.38
	var target_scale:=_scale_at(end)
	var b:=end+Vector3.UP*float(arena.cards[dst].size.x)*target_scale*.43
	if primary:action=pid
	var reach:Vector3=rush[pid].offset if rush.has(pid) and (primary or skill_name=="破败王者之刃") else Vector3.ZERO
	if reach!=Vector3.ZERO:
		sign_x=-1. if arena.cards[pid].actor.left else 1.
		a=start+Vector3.UP*h*.49+_wide.basis.x*sign_x*h*.38
	if pid!=dst:fx.cast(a,b,end,kind,tint,delay,heavy,primary,reach,false,skill_name,pid,arena.cards[pid].actor._art_id)
	var vertical:=reach!=Vector3.ZERO and absf(reach.dot(_wide.basis.z))>h*.82
	# 大剑抬过名牌再从战报处收回，双人场也要为整段剑路留出画面。
	var long_blade:bool=arena.seats.size()==2 and reach!=Vector3.ZERO and arena.cards[pid].actor._art_id=="ruined_king"
	var directed:=primary and (rank>=3 or vertical or long_blade)
	if lethal or directed:
		var cue:={"actor":pid,"target":dst,"name":skill_name,"color":tint,"at":clock+delay,
			"start":start,"end":end,"reach":reach,"source_size":h,"round":GameManager._current_round_number,
			"strike_size":arena.cards[pid].size.x*_scale_at(start+reach),
			"target_size":float(arena.cards[dst].size.x)*target_scale,"out":false,"delay":delay,
			"tier":rank,"kind":kind,"sign_x":sign_x,"group":group,
			"pause":rush[pid].pause if reach!=Vector3.ZERO else 0.}
		if lethal:_lethal[dst]=cue
		if directed and not finale:
			framing.cue=cue
			_refresh_tags()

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
		_clear_camera()
		finale=Finale.new()
		finale.start(self,strike)
		break
	return finale

func cancel_actions() -> void:
	_lethal.clear()
	rush.clear()
	_clear_camera()
	if fx:fx.reset()
	if finale:finale.close()

func pulse(id:int,kind:String,tint:Color,strong:=false,key:="") -> void:
	if not active or not arena.cards.has(id):return
	if kind in ["blink","clone"] and figures.has(id):
		fx.afterimage(figures[id].model,arena.cards[id].actor,kind=="clone" and key in ["影分身","分身"])
	var at:Vector3=figures[id].position if rush.has(id) and figures.has(id) else station(id)
	var axis:=Vector3.LEFT if kind=="seal" and arena.cards[id].actor.left else Vector3.RIGHT
	fx.burst(at,kind,tint,strong,false,key,axis)
	if strong:framing.hit(Vector2.UP,.067)
