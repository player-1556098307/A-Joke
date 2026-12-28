## 选人背景复用封面动画，人物上方留出一段能看清主题主景的天空。
extends Control

const ACCENTS := [Color("#ffd36f"),Color("#89f4db"),Color("#ffc48a"),Color("#ffdea2")]
const PIGMENTS := [Color("#2449a8"),Color("#b63832"),Color("#a91c45"),Color("#6341ae")]
const TINT := [Color("#191b41"),Color("#061e31"),Color("#240e20"),Color("#201638")]

class Panorama extends "res://ui/menu/cover_sky.gd":
	var _stairs: NinePatchRect
	var framing := 0.0
	var header := 0.0

	func _frame_stairs() -> void:
		# 门与倒悬桥保持原比例，只将门下通往前景的梯面延伸到屏幕外。
		if not _stairs:
			_stairs = NinePatchRect.new()
			_stairs.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_stairs.texture = _subject.texture
			_stairs.patch_margin_top = roundi(470/_pixel[_subject].y)
			_subject.hide()
			add_child(_stairs)
		var unit := lerpf(.54,.245,framing)/scale.y
		_halo.position = Vector2(478-lerpf(64,110,framing)/scale.y,48+header/scale.y)
		_stairs.position = _halo.position-Vector2(1440,398)*unit
		# 九宫格的切线只能取整，用实际切线回算倍率，让门仍落在原画的 470 像素处。
		var pixel := Vector2(_pixel[_subject].x,470.0/_stairs.patch_margin_top)
		_stairs.scale = pixel*unit
		_stairs.size = Vector2(2880,(434-_stairs.position.y)/unit)/pixel

	func _pose() -> void:
		super._pose()
		var focus := Vector2(478,46)+Vector2(-78*framing,18*framing+header)/scale.y
		match _id:
			ThemeId.CLOUDS:
				_subject.position = focus + (_subject.position-Vector2(475,213))*Vector2(.20-.15*framing,.62)-Vector2(9,18)*framing/scale.y
				_subject.scale *= lerpf(.63,.335,framing)/scale.y
				_halo.position = Vector2(_halo.position.x,72)-Vector2(77*framing/scale.y,0)
			ThemeId.OCEAN:
				# 一只水母在上方浮动，其余水母照常上升。
				var bell: Sprite2D = _jellies.back()
				bell.position = Vector2(478,50)+Vector2(-71+9*sin(_time*.28),header+7*cos(_time*.55))/scale.y
				bell.scale = _pixel[bell]*.29/scale.y
			ThemeId.ECLIPSE:
				_subject.position = focus
				_front.position = focus
				_halo.position = focus
				_cover.position = focus+(_cover.position-Vector2(505,231))*.55
				var unit := lerpf(1.0,.74,framing)/scale.y
				_subject.scale = _pixel[_subject]*.30*unit
				_front.scale = _pixel[_front]*.32*unit
				_halo.scale *= .72*unit
				_cover.scale *= .72*unit
			ThemeId.STAIRS:
				_frame_stairs()

var sky := Panorama.new()
var _shade := ColorRect.new()
var _veil := ShaderMaterial.new()
var _pan: Tween
var _expanded := false

# 房间和尖塔的操作栏横贯顶部，主景需落在操作栏下方。
func below_header() -> void:
	sky.header = 47.0
	_veil.set_shader_parameter("header",true)
	_fit()

func frame_art(gallery: Control) -> void:
	if gallery.visible==_expanded: return
	_expanded = gallery.visible
	if _pan: _pan.kill()
	if SettingsManager.reduced_fx:
		_set_framing(float(_expanded))
		sky._pose()
	else:
		_pan = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_pan.tween_method(_set_framing,sky.framing,float(_expanded),.2)

func _set_framing(amount: float) -> void:
	sky.framing = amount
	_veil.set_shader_parameter("expanded",amount)

func _ready() -> void:
	name = "Scenery"
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sky)
	sky.configure(SettingsManager.menu_theme)
	_shade.color = TINT[sky._id]
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_veil.shader = preload("res://ui/menu/selection_shade.gdshader")
	_veil.set_shader_parameter("world",sky._sky.texture)
	if sky._id==Panorama.ThemeId.CLOUDS:
		_veil.set_shader_parameter("whale",sky._subject.texture)
	_veil.set_shader_parameter("scene_id",sky._id)
	_veil.set_shader_parameter("accent",ACCENTS[sky._id])
	_veil.set_shader_parameter("pigment",PIGMENTS[sky._id])
	_shade.material = _veil
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	if size.x<=0 or size.y<=0: return
	sky.fit(Rect2(Vector2.ZERO,size))
	_veil.set_shader_parameter("canvas",size)
