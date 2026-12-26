## 技能演出沿用指令卡原画，四人以内使用后排空位，拥挤时借用下方战报区。
class_name SkillCutin
extends Control

const S = preload("res://ui/sky_theme.gd")
var art: AtlasTexture
var caption := ""
var caster := ""
var ink: Color
var elapsed := 0.0
var from_right := false
var _base := 0.0
var _identity := ""
var _portrait:TextureRect
var _lettering:Control
var _center:=.51

static func eye(id:String) -> Vector3:
	return SkyRoster.PortraitTile.FACES.get(id,Vector3(883,241,292))

func _init(texture: AtlasTexture, headline: String, actor: String, tint: Color, side_right: bool, identity:="") -> void:
	_identity=identity
	art = texture
	caption = headline
	caster = actor
	ink = tint
	from_right = side_right
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 7

func _ready() -> void:
	var field:=get_parent() as Control
	var safe := S.safe_area(field.size)
	var count:int=field.seats.size() if field is SkyArena else 2
	if count>=5:_center=.36
	elif count>=3:_center=.585
	if field is SkyArena and field.stage.active and _identity in ProfileArt.IDS:
		_portrait=TextureRect.new()
		_portrait.mouse_filter=MOUSE_FILTER_IGNORE
		_portrait.texture=ProfileArt.sheet_for(_identity)
		_portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		var graphic:=ShaderMaterial.new()
		graphic.shader=preload("res://ui/court/portrait.gdshader")
		graphic.set_shader_parameter("eye",eye(_identity)/_portrait.texture.get_width())
		graphic.set_shader_parameter("accent",ink)
		graphic.set_shader_parameter("aspect",field.size.aspect())
		graphic.set_shader_parameter("direction",-1. if from_right else 1.)
		graphic.set_shader_parameter("center",_center)
		_portrait.material=graphic
		field.stage.add_child(_portrait)
		_portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_lettering=Control.new()
		_lettering.mouse_filter=MOUSE_FILTER_IGNORE
		_portrait.add_child(_lettering)
		_lettering.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_lettering.draw.connect(_draw_title)
		_set_band(true)
	size=Vector2(386,108)
	var center:=safe.get_center().x
	if count>=5:
		scale=Vector2.ONE*clampf((safe.size.x-736.)/size.x,.54,.84)
		center-=9.
		position.y=safe.end.y-75.-size.y*scale.y*.5
	else:
		scale=Vector2.ONE*minf(.86,safe.size.x*.30/size.x)
		if count==4:center=safe.position.x+safe.size.x*.397
		if count==3:center=safe.position.x+safe.size.x*(.766 if from_right else .245)
		position.y=safe.position.y+76.
	_base=center-size.x*scale.x*.5
	_animate(0.0)

func _process(delta: float) -> void:
	elapsed += delta*SettingsManager.anim_speed
	if is_instance_valid(_portrait):
		_portrait.material.set_shader_parameter("age",elapsed)
		_lettering.queue_redraw()
		if elapsed>=.375:
			_set_band(false)
			_portrait.queue_free()
	if elapsed >= .81 or SettingsManager.reduced_fx:
		queue_free()
		return
	_animate(elapsed/.81)

func _exit_tree() -> void:
	_set_band(false)
	if is_instance_valid(_portrait):_portrait.queue_free()

func _set_band(on:bool) -> void:
	var arena:=get_parent() as SkyArena
	if not arena or arena._cutin!=self or arena.portrait_visible==on:return
	arena.portrait_visible=on
	for card:ArenaUnit in arena.cards.values():card.queue_redraw()

func _draw_title() -> void:
	var field:=_lettering.size
	var d:=-1. if from_right else 1.
	var slide:=smoothstep(.014,.114,elapsed)*(1.-smoothstep(.27,.352,elapsed))
	var x:=field.y*(.315+.115*(1.-slide))
	var pos:=Vector2(field.x*.5+d*x,field.y*_center-x*.039)
	_lettering.draw_set_transform(pos,-d*.108,Vector2.ONE*field.y/540.)
	var font:=S.font(900,true)
	var points:=mini(46,floori(234./maxi(1,caption.length())))
	var at:=Vector2(-120,points*.35)
	_lettering.draw_string_outline(font,at,caption,HORIZONTAL_ALIGNMENT_CENTER,240,points,9,Color("#091429",slide))
	_lettering.draw_string(font,at+Vector2(-2,3),caption,HORIZONTAL_ALIGNMENT_CENTER,240,points,Color(ink,slide))
	_lettering.draw_string(font,at,caption,HORIZONTAL_ALIGNMENT_CENTER,240,points,Color(S.IVORY,slide))

func _animate(t: float) -> void:
	var entry := pow(1.0-minf(t*5.0,1.0),3.0)
	var exit := maxf(0.0,(t-0.78)/0.22)
	position.x = _base + (1 if from_right else -1)*(entry-exit*exit)*24.
	var start:=smoothstep(.31,.40,t) if _identity else minf(1.,t*9.)
	modulate.a=start*(1.0-exit)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var shape := PackedVector2Array([Vector2(22,6),Vector2(w,0),Vector2(w-29,h-11),Vector2(0,h)])
	draw_colored_polygon(shape,Color("#091731f7"))
	var mask := PackedVector2Array([Vector2(23,8),Vector2(174,5),Vector2(143,h-5),Vector2(2,h-2)])
	var uv := PackedVector2Array()
	for point in mask:
		var local := Vector2(point.x/177.0,0.015+point.y/139.0)
		uv.append((art.region.position+art.region.size*local)/art.atlas.get_size())
	draw_colored_polygon(mask,Color.WHITE,uv,art.atlas)
	draw_line(mask[1],mask[2],ink,3,true)
	draw_line(mask[1]+Vector2(5,3),mask[2]+Vector2(5,-4),S.GOLD,0.9,true)
	var start := Vector2(185,25)
	for i in 10:
		var at := fmod(elapsed*1.5+0.13*i,1.0)
		var pos := Vector2(171+at*(w-200),8+(i*31)%85)
		draw_line(pos,pos+Vector2(18+float(i%3)*10,-2),Color(ink,0.16*sin(PI*at)),1.5,true)
	draw_line(shape[0],shape[1],S.GOLD,1.7,true)
	draw_line(shape[2],shape[3],ink,2.4,true)
	draw_line(Vector2(12,h+4),Vector2(w-75,h-5),S.GOLD,0.9,true)
	draw_line(shape[1],shape[2],S.GOLD,1.0,true)
	draw_string(S.font(700),start+Vector2(0,6),caster,HORIZONTAL_ALIGNMENT_LEFT,w-206,13,S.GOLD)
	var points := clampi(floori((w-201)/maxi(1,caption.length())),15,27)
	draw_string(S.font(850,true),Vector2(175,70),caption,HORIZONTAL_ALIGNMENT_LEFT,w-198,points,S.IVORY)
	draw_line(Vector2(171,82),Vector2(w-60,82),Color(ink,0.84),1.4,true)
	S.compass(self,Vector2(w-42,81),9,ink,elapsed)
