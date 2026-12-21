## 菜单和设置页共享一套封面，内层按背景、人物和字标排序。
extends Control

const Backdrop = preload("res://ui/menu/cover_sky.gd")
const Cast = preload("res://ui/menu/cover_cast.gd")
const WORDMARK = preload("res://assets/sky/menu/ajoke.svg")

var sky: Backdrop
var actors: Cast
var _title: Sprite2D
var _fade: Tween
var _previous: Backdrop
var _theme := -1

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	actors = Cast.new()
	actors.name = "Rivals"
	add_child(actors)
	_title = Sprite2D.new()
	_title.name = "AJOKE"
	_title.texture = WORDMARK
	_title.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_title)
	resized.connect(_layout)
	show_theme(SettingsManager.menu_theme)
	_layout()

func show_theme(index: int) -> void:
	if _theme == index: return
	_theme = index
	if _fade and _fade.is_valid():
		_fade.kill()
		if is_instance_valid(_previous):
			_previous.hide()
			_previous.queue_free()
	_previous = sky
	sky = Backdrop.new()
	sky.name = "Sky"+str(index)
	add_child(sky)
	move_child(sky,actors.get_index())
	sky.configure(index)
	if size.y>0:
		sky.fit(Rect2(Vector2.ZERO,size))
	if not _previous: return
	if SettingsManager.reduced_fx:
		_previous.queue_free()
		return
	_previous.modulate = Color.WHITE
	sky.modulate.a = 0
	_fade = create_tween()
	_fade.tween_property(sky,"modulate:a",1.0,.28)
	_fade.tween_callback(_previous.queue_free)

func _layout() -> void:
	if size.x<=0 or size.y<=0: return
	var region := Rect2(Vector2.ZERO,size)
	sky.fit(region)
	actors.fit(region)
	var unit := size.y/432.0
	_title.position = Vector2(size.x*.5,113*unit)
	_title.scale = Vector2.ONE*minf(unit,size.x/944)*392/WORDMARK.get_width()
