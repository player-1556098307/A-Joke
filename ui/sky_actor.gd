## 图集按注册表 ID 选取。职业只决定特效色，缺图时直接显示该角色的头像。
class_name SkyActor
extends Control

const ART := "res://assets/sky/heroes/"
const TOWER_CAST := {
	"训练兵":"courier","铁盾兵":"warden","克罗狄亚":"bloom","爆破手":"sunrunner","影刃":"shade","异种":"seer",
	"医疗兵":"medic",
	"术师":"sorcerer","狂战士":"berserker","石像鬼":"gargoyle",
	"司马懿（狂）":"sima_yi","破败王者（怒）":"ruined_king","漩涡鸣人（仙人模式）":"naruto_sage",
	"宙斯（幻象）":"zeus_phase1","宙斯（幻象·二阶段）":"zeus_phase2"
}
const Rig = preload("res://ui/actor_rig.gd")
const Motion = preload("res://ui/actor_motion.gd")
const KeyArt = preload("res://ui/court/key_art.gd")
const Item = preload("res://ui/court/held_item.gd")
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
	"minato": [[-19,-20,-19,36,0,6,-48,19], [4,4,4,4,13,10,8,9], 12],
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
	"shade": [[-6,-23,-6,-8,0,33,6,12], [12,12,12,12,23,17,16,13], -5],
	"sunrunner": [[-5,-24,-5,-14,0,28,4,11], [11,11,11,11,27,17,17,17], -1],
	"warden": [[-8,-24,-8,-15,0,37,31,13], [12,12,12,12,16,15,15,16], 12],
	"medic": [[-2,-20,-2,-22,0,19,33,-4], [17,16,17,16,16,17,17,16]],
	"sorcerer": [[-3,-10,-3,-24,0,26,31,11], [11,10,11,11,7,13,12,12], -1],
	"berserker": [[-7,-27,-7,-6,0,20,34,-13], [17,17,17,31,11,18,18,18]],
	"gargoyle": [[-10,-21,-10,-26,0,36,34,-13], [15,15,15,12,18,13,12,11]],
	"sima_yi": [[2,-28,2,-8,0,15,36,-10], [8,8,8,8,6,32,13,12], -1],
	"ruined_king": [[-19,-21,-19,-25,0,5,19,-16], [5,5,5,6,19,15,15,15], 9],
	"naruto_sage": [[-12,-18,-12,-15,0,20,34,-10], [11,12,11,11,7,12,11,10], -1],
	"zeus_phase1": [[-2,-1,-2,-7,0,0,46,12], [14,14,14,15,6,20,19,17]],
	"zeus_phase2": [[-1,-4,-1,-20,0,2,42,-4], [14,12,14,14,6,19,17,15]],
}
const ROLES := {"战士":"courier","刺客":"shade","射手":"sunrunner","法师":"seer","坦克":"warden","辅助":"bloom","神":"warden"}
const ACCENTS := {"courier":Color("#68e5e0"), "warden":Color("#aad974"), "shade":Color("#f9a4c3"),
		"seer":Color("#c4a5ff"), "sunrunner":Color("#ff9872"), "bloom":Color("#ffe591")}
var role := "courier"
var identity := ""
var sheet: Texture2D:
	get:
		if _victory:return _victory
		return _action_sheet if cel>=0 else sheet
