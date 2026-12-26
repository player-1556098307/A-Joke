## 图集按注册表 ID 选取。职业只决定特效色，缺图时直接显示该角色的头像。
class_name SkyActor
extends Control

const ART := "res://assets/sky/heroes/"
const TOWER_CAST := {"训练兵":"courier","铁盾兵":"warden","克罗狄亚":"bloom","爆破手":"sunrunner","影刃":"shade","异种":"seer"}
const Rig = preload("res://ui/actor_rig.gd")
const Motion = preload("res://ui/actor_motion.gd")
const MOTION := Motion.TRACKS
static var MOVES := Motion.frames()

# 图集名对应八帧鞋底横偏、脚底留白和可选的眨眼横偏，按 444 像素参考画格标定。
const ALIGNMENT := {
	"caster": [[-3,2,-3,18,0,28,3,24], [12,12,12,12,16,14,14,17], 27],
	"edohashirama": [[-17,-10,-17,-2,0,25,-14,-6], [8,10,8,10,4,3,4,1], 26],
	"emiya": [[-5,-15,-5,46,0,20,-33,28], [5,5,5,5,9,11,10,13], 4],
	"big_herta": [[-7,-9,-7,-3,0,13,-2,4], [14,12,14,14,11,15,15,8]],
	"oberon": [[-5,-3,-5,6,0,-8,-5,30], [10,10,10,10,14,14,14,15], 14],
	"hashirama": [[-12,-13,-12,9,0,29,-15,18], [7,8,7,8,15,15,15,14], 17],
	"herta": [[-14,-7,-14,10,0,28,-6,10], [14,13,14,14,16,16,15,13], 28],
	"izuna": [[-8,-8,-8,0,0,30,-32,23], [4,3,4,3,5,5,3,1], 9],
	"mightgai": [[-8,-16,-8,21,0,25,-36,23], [10,8,10,8,10,9,9,14], 24],
	"mightgai_gate": [[-6,-23,-6,23,0,28,-34,26], [7,7,7,7,8,7,7,9], 10],
	"minato": [[-19,-20,-19,36,0,18,-36,19], [4,4,4,4,13,10,8,9], 12],
	"naruto": [[-10,-8,-10,21,0,36,-23,21], [9,9,9,9,11,10,10,10], 32],
	"naruto_fy": [[1,-19,1,6,0,32,-26,24], [4,3,4,3,12,6,4,2]],
	"sakura": [[-5,-14,-5,16,0,27,-27,33], [4,3,4,2,10,8,7,7]],
	"sakura_fy": [[-5,-13,-5,7,0,22,-27,37], [1,1,1,1,6,6,6,4], 8],
	"sasuke": [[-13,-20,-13,19,0,26,-34,29], [5,5,5,5,9,9,8,9], 36],
	"sasuke2": [[-11,-17,-11,6,0,26,-23,19], [6,7,6,6,9,9,8,7], 14],
	"shisui": [[-17,-21,-17,17,0,23,-34,26], [6,6,6,6,8,9,7,6], 39],
	"shisui_new": [[2,-20,2,13,0,22,-38,29], [2,2,2,2,9,6,6,3], 7],
	"xiye": [[-10,-6,-10,25,0,22,9,27], [9,9,9,9,19,18,18,17], 28],
	"bloom": [[-4,-17,-4,-14,0,21,15,18], [15,15,15,15,27,22,21,20], -4],
	"courier": [[-6,-23,-6,-9,0,26,5,10], [17,17,17,17,29,20,20,19], -1],
	"seer": [[-2,-16,-2,-9,0,33,27,10], [15,15,15,15,22,16,16,15], -2],
	"shade": [[-6,-23,-6,-8,0,23,6,12], [14,14,14,14,25,17,17,16], -5],
	"sunrunner": [[-5,-24,-5,-14,0,28,4,11], [13,13,13,13,26,19,19,18], -1],
	"warden": [[-8,-24,-8,-15,0,37,31,13], [14,14,14,14,17,17,16,15], 13],
}
const ROLES := {"战士":"courier","刺客":"shade","射手":"sunrunner","法师":"seer","坦克":"warden","辅助":"bloom","神":"warden"}
const ACCENTS := {"courier":Color("#68e5e0"), "warden":Color("#aad974"), "shade":Color("#f9a4c3"),
		"seer":Color("#c4a5ff"), "sunrunner":Color("#ff9872"), "bloom":Color("#ffe591")}
var role := "courier"
var identity := ""
var sheet: Texture2D
var _portrait: Texture2D
var _source: CharacterData
var _transformed := false
# 减员重排可能在出手同帧发生。站位只写入待机方向，收势后再切回。
var _move_direction := 0.0
var left := false:
	get: return _move_direction<0. if _move_direction!=0. else left
