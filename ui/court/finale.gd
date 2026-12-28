## 仅在判胜后运行。读取原战场的视口、人物和弹道，局部变速只影响演出。
extends Control

signal completed
const S=preload("res://ui/sky_theme.gd")
const Print=preload("res://ui/battle_print.gd")
const INK:=Color("#0c122b")
const GOLD:=Color("#ffd170")
const PAPER:=Color("#fff6da")
const END:=2.04
var stage
var cue:Dictionary
var phase:=0.
var sign_x:=1.
var axis:Vector3
var weight:=1.
var caption:=""
var accent:Color
var _grade:=ShaderMaterial.new()
var _wide:Transform3D
var _struck:=false
var _salute:=false
var _remote:=false
var _long_blade:=false

func start(source,blow:Dictionary) -> void:
	stage=source
	cue=blow
	phase=stage.clock-cue.at
	_wide=stage.camera.transform
	var span:Vector3=cue.end-cue.start-cue.reach
	sign_x=cue.sign_x
	_remote=cue.reach==Vector3.ZERO and span.length()>minf(cue.source_size,cue.target_size)*3.1
	axis=_wide.basis.x if _remote else span.normalized()*sign_x
	var unit:ArenaUnit=stage.arena.cards[cue.actor]
	_long_blade=unit.actor._art_id=="ruined_king"
	# 判胜后才预读这一位的胜姿页，利用命中至切镜之间的时间解码。
	if unit.actor._art_id in SkyActor.KeyArt.VICTORS:
		var page:Array=SkyActor.KeyArt.VICTORS[unit.actor._art_id]
		stage.arena.reserve_art(SkyActor.KeyArt.PATH+page[0]+".png")
	caption=CharacterRegistry.short_name(unit.player.character)+"   /   "+str(SkillArt.LABELS.get(cue.name,cue.name))
	accent=cue.color
	name="FinalStrike"
	z_index=80
	mouse_filter=MOUSE_FILTER_STOP
	stage.arena.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# 重用三维视口，近景不含交互层，结算前不重新实例化场地。
	var surface:=TextureRect.new()
	surface.texture=stage.texture
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.mouse_filter=MOUSE_FILTER_IGNORE
	surface.show_behind_parent=true
	_grade.shader=preload("res://ui/court/finale.gdshader")
	_grade.set_shader_parameter("accent",accent)
	_grade.set_shader_parameter("sign_x",sign_x)
	surface.material=_grade
	add_child(surface)
	surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# 限定技与判胜可能在同一帧，保留本次出招的原画特写。
	var cut:SkillCutin=stage.arena._cutin
	if is_instance_valid(cut) and is_instance_valid(cut._portrait) and cue.tier==4:
		cut._portrait.reparent(self,false)
		cut._portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	advance(0.)

func close() -> void:
	if not stage:return
	if _salute and stage.arena.cards.has(cue.actor):
		stage.arena.cards[cue.actor].actor.victory(false)
	stage.finale=null
	stage._clear_camera()
	stage=null
	hide()
	queue_free()
	completed.emit()