var _victory:Texture2D
var weapon:Texture2D
var _action_sheet:Texture2D
var _specific:=false
var cel:=-1
var _portrait: Texture2D
var _source: CharacterData
var _transformed := false
# 减员重排可能在出手同帧发生。站位只写入待机方向，收势后再切回。
var _move_direction := 0.0
var seat_left := false
var left:bool:
	get: return _move_direction<0. if _move_direction!=0. else seat_left
	set(value): seat_left=value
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
# 按原画的 444 像素画幅标记蓄力、奔跑、出手三种掌心，以及直立、弓步和出手的半步宽。
const MARKS:={
	"caster":[Vector2(316,264),Vector2(338,236),Vector2(355,185),Vector3(70,98,124),Vector2(321,260),Vector2(332,253)],
	"edohashirama":[Vector2(280,257),Vector2(338,218),Vector2(364,187),Vector3(79,125,133),Vector2(350,289),Vector2(347,275)],
	"emiya":[Vector2(279,262),Vector2(339,231),Vector2(349,194),Vector3(56,85,108),Vector2(312,298),Vector2(345,258)],
	"big_herta":[Vector2(322,268),Vector2(316,253),Vector2(356,180),Vector3(78,100,107),Vector2(315,255),Vector2(340,244)],
	"oberon":[Vector2(321,265),Vector2(347,249),Vector2(364,174),Vector3(65,97,110),Vector2(319,266),Vector2(333,256)],
	"hashirama":[Vector2(345,257),Vector2(345,213),Vector2(360,182),Vector3(71,114,127),Vector2(329,282),Vector2(341,259)],
	"herta":[Vector2(313,262),Vector2(315,264),Vector2(343,189),Vector3(58,72,107),Vector2(314,264),Vector2(326,274)],
	"izuna":[Vector2(263,273),Vector2(350,239),Vector2(360,193),Vector3(71,105,123),Vector2(321,293),Vector2(337,292)],
	"mightgai":[Vector2(316,263),Vector2(358,222),Vector2(376,193),Vector3(75,95,122),Vector2(315,276),Vector2(334,260)],
	"mightgai_gate":[Vector2(313,262),Vector2(345,228),Vector2(359,199),Vector3(72,94,121),Vector2(302,286),Vector2(332,269)],
	"minato":[Vector2(294,266),Vector2(341,232),Vector2(364,188),Vector3(52,93,111),Vector2(328,307),Vector2(342,262)],
	"naruto":[Vector2(259,274),Vector2(319,227),Vector2(351,199),Vector3(73,99,123),Vector2(311,285),Vector2(325,277)],
	"naruto_fy":[Vector2(248,269),Vector2(320,240),Vector2(341,196),Vector3(76,94,113),Vector2(306,293),Vector2(333,285)],
	"sakura":[Vector2(246,275),Vector2(334,234),Vector2(352,193),Vector3(69,89,121),Vector2(308,296),Vector2(322,294)],
	"sakura_fy":[Vector2(249,284),Vector2(329,240),Vector2(342,196),Vector3(74,99,122),Vector2(307,301),Vector2(323,292)],
	"sasuke":[Vector2(254,273),Vector2(356,228),Vector2(368,193),Vector3(73,91,120),Vector2(325,289),Vector2(333,286)],
	"sasuke2":[Vector2(256,270),Vector2(348,235),Vector2(365,193),Vector3(72,97,120),Vector2(329,286),Vector2(338,284)],
	"shisui":[Vector2(262,272),Vector2(357,228),Vector2(369,194),Vector3(74,91,117),Vector2(324,286),Vector2(338,285)],
	"shisui_new":[Vector2(255,279),Vector2(341,236),Vector2(370,195),Vector3(76,96,115),Vector2(310,293),Vector2(332,290)],
	"xiye":[Vector2(304,275),Vector2(337,238),Vector2(348,184),Vector3(74,87,113),Vector2(321,274),Vector2(324,276)],
	"bloom":[Vector2(258,296),Vector2(331,252),Vector2(363,226),Vector3(62,106,121),Vector2(302,231),Vector2(330,291)],
	"courier":[Vector2(251,292),Vector2(343,246),Vector2(368,223),Vector3(63,101,120),Vector2(306,214),Vector2(331,274)],
	"seer":[Vector2(251,295),Vector2(332,254),Vector2(368,229),Vector3(62,103,128),Vector2(307,217),Vector2(337,277)],
	"shade":[Vector2(251,293),Vector2(334,279),Vector2(378,220),Vector3(63,106,122),Vector2(308,212),Vector2(333,268)],
	"sunrunner":[Vector2(248,291),Vector2(341,251),Vector2(366,226),Vector3(61,103,116),Vector2(307,213),Vector2(337,273)],
	"warden":[Vector2(264,331),Vector2(348,315),Vector2(374,270),Vector3(66,110,127),Vector2(346,292),Vector2(355,290)],
	"medic":[Vector2(333,268),Vector2(339,242),Vector2(352,200),Vector3(73,113,121),Vector2(316,214),Vector2(352,265)],
	"sorcerer":[Vector2(343,278),Vector2(364,254),Vector2(376,225),Vector3(68,110,130),Vector2(323,222),Vector2(359,254)],
	"berserker":[Vector2(361,259),Vector2(363,241),Vector2(395,188),Vector3(73,120,140),Vector2(339,211),Vector2(366,278)],
	"gargoyle":[Vector2(330,286),Vector2(341,246),Vector2(369,221),Vector3(86,126,134),Vector2(338,232),Vector2(352,287)],
	"sima_yi":[Vector2(335,270),Vector2(376,240),Vector2(380,209),Vector3(68,122,126),Vector2(325,232),Vector2(379,261)],
	"ruined_king":[Vector2(239,267),Vector2(324,226),Vector2(342,244),Vector3(41,85,122),Vector2(313,301),Vector2(321,303)],
	"naruto_sage":[Vector2(330,257),Vector2(350,252),Vector2(385,222),Vector3(64,107,145),Vector2(319,213),Vector2(360,256)],
	"zeus_phase1":[Vector2(331,269),Vector2(369,247),Vector2(375,173),Vector3(76,115,124),Vector2(313,217),Vector2(346,271)],
	"zeus_phase2":[Vector2(338,270),Vector2(365,242),Vector2(362,172),Vector3(78,114,126),Vector2(311,213),Vector2(345,267)],
}
const PALM_INDEX:=[4,5,4,0,1,2]
# 用 1774 × 887 母版上的独立方格保住跨格披风和兵器，低头时将眼部移回头骨刚性区。
const TOWER_CROPS:={
	"ruined_king":{0:Vector3(0,0,448),1:Vector3(443,0,446),2:Vector3(887,0,446),3:Vector3(1328,0,446),4:Vector3(0,449,438)},
	"shade":{5:Vector3(453,443,443)},
	"sorcerer":{4:Vector3(0,459,421),5:Vector3(423,437,450)},
	"berserker":{3:Vector3(1330,14,443),4:Vector3(0,460,422),5:Vector3(426,431,456)},
	"gargoyle":{5:Vector3(437,433,454)},
	"sima_yi":{4:Vector3(0,467,412),5:Vector3(417,440,463)},
	"naruto_sage":{4:Vector3(0,454,427),5:Vector3(431,441,446)},
	"zeus_phase1":{4:Vector3(0,461,416),5:Vector3(420,432,455)},
	"zeus_phase2":{4:Vector3(0,456,422),5:Vector3(428,438,449)},
}
var _marks:Array=[]
var _track:Array=[]
var _elapsed:=0.
var _extra:=0.
var _hold:=0.
var _segments:=1
var _skill_key:=""
var _next_direction:=INF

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
	_victory=null
	_specific=false
	cel=-1
	_move=""
	_move_direction=0.
	_time=0.
	_elapsed=0.
	_hold=0.
	_extra=0.
	_segments=1
	_skill_key=""
	_next_direction=INF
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
	else:
		# 强化副本沿用原模板图集。未注册的同名角色仍保留本人的头像。
		var tower_id:=CharacterRegistry.tower_id(cd)
		if tower_id in TOWER_CAST:
			path="res://assets/sky/cast/%s.png"%TOWER_CAST[tower_id]
			if not ResourceLoader.exists(path):path=""
	_art_id=path.get_file().get_basename()
	weapon=load("res://assets/sky/cast/"+Item.DATA[_art_id].image+".png") if _art_id in Item.DATA else null
	_victory=null
	cel=-1
	_specific=false
	_action_sheet=null
	if _art_id in KeyArt.SKILLS:
		var extra:=KeyArt.PATH+_art_id+".png"
		if ResourceLoader.exists(extra):_action_sheet=load(extra)
	_marks=MARKS.get(_art_id,[])
	if is_instance_valid(_rig):_rig.wardrobe(_art_id)
	var marks:Array=ALIGNMENT.get(_art_id,[])
	_offsets.clear()
	if marks:
		for i in 8:_offsets.append(Vector2(marks[0][i],marks[1][i])/444.)
	_blink_shift=marks[2] if marks.size()>2 else 0.
	sheet = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	queue_redraw()