var frame := 0
var _move := ""
var _time := 0.0
var _idle := 0.0
var idle_offset := 0.0
var _down := false
var _rig: Rig
var _art_id := ""
var _offsets:=PackedVector2Array()
var _blink_shift:=0.
var _knot := 0
var _rate := 1.
var _pose:=PackedFloat32Array([0.,0.,0.,0.,0.,0.,0.])
var _entry:=PackedFloat32Array()
var _blink := Vector2.ZERO
var _idle_step := -1
var _step := Vector2.ZERO
# 画格切换前后各走半步，消化原画由直立转弓步时肩高、步幅的跳变。
const STANCE:=[Vector2.ZERO,Vector2(0,.006),Vector2.ZERO,Vector2(.073,-.065),
	Vector2(.073,-.048),Vector2(.091,-.042),Vector2(-.021,-.019),Vector2(.044,-.11)]
const HEAD:=[Vector2(.037,.257),Vector2(.018,.268),Vector2(.037,.257),Vector2(.048,.169),
	Vector2(.158,.177),Vector2(.019,.216),Vector2(-.092,.25),Vector2(.118,.069)]

static func role_for(cd: CharacterData) -> String:
	if cd == null:
		return "courier"
	for s in cd.skills:
		if s.rule_name() in ["湖之加护","治疗","恢复"]:
			return "bloom"
		if s.rule_name() == "跺脚":
			return "warden"
	return ROLES.get(cd.tags[0] if not cd.tags.is_empty() else "战士", "courier")

func setup(cd: CharacterData, face_left := false, transformed := false) -> void:
	var rising:=_down or _move=="fall"
	reset_motion()
	left = face_left
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_idle = fmod(0.72+idle_offset,3.2)
	set_identity(cd, transformed)
	if rising and not SettingsManager.reduced_fx:
		play("revive",SettingsManager.anim_speed)

func reset_motion() -> void:
	_down=false
	_move=""
	_move_direction=0.
	_time=0.
	_knot=0
	_idle_step=-1
	_pose.fill(0.)
	_step=Vector2.ZERO
	frame=0
	queue_redraw()

static func sheet_path(id: String) -> String:
	return ART + ("four/" if id in ["big_herta","oberon"] else "") + id + ".png"

func set_identity(cd: CharacterData, transformed: bool) -> void:
	if cd == _source and transformed == _transformed:
		return
	_source = cd
	_transformed = transformed
	role = role_for(cd)
	identity = CharacterRegistry.id_for(cd)
	if identity == "mightgai" and transformed:
		identity = "mightgai_gate"
	_portrait = cd.alternate_portrait if transformed and cd.alternate_portrait else cd.portrait
	var path := ""
	if not identity.is_empty():
		path = sheet_path(identity)
	elif not _portrait and TOWER_CAST.has(cd.character_name):
		path = "res://assets/sky/cast/%s.png" % TOWER_CAST[cd.character_name]
	_art_id=path.get_file().get_basename()
	var marks:Array=ALIGNMENT.get(_art_id,[])
	_offsets.clear()
	if marks:
		for i in 8:_offsets.append(Vector2(marks[0][i],marks[1][i])/444.)
	_blink_shift=marks[2] if marks.size()>2 else 0.
	sheet = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	queue_redraw()

func play(move: String, speed := 1.0, direction := 0.0) -> void:
	if not MOTION.has(move) or _down or _move=="fall":
		return
	# 迟到的胜负通知只接胜者立姿。挥出的手已收回时不再重播出手。
	if move=="finish" and frame!=5:move="salute"
	_entry=_pose.duplicate()
	_move=move
	_move_direction=direction
	_time=0.
	_knot=0
	_step=Vector2.ZERO
	_rate=clampf(speed,.5,3.)
	_idle_step=-1
	frame=MOTION[move][0][1]
	queue_redraw()

func _change_frame(index: int) -> void:
	if frame != index:
		frame = index
		queue_redraw()

# 绘制和地面投影共用当前帧的裁区与脚底留白。
func frame_rect() -> Rect2:
	var cell := sheet.get_size() / Vector2(4,2)
	var corner := (Vector2(frame % 4,frame / 4)*cell).floor()
	# 奥伯龙出手时披风越过了均分线。将相邻两帧的裁切线移回透明间隙。
	if identity=="oberon" and frame in [4,5]: corner.x-=24.
	# 秽土柱间上排鞋底跨过图集正中，实际行间透明区域在 446 至 466 像素。
	if identity=="edohashirama":
		var split:=floorf(sheet.get_height()*454./887.)
		corner.y=0. if frame<4 else split
		cell.y=split if frame<4 else sheet.get_height()-split
	return Rect2(corner,cell.floor())

func frame_offset() -> Vector2:
	return Vector2(0,10./444.) if _offsets.is_empty() else _offsets[frame]

