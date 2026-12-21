## 引擎启动图和首帧使用同一张票。按图内字标的中心和宽度对齐主菜单字标。
extends Sprite2D

const SHEET := Vector2(960,540)
const MARK_OFFSET := Vector2(-2,-24.255)
const MARK_WIDTH := 478.0
const DURATION := .56

var _title: Sprite2D

func reveal(title: Sprite2D) -> void:
	_title = title
	texture = load(ProjectSettings.get_setting("application/boot_splash/image"))
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://ui/menu/boot_ticket.gdshader")
	material = paper
	_title.hide()
	_frame(0.0)
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_method(_frame,0.0,1.0,DURATION)
	tween.tween_callback(_finish)

func _frame(progress: float) -> void:
	if is_queued_for_deletion(): return
	var view := get_viewport_rect().size
	var start := maxf(view.x/SHEET.x,view.y/SHEET.y)
	var target := _title.texture.get_width()*_title.global_scale.x/MARK_WIDTH
	var t := smoothstep(.34,.78,progress)
	var zoom := lerpf(start,target,t)
	scale = Vector2.ONE*zoom*SHEET.x/texture.get_width()
	position = (view*.5+MARK_OFFSET*start).lerp(_title.global_position,t)-MARK_OFFSET*zoom
	material.set_shader_parameter("progress",progress)
	if progress>=.78: _title.show()

func _finish() -> void:
	_title.show()
	hide()
	queue_free()

func _input(event: InputEvent) -> void:
	# 不消费输入，第一次点击、触摸或手柄操作仍由原菜单处理。
	if event.is_pressed() and not is_queued_for_deletion():
		_finish()
