## 名册、选人半身和全身预览共用同一张原画，形态只在本页切换。
class_name ProfileArt
extends Control

const S = preload("res://ui/sky_theme.gd")
const C = preload("res://ui/menu/selection_style.gd")
# 立绘的脸、鞋底与分界共用原图坐标。Web Lite 压缩后仍按同一组 UV 取样。
const SHEET_SIDE:=1254.
const TOWER_FACE:=Rect2(110./1774.,4./887.,258./1774.,258./887.)
const IDS := ["mightgai","emiya","hashirama","caster","naruto","sasuke","sakura","sasuke2",
	"minato","xiye","edohashirama","izuna","shisui","shisui_new","sakura_fy","mightgai_gate","naruto_fy","herta",
	"big_herta","oberon"]
signal closed
var _cd: CharacterData
var _id := ""
var _sheet: Texture2D
var _return: Button
var _form: Button
var _reach: String

static func sheet_for(id: String) -> Texture2D:
	if id in SkyActor.TOWER_CAST.values():
		var path:="res://assets/sky/cast/"+id+".png"
		return load(path) if ResourceLoader.exists(path) else null
	var index := IDS.find(id)
	if index < 0: return null
	return load(stand_path(id))

static func stand_path(id:String) -> String:
	return "res://assets/sky/profiles/stand_%02d.png" % (1+IDS.find(id)/2)

static func portrait_region(face:Vector3) -> Rect2:
	var span:=face.z*1.13
	var origin:=Vector2(face.x-span*.55,maxf(0,face.y-span*.31))
	return Rect2(origin/SHEET_SIDE,Vector2.ONE*span/SHEET_SIDE)

static func portrait_id(p:PlayerState) -> String:
	var id:=CharacterRegistry.id_for(p.character)
	if id=="mightgai" and p.gate_count>=8:return "mightgai_gate"
	if id.is_empty() and not p.character.portrait:
		return SkyActor.TOWER_CAST.get(CharacterRegistry.tower_id(p.character),"")
	return id

# 名册头像的裁切边缘淡入卡面。
static func feather(canvas: Control, tex: Texture2D, area: Rect2, region: Rect2, tint: Color, edges: Vector4) -> void:
	var x := [0.0,edges.x,1.0-edges.z,1.0]
	var y := [0.0,edges.y,1.0-edges.w,1.0]
	var dims := tex.get_size()
	for i in 3:
		for j in 3:
			if x[i]==x[i+1] or y[j]==y[j+1]: continue
			var points := PackedVector2Array()
			var uv := PackedVector2Array()
			var colors := PackedColorArray()
			for offset: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
				var col := i+offset.x
				var row := j+offset.y
				var p := Vector2(x[col],y[row])
				points.append(area.position+p*area.size)
				uv.append((region.position+p*region.size)/dims)
				colors.append(Color(tint,0) if col==0 or col==3 or row==0 or row==3 else tint)
			canvas.draw_polygon(points,colors,uv,tex)

# 两幅立绘之间的透明间隙并非总在图集正中。第五组的发带和裙摆各用一条分界线。
static func _slice(id: String, lower := false) -> Vector2:
	var split := 627.0
	if id in ["minato","xiye"]: split = 567 if lower else 616
	elif id in ["hashirama","caster"]: split = 607
	return Vector2(split,1254) if IDS.find(id)%2 else Vector2(0,split)

static func draw_actor(canvas: Control, tex: Texture2D, id: String, rect: Rect2, full := false) -> void:
	if not tex or not rect.has_area(): return
	var dims := Vector2.ONE*SHEET_SIDE
	var center := 940.5 if IDS.find(id)%2 else 313.5
	var unit := minf(rect.size.x/627.0,rect.size.y/(dims.y if full else 796.0))
	var bottom := minf(dims.y,rect.size.y/unit)
	var start := rect.get_center()-Vector2(center,bottom*.5)*unit
	var fade := bottom*.72
	var top := 0.0
	# 用原图透明边缘叠在场景里。半身下缘在出战区上方淡出，全身图保留到鞋底。
	var sections := [bottom] if full else [fade,bottom*.79,bottom*.93,bottom]
	if bottom>820 and id in ["minato","xiye"]:
		sections.append(820.0)
		sections.sort()
	for y in sections:
		if y<=top: continue
		var bounds := _slice(id,top>=820)
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for p in [Vector2(bounds.x,top),Vector2(bounds.y,top),Vector2(bounds.y,y),Vector2(bounds.x,y)]:
			points.append(start+p*unit)
			uv.append(p/dims)
			colors.append(Color(Color.WHITE,1.0 if full else 1.0-smoothstep(fade,bottom,p.y)))
		canvas.draw_polygon(points,colors,uv,tex)
		top = y

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_return = C.button(self,"查看技能",_draw_return)
	_return.pressed.connect(func(): closed.emit())
	_form = C.button(self,"八门形态",C.link.bind(C.Print.Icon.RESET))
	_form.pressed.connect(func(): _load("mightgai_gate" if _id=="mightgai" else "mightgai"))
	_form.focus_neighbor_bottom = _form.get_path_to(_return)
	resized.connect(_layout)
	_layout()

