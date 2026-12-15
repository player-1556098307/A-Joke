## 角色详情内的立绘视图。只在打开时加载当前图集，不改变战斗角色或技能。
class_name ProfileArt
extends Control

const S = preload("res://ui/sky_theme.gd")
const IDS := ["mightgai","emiya","hashirama","caster","naruto","sasuke","sakura","sasuke2",
	"minato","xiye","edohashirama","izuna","shisui","shisui_new","sakura_fy","mightgai_gate","naruto_fy","herta"]
signal closed
var _cd: CharacterData
var _id := ""
var _sheet: Texture2D
var _return: Button
var _form: Button
var _reach: String

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_return = S.button(self,"查看技能",true,15)
	_return.pressed.connect(func(): closed.emit())
	_form = S.button(self,"八门形态",false,14)
	S.button_surface(_form,S.Plate.Kind.ROW)
	_form.pressed.connect(func(): _load("mightgai_gate" if _id=="mightgai" else "mightgai"))
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var width := minf(size.x*.36,163)
	S.place(_return,24,size.y-66,width,44)
	S.place(_form,24,size.y-117,width,42)
	queue_redraw()

func display(cd: CharacterData, reach: String) -> void:
	_cd = cd
	_reach = reach
	show()
	_load(CharacterRegistry.id_for(cd))

func _load(id: String) -> void:
	_id=id
	_sheet = load("res://assets/sky/profiles/stand_%02d.png" % (1+IDS.find(_id)/2))
	_form.visible = _id in ["mightgai","mightgai_gate"]
	_form.text = "夏日形态" if _id=="mightgai_gate" else "八门形态"
	S.reveal(self,.18)
	queue_redraw()

func close() -> void:
	hide()
	_sheet=null
	_cd=null

func _draw() -> void:
	if not _sheet or not _cd: return
	var h := minf(size.y-26,size.x*.91)
	var c := Vector2(size.x*.72,size.y*.5)
	var accent: Color = S.RUBY if _id=="mightgai_gate" else SkyActor.ACCENTS[SkyActor.role_for(_cd)]
	var radius := minf(h*.405,size.x*.25)
	for i in 16:
		draw_circle(c,radius*(1-i*.06),Color(accent,.025))
	for r in [radius*.92,radius]:
		draw_arc(c,r,-.6,4.8,100,Color(S.GOLD,.52),1.1,true)
	for i in 10:
		S.compass(self,c+Vector2.from_angle(i*.57-.51)*radius,4.6 if i%2 else 2.6,S.GOLD)
	draw_set_transform(c+Vector2(0,h*.482),0,Vector2(1,.105))
	draw_circle(Vector2.ZERO,h*.212,Color("#040c2288"))
	draw_set_transform(Vector2.ZERO)
	var base := PackedVector2Array()
	for i in 81:
		base.append(c+Vector2(0,h*.482)+Vector2.from_angle(TAU*i/80)*Vector2(h*.24,h*.025))
	draw_polyline(base,Color(accent,.8),1,true)
	_draw_stand(c,h)
	var x := 25.0
	var w := size.x*.45-19
	var compact := size.y<352
	var start := maxf(28,(size.y-235)*.40)
	var parts := _cd.character_name.trim_suffix("）").split("（")
	var title := parts[0]
	var variant := parts[1] if parts.size()>1 else ""
	if title.contains("·"):
		var names := title.split("·")
		variant=names[0]
		title=names[1]
	if _id=="mightgai_gate": variant="八门全开"
	var caption := _cd.grade+" 级     ·     "+" / ".join(_cd.tags)
	draw_string(S.font(650),Vector2(x,start),caption,HORIZONTAL_ALIGNMENT_LEFT,w,14,accent)
	var points := clampi(int(w/maxi(1,title.length())),18,32)
	draw_string(S.font(800,true),Vector2(x,start+44),title,HORIZONTAL_ALIGNMENT_LEFT,w,points,S.IVORY)
	draw_string(S.font(650,true),Vector2(x,start+73),variant,HORIZONTAL_ALIGNMENT_LEFT,w,17,S.GOLD)
	var sy := start+(82 if compact else 95)
	StarStyle._line(get_canvas_item(),Vector2(x,sy),Vector2(x+w,sy),S.GOLD,Color(S.GOLD,0))
	S.compass(self,Vector2(x,sy),5,S.GOLD)
	var rows := [["生命",str(_cd.max_hp).trim_suffix(".0")],["普攻","%d 气" % _cd.skills[0].energy_cost],["射程",_reach]]
	for i in rows.size():
		var p := Vector2(x,sy+25+i*(21 if compact else 26))
		draw_string(S.font(),p,rows[i][0],HORIZONTAL_ALIGNMENT_LEFT,57,14,S.MIST)
		draw_string(S.font(700),p+Vector2(62,0),rows[i][1],HORIZONTAL_ALIGNMENT_LEFT,99,16,S.IVORY)

func _draw_stand(center: Vector2, height: float) -> void:
	var right := IDS.find(_id)%2==1
	var origin := Vector2(940.5 if right else 313.5,627)
	# 第五组的发带和裙摆分别越过中线，用两段透明区域之间的空隙作边界。
	var top := 616.0 if _id in ["minato","xiye"] else (607.0 if _id in ["hashirama","caster"] else 627.0)
	var bottom := 567.0 if _id in ["minato","xiye"] else top
	var edge := 1254.0 if right else 0.0
	var shape := PackedVector2Array([Vector2(edge,0),Vector2(top,0)])
	if top!=bottom:
		shape.append_array(PackedVector2Array([Vector2(top,820),Vector2(bottom,820)]))
	shape.append_array(PackedVector2Array([Vector2(bottom,1254),Vector2(edge,1254)]))
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in shape:
		points.append(center+(p-origin)*height/1254.0)
		uv.append(p/1254.0)
	draw_colored_polygon(points,Color.WHITE,uv,_sheet)
