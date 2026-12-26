## 尖塔入口、转场和对话共用同一张立绘。金色光晕在立绘上方独立呼吸。
extends RefCounted

var image := TextureRect.new()
var glow := ColorRect.new()
var _at_gate: bool
var _strength := 0.
var _clock := 0.

func _init(parent: Control, at_gate := false) -> void:
	_at_gate = at_gate
	image.texture = preload("res://assets/sky/gatekeeper.png")
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.color = Color("#FAC775")
	for layer: Control in [image,glow]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.self_modulate.a = 0.
		layer.visible = at_gate
		parent.add_child(layer)

func fade(speaking: bool) -> void:
	image.show()
	glow.show()
	var opacity := (.92 if _at_gate else .8) if speaking else 0.
	_strength = (.035 if _at_gate else .15) if speaking else 0.
	image.create_tween().tween_property(image,"self_modulate:a",opacity,.5).set_trans(Tween.TRANS_SINE)

func pulse(delta: float) -> void:
	_clock += delta
	glow.self_modulate.a = _strength + .04 * sin(_clock * 2.)