func _draw_return(b: Button) -> void:
	var hot := b.has_focus() or b.is_hovered()
	var frame := Rect2(2,4,b.size.x-4,b.size.y-9)
	C.flag(b,frame,C.accent() if hot else C.pigment())
	var ink := C.INK if hot else C.WHITE
	if b.has_focus(): StarStyle._edge(b.get_canvas_item(),C.slant(frame,8),C.WHITE,1.5)
	var y := b.size.y*.5+(2 if b.button_pressed else 0)
	C.Print.glyph(b,C.Print.Icon.BACK,Vector2(30,y),17,ink)
	b.draw_string(S.font(750),Vector2(45,y+5),b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)

func _layout() -> void:
	var x := roundf(size.x*.58+clampf((size.y-438)*.18,0,32))
	var base := minf(size.y-6,size.y*.5+195)
	S.place(_return,x,base-44,128,44)
	S.place(_form,x,base-89,128,44)
	queue_redraw()

func display(cd: CharacterData, reach: String) -> void:
	_cd = cd
	_reach = reach
	show()
	_load(CharacterRegistry.id_for(cd))

func _load(id: String) -> void:
	_id=id
	_sheet = sheet_for(_id)
	_form.visible = _id in ["mightgai","mightgai_gate"]
	_return.focus_neighbor_top = _return.get_path_to(_form) if _form.visible else NodePath()
	_form.text = "夏日形态" if _id=="mightgai_gate" else "八门形态"
	_form.accessibility_name = _form.text
	S.reveal(self,.18)
	queue_redraw()

func close() -> void:
	hide()
	_sheet=null
	_cd=null

func _draw() -> void:
	if not _sheet or not _cd: return
	# 高画幅在人物上方保留主景，给长发和远景轮廓留出间隔。
	var height := minf(522,size.y-12)
	var area := Rect2(38,size.y-height-9,size.x*.545,height)
	var h := minf(area.size.y,area.size.x*2)
	var feet := area.get_center()+Vector2(0,h*.479)
	# 圆窗在脚下的透视投影只留两段错开的印线，不围住人物。
	for side in [-1,1]:
		var arc := PackedVector2Array()
		for i in 25:
			arc.append(feet+Vector2.from_angle(.24+i*.091)*side*Vector2(h*.29,h*.031))
		draw_polyline(arc,C.accent() if side==1 else C.pigment(),1.6 if side==1 else 3.0,true)
	draw_set_transform(feet,0,Vector2(1,.082))
	for i in 7:
		draw_circle(Vector2.ZERO,h*(.24-i*.019),Color("#020a1a20"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_actor(self,_sheet,_id,area,true)
	var x := _return.position.x+5
	var w := size.x-x-16
	var top := maxf(10,size.y*.5-160)
	var available := (_form.position.y if _form.visible else _return.position.y)-top
	var parts := _cd.character_name.trim_suffix("）").split("（")
	var title := parts[0]
	var variant := parts[1] if parts.size()>1 else ""
	if _id=="mightgai_gate": variant="八门全开"
	var caption := _cd.grade+" 级   /   "+" / ".join(_cd.tags.slice(0,2))
	var ink := C.accent()
	draw_colored_polygon(C.slant(Rect2(x,top,11,16),4),ink)
	draw_string(S.font(750),Vector2(x+17,top+14),caption,HORIZONTAL_ALIGNMENT_LEFT,w-17,15,ink)
	var points := clampi(int((w-29)/title.length()),17,clampi(int(available*.14),23,38))
	var baseline := top+available*(.30 if not variant.is_empty() else .33)
	var letter_w := S.font(900).get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	var plate_w := minf(w+8,maxf(138,letter_w+36))
	draw_set_transform(Vector2(x-5,baseline),-.045)
	C.flag(self,Rect2(0,-points-2,plate_w,points+12),C.pigment(),11)
	var text_pos := Vector2((plate_w-letter_w)*.5,1)
	draw_string(S.font(900),text_pos+Vector2(2,2),title,HORIZONTAL_ALIGNMENT_LEFT,-1,points,C.INK)
	draw_string(S.font(900),text_pos,title,HORIZONTAL_ALIGNMENT_LEFT,-1,points,C.WHITE)
	draw_set_transform(Vector2.ZERO)
	if not variant.is_empty():
		var py := baseline+maxf(28,available*.14)
		draw_string(S.font(800),Vector2(x+4,py),variant,HORIZONTAL_ALIGNMENT_LEFT,w,16,ink)
	var sy := top+available*.52
	StarStyle._line(get_canvas_item(),Vector2(x,sy),Vector2(x+w,sy),ink,Color(ink,.18),1.5)
	var rows := [["生命",str(_cd.max_hp).trim_suffix(".0")],["普攻","%d 气" % _cd.skills[0].energy_cost],["射程",_reach]]
	for i in rows.size():
		var p := Vector2(x,sy+available*(.14+i*.122))
		draw_string(S.font(600),p,rows[i][0],HORIZONTAL_ALIGNMENT_LEFT,48,15,C.SOFT)
		draw_string(S.font(850),p+Vector2(50,0),rows[i][1],HORIZONTAL_ALIGNMENT_RIGHT,w-52,18,C.WHITE)
