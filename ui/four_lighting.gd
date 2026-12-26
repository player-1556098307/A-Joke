## 二维回退场地的脚影。三维光源、投影和指向光由 court/stage 统一维护。
extends Control

var _contact:=GradientTexture2D.new()
@onready var _arena = get_parent()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# 静态场地共用一张柔边脚影，随脚点、缩放和退场透明度更新。
	_contact.width=128
	_contact.height=32
	_contact.fill=GradientTexture2D.FILL_RADIAL
	_contact.fill_from=Vector2(.5,.5)
	_contact.fill_to=Vector2(1.,.5)
	_contact.gradient=Gradient.new()
	_contact.gradient.colors=PackedColorArray([Color(1,1,1,.61),Color(1,1,1,0)])

func _process(_delta:float) -> void:
	if is_visible_in_tree():queue_redraw()

func _draw() -> void:
	for card:ArenaUnit in _arena.cards.values():
		if not card.visible:continue
		var art:=card.actor
		var foot:=card.get_transform()*(art.position+Vector2(art.size.x*.5,art.size.y))
		var radius:=Vector2(1,.16)*minf(art.size.x,art.size.y)*.45*card.scale
		draw_texture_rect(_contact,Rect2(foot-radius,radius*2.),false,Color(.015,.035,.115,card.modulate.a))