func play(move: String, speed := 1.0, direction := 0.0, contact := .38, skill_name:="", segments:=1) -> void:
	if not MOTION.has(move) or _down or _move=="fall":
		return
	# 迟到的胜负通知只接胜者立姿。挥出的手已收回时不再重播出手。
	if move=="finish" and frame!=5:move="salute"
	if move!="finish":_specific=_action_sheet!=null and skill_name in KeyArt.SKILLS[_art_id]
	_entry=_pose.duplicate()
	_move=move
	_track=Motion.track(_art_id,move)
	_skill_key=skill_name
	_segments=segments
	_next_direction=INF
	_move_direction=direction
	_time=0.
	_elapsed=0.
	_hold=0.
	_extra=(contact-.38)*1000.
	_knot=0
	_step=Vector2.ZERO
	_rate=clampf(speed,.5,3.)
	_idle_step=-1
	frame=_track[0][1]
	cel=KeyArt.cel(frame,0.,_move,_art_id) if _specific else -1
	queue_redraw()

func links_to(key:String) -> bool:
	return key=="须佐能乎·九十九" and _move=="cast" and _skill_key=="日晕舞" and _time<380.

func hold(seconds:float,expected:Array=[],segments:=0) -> void:
	if segments and segments!=_segments:return
	if _move.is_empty() or (expected and not is_same(_track,expected)):return
	# 低帧率或高倍速下，首个可见命中帧可能已越过收势的切点。
	# 只在这个画面补采触点，扣去已经流逝的停顿，后续仍按原时钟播放。
	if _time>380.00001 and _move in ["attack","cast","rush","ultimate","ultimate_rush"]:
		var late:=_time-380.
		var rewind:=minf(late,seconds*1000.)
		_elapsed-=late
		_process(0.)
		_elapsed+=late-rewind
		seconds-=rewind*.001
	_hold=maxf(_hold,seconds)

