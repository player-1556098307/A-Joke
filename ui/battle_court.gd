## 整体场景的三种天色，沿同一套透视过渡。站位保留环形相邻关系。
class_name BattleCourt
extends TextureRect

const VIEWS := ["sun_court","dusk_court","stellar_court"]
const SPIRE := ["spire_nave","spire_eclipse"]
# B01 的站位以脚尖为锚，摄像机固定，余量留给顶栏、头标和手势。
const SEATS := {
	1:[Vector3(.5,.68,170)],
	2:[Vector3(.276,.655,172),Vector3(.731,.637,166)],
	3:[Vector3(.314,.709,150),Vector3(.52,.49,125),Vector3(.806,.683,143)],
	4:[Vector3(.337,.718,150),Vector3(.157,.481,121),Vector3(.642,.472,125),Vector3(.843,.683,143)],
	5:[Vector3(.335,.719,136),Vector3(.159,.479,117),Vector3(.5,.432,111),
		Vector3(.841,.47,117),Vector3(.665,.707,133)],
	6:[Vector3(.340,.722,116),Vector3(.160,.583,115),Vector3(.338,.407,100),
		Vector3(.662,.407,100),Vector3(.840,.583,115),Vector3(.660,.722,116)],
	7:[Vector3(.5,.723,118),Vector3(.192,.705,105),Vector3(.16,.423,94),
		Vector3(.39,.394,94),Vector3(.61,.394,94),Vector3(.84,.423,94),Vector3(.808,.705,105)],
	8:[Vector3(.38,.719,109),Vector3(.16,.694,96),Vector3(.16,.418,94),Vector3(.39,.392,94),
		Vector3(.61,.392,94),Vector3(.84,.418,94),Vector3(.84,.694,96),Vector3(.62,.719,109)]
}
var start_count := 0
var scene_id := ""
var _light := ShaderMaterial.new()
var _next: Texture2D

func _ready() -> void:
	show_behind_parent = true
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_light.shader = preload("res://ui/four_ground.gdshader")
	resized.connect(_fit_floor)
	_fit_floor()

func _fit_floor() -> void:
	if size.y>0.:_light.set_shader_parameter("aspect",size.aspect())

func seat(safe: Rect2, count: int, index: int, boss: bool) -> Rect2:
	var anchor: Vector3 = SEATS[count][index]
	var scale_factor := minf(safe.size.x/960.,safe.size.y/540.)
	var width := roundf(anchor.z*scale_factor*(1.08 if boss and count<=6 else 1.0))
	var dim := Vector2(width,width+42)
	var foot := safe.position+Vector2(anchor.x,anchor.y)*safe.size
	return Rect2((foot-Vector2(width*.5,dim.y)).round(),dim)

func change(count: int, tower: bool, animate: bool, reverse: bool) -> void:
	if not count: return
	var phase := 0 if count>=start_count else (2 if count<=2 and start_count>2 else 1)
	var id: String = SPIRE[mini(phase,1)] if tower else VIEWS[phase]
	if scene_id==id:
		if not animate: advance(1.0)
		return
	# 同一次群体伤害接连减员时，直接从当前可见画面切到最终场景。
	var replacing: bool = _next!=null and _light.get_shader_parameter("progress")==0.0
	if not replacing: advance(1.0)
	scene_id = id
	var path := "res://assets/sky/stages/" if tower else "res://assets/sky/stages/four/"
	_next = load(path+id+".png")
	if not texture or not animate:
		advance(1.0)
		return
	_light.set_shader_parameter("arrival",_next)
	_light.set_shader_parameter("reverse",reverse)
	_light.set_shader_parameter("progress",0.0)
	material = _light
	if not replacing: SFXManager.play("transition")

func advance(value: float) -> void:
	if not _next: return
	if value>=1.0:
		texture = _next
		_next = null
		material = _light
		_light.set_shader_parameter("progress",0.0)
		_light.set_shader_parameter("arrival",null)
	else:
		_light.set_shader_parameter("progress",smoothstep(.04,1.0,value))