func _process(delta: float) -> void:
	if _down or not is_visible_in_tree():return
	if _move.is_empty():
		if not sheet:return
		_idle=fmod(_idle+delta,3.2)
		_change_frame(2 if _idle<.105 else 0)
		_idle_step=int(_idle*30)
		var angle:=_idle*TAU/3.2
		var air:=sin(angle)
		var follow:=sin(angle-.68)
		_pose[0]=2.5*follow
		_pose[1]=5.5*air
		_pose[2]=.88*follow
		_pose[3]=-1.1*air
		_pose[4]=-2.8*follow
		_pose[5]=1.8*air
		_pose[6]=2.5*sin(angle-1.31)
		return
	_time+=delta*_rate*1000.
	var track:Array=MOTION[_move]
	while _knot+1<track.size() and track[_knot+1][0]<=_time:_knot+=1
	var a:Array=track[_knot]
	_change_frame(a[1])
	if _knot+1==track.size():
		_step=Vector2.ZERO
		if _move=="fall":_down=true
		for i in 7:_pose[i]=a[i+2]
		_move=""
		if _move_direction!=0.:
			_move_direction=0.
			queue_redraw()
		return
	var b:Array=track[_knot+1]
	var t:=smoothstep(a[0],b[0],_time)
	var before:Vector2=STANCE[track[maxi(0,_knot-1)][1]]
	var now:Vector2=STANCE[frame]
	var lead:Vector2=STANCE[b[1]]
	var window:=minf(66.,b[0]-a[0])
	var landing:=1.-smoothstep(0.,window,_time-a[0])
	var push:=1.-smoothstep(0.,window,b[0]-_time)
	_step=((before-now)*landing+(lead-now)*push)*.42
	_step=_step.clamp(Vector2(-.032,-.026),Vector2(.032,.026))
	for i in 7:
		var start:float=a[i+2] if _knot>0 else _entry[i]
		_pose[i]=lerpf(start,b[i+2],t)

func sync_rig(model:MeshInstance3D) -> void:
	if sheet:
		if not is_instance_valid(_rig) or _rig.get_parent()!=model:
			_rig=Rig.new()
			_rig.bind_model(model)
			_blink=Vector2.ZERO
		_rig.pose(frame,_pose,_idle_step,_step)
	elif is_instance_valid(_rig):
		_rig.detach()
		_rig=null
	# 换装也可能发生在同一个眨眼帧内，缓存本次实际使用的裁切偏移。
	var offset:=Vector2(_blink_shift/444.,.42) if sheet and frame==2 else Vector2.ZERO
	if _blink!=offset:
		_blink=offset
		model.material_override.set_shader_parameter("blink",offset)

# 脚底中心为原点，向右、向上为正，单位为当前画格边长。
func anchor(part:String) -> Vector2:
	var bone:=Rig.SPINE
	var offset:=Vector2(.07,STANCE[frame].y)
	match part:
		"head":
			bone=Rig.HEAD
			offset=HEAD[frame]
		"front_hand":
			bone=Rig.WRIST_F
			offset=Vector2(.359,.119) if frame==5 else Vector2(.217,-.116)
		"front_foot","rear_foot":
			var width:=.144+float(STANCE[frame].x)+_step.x
			return Vector2(width if (part=="front_foot")!=left else -width,0.)
	if is_instance_valid(_rig):offset=_rig.anchor(bone,offset)
	var pad:=frame_offset()
	return Vector2((offset.x+pad.x)*(-1. if left else 1.),.5+offset.y-pad.y)

func _draw() -> void:
	var side := minf(size.x, size.y)
	if not sheet:
		# 头像始终正常朝向，避免镜像文字和佩饰。
		var box := Rect2((size-Vector2.ONE*side)*0.5,Vector2.ONE*side).grow(-4)
		if _portrait:
			var s := _portrait.get_size()
			var square := Vector2.ONE*minf(s.x,s.y)
			var radius := minf(50,box.size.x*0.5)
			box.position.y = size.y-radius-box.size.y*.5-4
			BattleOrb.gilt(self,box.get_center(),radius)
			BattleOrb.round_art(self,_portrait,box.get_center(),radius-5,Rect2((s-square)*0.5/s,square/s))
		elif _source:
			draw_string(SkyTheme.font(700),Vector2(0,size.y*0.6),_source.character_name.left(1),HORIZONTAL_ALIGNMENT_CENTER,size.x,26,SkyTheme.GOLD)
		return
	draw_set_transform(Vector2(size.x*0.5,size.y),0,Vector2(-1 if left else 1,1))
	var dest:=Rect2(Vector2(-side*.5,-side)+frame_offset()*side,Vector2.ONE*side)
	var src:=frame_rect()
	if frame==2:
		var shift:=_blink_shift*side/444.
		draw_texture_rect_region(sheet,Rect2(dest.position+Vector2(shift,0),Vector2(side,side*.42)),Rect2(src.position,Vector2(src.size.x,src.size.y*.42)))
		src=Rect2(0,src.size.y*.42,src.size.x,src.size.y*.58)
		dest=Rect2(dest.position+Vector2(0,side*.42),Vector2(side,side*.58))
	draw_texture_rect_region(sheet,dest,src)