func redirect(direction:float,expected:Array=[],lag:=0.) -> void:
	if _segments<=1 or _move.is_empty() or (expected and not is_same(_track,expected)):return
	# 同帧跨过前一次命中与下一次转向时，让接触姿势先面向刚命中的对手。
	if is_equal_approx(_time,380.) and _elapsed+.01<lag*1000.:
		_next_direction=direction
		return
	_next_direction=INF
	_move_direction=direction
	queue_redraw()

# 只伸缩蓄力。长镜头给重心下沉更多时间，仍保留末段蹬地和离手后的 168 毫秒。
func _sample_time() -> float:
	if _extra==0.:return _elapsed
	if _extra<0. and _elapsed<212.+_extra:return _elapsed*212./(212.+_extra)
	if _extra>0. and _elapsed<145.+_extra:
		var phase:=_elapsed/(145.+_extra)
		return 145.*phase*lerpf(1.,phase,.64*_extra/(145.+_extra))
	return _elapsed-_extra

func _change_frame(index: int) -> void:
	if _victory:index=0
	var next:=KeyArt.cel(index,_time,_move,_art_id) if _specific else -1
	if frame != index or next!=cel:
		cel=next
		frame = index
		queue_redraw()

func victory(on:bool) -> void:
	if on and _art_id in KeyArt.VICTORS:
		var pose:Array=KeyArt.VICTORS[_art_id]
		_victory=load(KeyArt.PATH+pose[0]+".png")
		frame=0
		cel=-1
	else:_victory=null
	queue_redraw()

# 绘制和地面投影共用当前帧的裁区与脚底留白。
func frame_rect() -> Rect2:
	if _victory:
		var pose:Array=KeyArt.VICTORS[_art_id]
		var scale_factor:=_victory.get_width()/1254.
		return Rect2(Vector2(pose[1],pose[2])*scale_factor,Vector2.ONE*pose[3]*scale_factor)
	if cel>=0:
		if _art_id in KeyArt.CROPS:
			var cut:Vector3=KeyArt.CROPS[_art_id][cel]
			var ratio:=sheet.get_width()/1254.
			return Rect2(Vector2(cut.x,cut.y)*ratio,Vector2.ONE*cut.z*ratio)
		var half:=sheet.get_size()*.5
		var corner:=Vector2(cel%2,cel/2)*half
		if _art_id=="minato" and cel==1:corner.x-=half.x*14./627.
		return Rect2(corner,half)
	if _art_id in TOWER_CROPS and frame in TOWER_CROPS[_art_id]:
		var cut:Vector3=TOWER_CROPS[_art_id][frame]
		var ratio:=sheet.get_width()/1774.
		return Rect2(Vector2(cut.x,cut.y)*ratio,Vector2.ONE*cut.z*ratio)
	var cell := sheet.get_size() / Vector2(4,2)
	var corner := (Vector2(frame % 4,frame / 4)*cell).floor()
	# 奥伯龙出手时披风越过了均分线。将相邻两帧的裁切线移回透明间隙。
	if identity=="oberon" and frame in [4,5]:corner.x-=24.*cell.x/443.5
	# 水门的受击发带跨过等分线，前一格的右缘要同步避让。
	if identity=="minato" and frame in [5,6]:corner.x-=12.*cell.x/444.
	# 秽土柱间上排鞋底跨过图集正中，实际行间透明区域在 446 至 466 像素。
	if identity=="edohashirama":
		var split:=floorf(sheet.get_height()*454./887.)
		corner.y=0. if frame<4 else split
		cell.y=split if frame<4 else sheet.get_height()-split
	return Rect2(corner,cell.floor())

func _key_mark() -> Array:
	return KeyArt.VICTORS[_art_id][4] if _victory else KeyArt.MARKS[_art_id][cel]