func _input(event:InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():return
	if event is InputEventMouseButton or event is InputEventScreenTouch or event.is_action("ui_accept") or event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func advance(dt:float) -> void:
	phase+=dt
	if phase>=END or SettingsManager.reduced_fx:
		close()
		return
	if phase>=0. and not _struck:
		_struck=true
		var unit:ArenaUnit=stage.arena.cards[cue.actor]
		unit.actor.play("finish",SettingsManager.anim_speed*.72,sign_x)
	if phase>=.38 and not _salute:
		_salute=true
		stage.arena.cards[cue.actor].actor.victory(true)
	# 留住接触瞬间的碎屑、光源和姿势，不修改 Engine.time_scale 或倒计时。
	weight=1.-.92*smoothstep(.01,.06,phase)*(1.-smoothstep(.20,.35,phase))
	weight+=1.42*smoothstep(.32,.44,phase)*(1.-smoothstep(.59,.81,phase))
	queue_redraw()

func place_camera(cam:Camera3D) -> void:
	var approach:=smoothstep(-.155 if _remote or cue.reach!=Vector3.ZERO else -.25,.012,phase)
	cam.transform=_wide
	cam.fov=stage.Framing.BASE_FOV
	if cue.tier>=3 and phase<.012:
		stage.framing.cue=cue
		stage.framing.apply(cam,_wide,cue.at+phase,0.)
	elif stage.framing.cue:stage.framing.reset()
	var victory:=smoothstep(.31,.405,phase)
	var direction:=axis.cross(Vector3.UP)
	var orbit:=clampf(atan2(direction.x,direction.z),-.27,.27)+sign_x*(.14+.13*sin(phase*3.))
	var back:=Vector3.BACK.rotated(Vector3.UP,orbit)
	var height:float=cue.strike_size
	var impact:Vector3=cue.end+Vector3.UP*cue.target_size*.43
	var hero:Vector3=cue.start+cue.reach
	if _remote:
		var x:=lerpf(cue.end.x,hero.x,victory)
		back=Vector3.BACK.rotated(Vector3.UP,clampf(-x*.073,-.42,.42))
	var aim:=impact.lerp(hero+Vector3.UP*height*.52,.42)
	# 远程命中优先跟到目标。墨刷掠过时切回进攻者肩侧。
	aim=impact+(aim-impact).limit_length(height*.86)
	var close_up:=hero+Vector3.UP*height*.48+Vector3.UP.cross(back)*height*(.56 if _long_blade else .66)*sign_x
	var center:=aim.lerp(close_up,victory)
	var distance:=maxf(height,cue.target_size)*(2.54-.24*approach)
	if _remote:
		# 跨越全场的远射先给落点近景。若按双方总间距后退，机位会穿进场边树冠。
		center=(impact-Vector3.UP.cross(back)*cue.target_size*.21*sign_x).lerp(close_up,victory)
		distance=cue.target_size*(2.67-.26*approach)
	else:distance=maxf(distance,(impact.distance_to(hero)+height)*1.48/maxf(1.,size.aspect()))
	# 下一镜将手中长剑和落点一起收进安全区，窄屏保持同样的横向留白。
	var settle:=2.07+.16*smoothstep(.4,1.22,phase)
	if _long_blade:settle=(settle+.39)*maxf(1.,1.77/size.aspect())
	distance=lerpf(distance,height*settle,victory)
	var eye:=center+(back+Vector3.UP*(.24-.13*victory)).normalized()*distance
	var shot:=Transform3D(Basis.IDENTITY,eye).looking_at(center)
	shot.basis*=Basis(Vector3.BACK,sign_x*.044*(1.-victory))
	cam.transform=cam.transform.interpolate_with(shot,approach)
	cam.fov=lerpf(cam.fov,41.+3.*smoothstep(.025,.31,phase)-2.*victory,approach)
	cam.h_offset=sin(phase*129.)*.035*maxf(0.,1.-weight)
	cam.v_offset=cos(phase*98.)*.029*maxf(0.,1.-weight)
	var p:=cam.unproject_position(impact)/Vector2(stage.viewport.size)
	_grade.set_shader_parameter("contact",p.clamp(Vector2.ZERO,Vector2.ONE))
	_grade.set_shader_parameter("aspect",size.aspect())
	_grade.set_shader_parameter("phase",phase)

# 远射时脸部离命中中心最远。按本帧骨骼位置保护眉眼，留出周围的放射速度线。
func face_focus(center:Vector3,span:float) -> void:
	var cam:Camera3D=stage.camera
	var uv:=cam.unproject_position(center)/Vector2(stage.viewport.size)
	var extent:=span/(maxf(.1,(cam.position-center).dot(cam.basis.z))*2.*tan(deg_to_rad(cam.fov*.5)))
	_grade.set_shader_parameter("face",Vector3(uv.x,uv.y,extent))

func _draw() -> void:
	if phase<.32:return
	var t:=smoothstep(.34,.56,phase)
	var fade:=1.-smoothstep(1.65,END,phase)
	var safe:=S.safe_area(size)
	var s:=minf(safe.size.x/960.,safe.size.y/540.)
	var anchor:=safe.get_center()+Vector2(safe.size.x*(.198+.125*(1.-t))*sign_x,4*s)
	draw_set_transform(anchor,-.086,Vector2.ONE*s)
	for i in 12:
		var x:float=-227.+sin(i*17.)*42.
		var y:=float(i*12-64)
		var r:=Rect2(x,y,425.-sin(21.*i)*36.,10.+absf(sin(i))*8.)
		draw_colored_polygon(Print.slant(r,24.),Color(INK,t*fade*.89))
	var ribbon:=Rect2(-177,-100,350,32)
	draw_colored_polygon(Print.slant(ribbon,9),Color(accent,fade*t))
	Print.label(self,caption,ribbon.grow_individual(-10,0,-10,0),18,Color(INK,fade*t),900)
	var font:=S.font(900,true)
	for i in 4:
		var u:=smoothstep(.35+i*.037,.51+i*.037,phase)
		if u<=0.:continue
		var ink:=GOLD if i<2 else PAPER
		var letter:="终结一击"[i]
		var pos:=Vector2(-201+99*i,41+7*sin(i*4.)-36*(1.-u))
		draw_string_outline(font,pos+Vector2(-4,6),letter,HORIZONTAL_ALIGNMENT_LEFT,-1,102,11,Color(INK,u*fade))
		draw_string(font,pos+Vector2(-3,4),letter,HORIZONTAL_ALIGNMENT_LEFT,-1,102,Color(accent,u*fade))
		draw_string(font,pos,letter,HORIZONTAL_ALIGNMENT_LEFT,-1,102,Color(ink,u*fade))
	var length:=422.*smoothstep(.39,.72,phase)
	if length>15.:
		draw_colored_polygon(Print.slant(Rect2(-211,71,length,4),11),Color(GOLD,fade))
	draw_set_transform(Vector2.ZERO)
	Print.label(self,"轻触跳过",Rect2(safe.end-Vector2(118,38),Vector2(100,22)),13,Color(PAPER,fade*.84))
