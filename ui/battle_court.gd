## 整体场景的三种天色，沿同一套透视过渡。站位保留环形相邻关系。
class_name BattleCourt
extends TextureRect

const VIEWS := ["sun_court","dusk_court","stellar_court"]
const SPIRE := ["spire_nave","spire_eclipse"]
const LANES := {
	1:[Vector2(.5,.5)],
	2:[Vector2(.26,.78), Vector2(.74,.24)],
	3:[Vector2(.4,.98), Vector2(.265,.06), Vector2(.76,.38)],
	4:[Vector2(.33,.97), Vector2(.178,.12), Vector2(.634,.035), Vector2(.803,.76)],
	5:[Vector2(.413,.96), Vector2(.159,.51), Vector2(.36,.03), Vector2(.667,.09), Vector2(.813,.74)],
	6:[Vector2(.338,.98), Vector2(.15,.625), Vector2(.305,.045), Vector2(.636,.03), Vector2(.84,.405), Vector2(.674,.94)],
	7:[Vector2(.428,.98), Vector2(.216,.803), Vector2(.153,.151), Vector2(.372,.043), Vector2(.621,.05), Vector2(.848,.23), Vector2(.732,.879)],
	8:[Vector2(.353,.97), Vector2(.147,.766), Vector2(.167,.115), Vector2(.38,.015), Vector2(.604,.022), Vector2(.831,.125), Vector2(.846,.755), Vector2(.626,.966)]
}
const SIZES := [Vector2.ZERO,Vector2(164,184),Vector2(164,189),Vector2(143,157),
	Vector2(138,155),Vector2(124,134),Vector2(119,121),Vector2(111,114),Vector2(110,111)]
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
	_light.shader = preload("res://ui/court_light.gdshader")

static func slot(safe: Rect2, count: int, index: int, boss: bool) -> Rect2:
	var point: Vector2 = LANES[count][index]
	var dim: Vector2 = SIZES[count]
	if boss and count<=6: dim *= 1.08
	dim = dim.round()
	var pos := safe.position+Vector2(safe.size.x*point.x-dim.x*.5,72+(safe.size.y-207-dim.y)*point.y)
	return Rect2(pos.round(),dim)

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
	_next = load("res://assets/sky/stages/"+id+".png")
	if not texture or not animate:
		advance(1.0)
		return
	_light.set_shader_parameter("arrival",_next)
	_light.set_shader_parameter("reverse",reverse)
	_light.set_shader_parameter("progress",0.0)
	material = _light
	if not replacing: SFXManager.play("reveal",.66)

func advance(value: float) -> void:
	if not _next: return
	if value>=1.0:
		texture = _next
		_next = null
		material = null
		_light.set_shader_parameter("arrival",null)
	else:
		_light.set_shader_parameter("progress",smoothstep(.04,1.0,value))