func frame_offset() -> Vector2:
	if cel>=0 or _victory:
		var mark:=_key_mark()
		return Vector2(mark[0],mark[1])/627.
	return Vector2(0,10./444.) if _offsets.is_empty() else _offsets[frame]

func _process(delta: float) -> void:
	if _down or not is_visible_in_tree():return
	if weapon and self_modulate.a>0.:queue_redraw()
	if _move.is_empty():
		if not sheet:return
		_idle=fmod(_idle+delta,3.2)
		_change_frame(2 if Motion.blink(_art_id,_idle) else 0)
		_idle_step=int(_idle*30)
		Motion.idle(_art_id,_idle,_pose)
		return
	if _next_direction!=INF and delta>0.:
		_move_direction=_next_direction
		_next_direction=INF
		queue_redraw()
	var motion:=delta*_rate
	var paused:=minf(_hold,motion)
	_hold-=paused
	var previous:=_sample_time() if _segments>1 else INF
	_elapsed+=(motion-paused)*1000.
	_time=Motion.chain_time(_sample_time(),_segments,previous)
	var track:=_track
	while _knot>0 and track[_knot][0]>_time+.00001:_knot-=1
	while _knot+1<track.size() and track[_knot+1][0]<=_time+.00001:_knot+=1
	var a:Array=track[_knot]
	_change_frame(a[1])
	if _art_id=="ruined_king" and _move=="attack" and _time>=590.:_move_direction=0.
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
			_rig.wardrobe(_art_id)
			_blink=Vector2.ZERO
		_rig.pose(frame,_pose,_idle_step,_step,cel)
	elif is_instance_valid(_rig):
		_rig.detach()
		_rig=null
	# 换装也可能发生在同一个眨眼帧内，缓存本次实际使用的裁切偏移。
	var offset:=Vector2(_blink_shift/444.,blink_height()) if sheet and frame==2 and cel<0 else Vector2.ZERO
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
			if cel>=0 or _victory:
				var mark:=_key_mark()
				offset=(Vector2(mark[2],mark[3])/627.-Vector2(.5,.5))*Vector2(1.,-1.)
			elif _marks and frame<=5:
				offset=(_marks[PALM_INDEX[frame]]/444.-Vector2(.5,.5))*Vector2(1.,-1.)
			else:
				offset=Vector2(.322,.077) if frame==5 else Vector2(.217,-.116)
		"front_foot","rear_foot":
			if cel>=0 or _victory:
				var mark:=_key_mark()
				var raw:float=mark[4 if part=="front_foot" else 5]/627.-.5
				var x:float=raw/.99+mark[0]/627.+signf(raw)*_step.x
				return Vector2(x*(-1. if left else 1.),0.)
			var width:=.144+float(STANCE[frame].x)
			if _marks and frame in [0,1,2,3,5]:
				width=_marks[3][Rig.GROUP[frame]]/444.
			if frame==4:width=-.043 if part=="front_foot" else .324
			return Vector2((width+_step.x)*(1. if (part=="front_foot")!=left else -1.),0.)
	if is_instance_valid(_rig):
		offset=_rig.palm(offset) if part=="front_hand" else _rig.anchor(bone,offset)
	var pad:=frame_offset()
	return Vector2((offset.x+pad.x)*(-1. if left else 1.),.5+offset.y-pad.y)

func blink_height() -> float:
	return .38 if _art_id=="warden" else .42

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
	# 宽出手方格的末端是透明留白。二维模式只提交实际像素，按原比率保留高度。
	if src.end.y>sheet.get_height():
		var available:=sheet.get_height()-src.position.y
		dest.size.y*=available/src.size.y
		src.size.y=available
	if frame==2 and cel<0:
		var shift:=_blink_shift*side/444.
		var split:=blink_height()
		var top:=.175 if _art_id=="ruined_king" else 0.
		if top>0.:draw_texture_rect_region(sheet,Rect2(dest.position,Vector2(side,side*top)),Rect2(0,0,src.size.x,src.size.y*top))
		draw_texture_rect_region(sheet,Rect2(dest.position+Vector2(shift,side*top),Vector2(side,side*(split-top))),
			Rect2(src.position+Vector2(0,src.size.y*top),Vector2(src.size.x,src.size.y*(split-top))))
		src=Rect2(0,src.size.y*split,src.size.x,src.size.y*(1.-split))
		dest=Rect2(dest.position+Vector2(0,side*split),Vector2(side,side*(1.-split)))
	draw_texture_rect_region(sheet,dest,src)
	if weapon:Item.draw_flat(self,side)
