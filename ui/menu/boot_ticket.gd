## 引擎启动图和首帧使用同一张票。按图内字标的中心和宽度对齐主菜单字标。
extends Sprite2D

const SHEET := Vector2(960,540)
const MARK_OFFSET := Vector2(-2,-24.255)
const MARK_WIDTH := 478.0
const DURATION := .56
const SETTLED := .73
const INPUT_ALPHA := .15

var _title: Sprite2D
var _actors: Node2D
var _actions: Control

func reveal(title: Sprite2D, actors: Node2D, actions: Control) -> void:
	_title = title
	_actors = actors
	_actions = actions
	texture = load(ProjectSettings.get_setting("application/boot_splash/image"))
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://ui/menu/boot_ticket.gdshader")
	paper.set_shader_parameter("clouds",load("res://assets/sky/menu/boot_sky.png"))
	material = paper
	_frame(0.0)
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_method(_frame,0.0,1.0,DURATION)
	tween.tween_callback(_finish)

func _frame(progress: float) -> void:
	if is_queued_for_deletion(): return
	var view := get_viewport_rect().size
	var start := maxf(view.x/SHEET.x,view.y/SHEET.y)
	# 画布始终铺满屏幕。只让票纸上移，避免天空跟着缩小露出矩形边界。
	scale = Vector2.ONE*start*SHEET.x/texture.get_width()
	position = view*.5
	var target := _title.texture.get_width()*_title.global_scale.x/(MARK_WIDTH*start)
	var t := smoothstep(.13,SETTLED,progress)
	var shift := ((_title.global_position-position)/start-MARK_OFFSET*target)*t
	material.set_shader_parameter("ticket_pose",Vector3(shift.x,shift.y,lerpf(1.0,target,t)))
	material.set_shader_parameter("progress",progress)
	_title.visible = progress>=SETTLED
	_actors.modulate.a = smoothstep(.53,.86,progress)
	_actions.modulate.a = smoothstep(.63,.93,progress)
	# 透明控件依然会响应悬停，须等到图文显现再开放鼠标和触摸。
	_actions.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if _actions.modulate.a < INPUT_ALPHA else Control.MOUSE_BEHAVIOR_INHERITED

func _finish() -> void:
	_frame(1.0)
	hide()
	queue_free()

func _input(event: InputEvent) -> void:
	if not event.is_pressed() or is_queued_for_deletion(): return
	# 控件同一时刻显现。隐藏时只跳过，已显现时首击直达，方向输入始终传给菜单。
	var pointer := event is InputEventMouseButton or event is InputEventScreenTouch
	if _actions.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED and (pointer or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
	_finish()
