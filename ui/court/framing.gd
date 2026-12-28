## 同一机位的战术投影与演出分开求值。取景不移动席位，也不参与输入或胜负判断。
extends RefCounted

const BASE_FOV:=43.
const Effects=preload("res://ui/court/impact.gd")
var cue:={}
var weight:=0.
var exposure:=0.
var isolated:=false
var strength:=0.
var axis:=Vector2.ZERO
var elapsed:=0.

func reset() -> void:
	cue={}
	weight=0.
	exposure=0.
	isolated=false
	strength=0.

func hit(direction:Vector2,force:float) -> void:
	axis=direction.normalized()
	strength=force
	elapsed=0.

func apply(cam:Camera3D,wide:Transform3D,clock:float,tick:float) -> void:
	weight=0.
	exposure=0.
	isolated=false
	if cue:
		var t:float=clock-cue.at
		var final:bool=cue.tier==4
		var leave:=1.30 if final else .64
		if t>=leave:
			cue={}
		else:
			var rise:=smoothstep(0.,.37 if final else .21,t+cue.delay)
			var release:=1.-smoothstep(.27 if final else .10,leave,t)
			exposure=rise*release*(1. if final else .68)
			# 群攻和跨排远射要同时看得见两端。纵向突进退场时在回跳落地前拉远。
			var span:Vector3=cue.end-cue.start
			var unit:float=minf(cue.source_size,cue.target_size)
			var deep:=absf(span.dot(wide.basis.z))>unit*1.24
			var long:=span.length()>unit*3.6
			if cue.group or (cue.reach==Vector3.ZERO and (deep or long)):
				release=1.-smoothstep(-.229,-.046,t)
			elif deep or long:release=1.-smoothstep(.015,.236,t-cue.pause)
			elif final:release=1.-smoothstep(.18,.98,t)
			weight=rise*release
			if cue.tier<3:weight*=.34
			# 名牌在后排返程时仍停在安全区，待脚步落回原席再复位。
			var returning:bool=cue.reach!=Vector3.ZERO and (deep or long) and t>=0. and t<cue.pause+.256
			isolated=weight>.04 or returning
			if weight>.0:_track(cam,wide,t,final)
	if strength<=0.:return
	# 首帧随力方向移动，随后阻尼回正。偏移以世界单位表示，避免近景剧烈抖动。
	var p:=elapsed
	elapsed+=tick
	var scale:=strength*exp(-p*18.)
	var impulse:=(axis*cos(p*73.)+axis.orthogonal()*sin(p*117.)*.34)*scale
	cam.h_offset+=impulse.x
	cam.v_offset-=impulse.y
	if elapsed>.24:strength=0.

func _track(cam:Camera3D,wide:Transform3D,t:float,final:bool) -> void:
	var forward:float=cue.sign_x
	var melee:bool=cue.reach!=Vector3.ZERO
	var power:bool=cue.kind in ["pressure","comet","bloom","strike"]
	var rise:bool=cue.kind in ["nova","bloom","shield","heal","arsenal"]
	var launch:=smoothstep(-.227,-.017,t)
	var recoil:=smoothstep(.022,.165,t)
	var recover:=smoothstep(.12,.47,t)
	var open:=smoothstep(-.82,-.235,t)
	var h:float=cue.source_size
	var goal:float=cue.target_size
	var depth_run:=0.
	var follow:float=launch*(.73 if melee else .55)
	var from:Vector3=cue.start+Vector3.UP*h*.49
	var to:Vector3=cue.end+Vector3.UP*goal*.46
	var aim:=from.lerp(to,follow)
	var unit:=lerpf(h,goal,follow)
	var side:=wide.basis.x*forward
	aim+=side*unit*lerpf(.35,-.10,launch)
	if melee:
		# 跟随实际蹬地和收势，角色在前后排之间突进时不会穿出近裁面。
		var motion_time:float=t+cue.delay-clampf(t,0.,cue.pause)
		var stride:=Effects.approach_fraction(motion_time,cue.delay)
		var contact:Vector3=cue.start+cue.reach
		var foot:Vector3=cue.start.lerp(contact,stride)
		unit=lerpf(h,goal,stride)
		var lead:=side*unit*.35+Vector3.UP*unit*.446
		var pair:Vector3=(contact+cue.end)*.5+Vector3.UP*unit*.449
		aim=(foot+lead).lerp(pair,stride*launch)
		# 纵向冲刺时提前看向远处落点会把近处的手压到操作栏下。
		var depth_axis:=wide.basis.z.slide(Vector3.UP).normalized()
		depth_run=smoothstep(.85,2.05,absf(cue.reach.dot(depth_axis))/h)
		aim+=depth_axis*depth_axis.dot(foot-contact)*stride*launch*depth_run
		aim=aim.lerp((from+to)*.5,recover*(1.-stride)*.66)
	var back:=wide.basis.z
	var swing:=lerpf(-.13,.085,launch)+recover*.045
	back=Vector3(back.x,0.,back.z).normalized().rotated(Vector3.UP,swing*forward)
	# 靠近后排边角时从庭院内侧取景，避开旗杆、石灯和枫树。
	var inset:=smoothstep(4.9,7.1,absf(aim.x))*(1.-smoothstep(-3.3,-.6,aim.z))
	back=back.rotated(Vector3.UP,-signf(aim.x)*.38*inset)
	var pitch:=.135 if power else (.42 if rise else .21)
	back.y=lerpf(pitch,.29 if melee else .37,launch)+recoil*.035
	var width:=lerpf(2.00-.27*open,1.87 if melee else 2.04,launch)+recoil*.27
	if melee:width+=recover*.65+.24*depth_run*(1.-launch*.5)
	elif cue.actor!=cue.target:
		# 远程释放后把两端纳入同一画面，留出射线长度与手臂的余量。
		var aspect:=cam.get_viewport().get_visible_rect().size.aspect()
		var span:=absf((to-from).dot(side))/unit
		var depth:=absf((to-from).dot(back))/unit
		var cover:=maxf((span+1.30)/aspect,1.86+depth*.45)
		width=maxf(width,lerpf(1.7,cover,launch))
	var lens:=lerpf(32. if final else 37.,42. if power else 38.,launch)
	var eye:=aim+back.normalized()*unit*width/(2.*tan(deg_to_rad(lens*.5)))
	var shot:=Transform3D(Basis.IDENTITY,eye).looking_at(aim)
	var drift:=forward*lerpf(-.038 if rise else .048,-.057 if melee else .032,launch)*(1.-recoil*.84)
	shot.basis*=Basis(Vector3.BACK,drift)
	cam.transform=wide.interpolate_with(shot,weight)
	cam.fov=lerpf(BASE_FOV,lens,weight)
