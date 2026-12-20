## 图集按注册表 ID 选取。职业只决定特效色，缺图时直接显示该角色的头像。
class_name SkyActor
extends Control

const ART := "res://assets/sky/heroes/"
const TOWER_CAST := {"训练兵":"courier","铁盾兵":"warden","克罗狄亚":"bloom","爆破手":"sunrunner","影刃":"shade","异种":"seer"}
# 图集每格底部的透明留白（按 444px 标准格计）以及眨眼帧相对待机帧的横向偏差。
const FOOT_PADDING := {
	"mightgai":[11,9,8,9,12,11,11,16],
	"mightgai_gate":[8,8,8,8,10,9,9,11],
	"emiya":[7,8,8,8,12,14,13,15],
	"hashirama":[8,9,9,9,17,17,17,16],
	"caster":[13,13,13,13,18,16,16,19]
}
const BLINK_SHIFT := {"mightgai":16,"mightgai_gate":13,"emiya":13,"hashirama":13,"caster":20}
const ROLES := {"战士":"courier","刺客":"shade","射手":"sunrunner","法师":"seer","坦克":"warden","辅助":"bloom","神":"warden"}
const ACCENTS := {"courier":Color("#68e5e0"), "warden":Color("#aad974"), "shade":Color("#f9a4c3"),
		"seer":Color("#c4a5ff"), "sunrunner":Color("#ff9872"), "bloom":Color("#ffe591")}
# 每个关键姿势都有独立帧，回弹回到战斗站姿。
const MOVES := {
	"cast": [3,3,3,1,5,5,5,0],
	"charge": [3,3,3,3,1,1,0],
	"attack": [3,4,4,5,5,0],
	"hit": [6,6,6,0],
	"guard": [3,3,3,0],
	"fall": [6,6,7],
	"pose": [0,1,1,0]
}

var role := "courier"
var identity := ""
var sheet: Texture2D
var _portrait: Texture2D
var _source: CharacterData
var _transformed := false
var left := false
var frame := 0
var _move := ""
var _time := 0.0
var _idle := 0.0
var idle_offset := 0.0
var _frame_step := 0.065
var _down := false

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
	left = face_left
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_idle = fmod(0.72+idle_offset,3.2)
	_down = false
	_move = ""
	frame = 0
	set_identity(cd, transformed)
	queue_redraw()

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
		path = ART + identity + ".png"
	elif not _portrait and TOWER_CAST.has(cd.character_name):
		path = "res://assets/sky/cast/%s.png" % TOWER_CAST[cd.character_name]
	sheet = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	queue_redraw()

func play(move: String, speed := 1.0) -> void:
	if not MOVES.has(move) or _down or _move=="fall":
		return
	_move = move
	_time = 0.0
	_frame_step = 0.067 / clampf(speed, 0.5, 3.0)
	_change_frame(MOVES[move][0])

func _change_frame(index: int) -> void:
	if frame != index:
		frame = index
		queue_redraw()

func _process(delta: float) -> void:
	if _down or not sheet or not is_visible_in_tree():
		return
	if _move.is_empty():
		_idle = fmod(_idle + delta, 3.2)
		_change_frame(2 if _idle < 0.12 else 0)
		return
	_time += delta
	var i := int(_time / _frame_step)
	if i < MOVES[_move].size():
		_change_frame(MOVES[_move][i])
	elif _move == "fall":
		_change_frame(7)
		_down = true
	else:
		_move = ""
		_change_frame(0)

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
	var cell := sheet.get_size() / Vector2(4,2)
	var corner := (Vector2(frame % 4,frame / 4)*cell).floor()
	var bounds := Rect2(corner,cell.floor())
	var padding := float(FOOT_PADDING[identity][frame]) if identity in FOOT_PADDING else 10.0
	var correction := float(BLINK_SHIFT.get(identity,0)) if frame == 2 else 0.0
	draw_set_transform(Vector2(size.x*0.5,size.y),0,Vector2(-1 if left else 1,1))
	var offset := Vector2(correction,padding)*side/444.0
	draw_texture_rect_region(sheet,Rect2(Vector2(-side*0.5,-side)+offset,Vector2.ONE*side),bounds)
