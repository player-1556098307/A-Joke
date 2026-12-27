## 战报只读已公布事件。角色名、席位和形态在写入那一刻固定，不回查后来换人的座位。
extends PanelContainer

const S = preload("res://ui/sky_theme.gd")
const Ink = preload("res://ui/mofeng.gd")
const Print = preload("res://ui/battle_print.gd")
const Tags = preload("res://ui/four_tags.gd")
const MARKS = preload("res://assets/sky/court/record_marks.svg")
enum Mark { HIT, HEAL, ENERGY, WIN, KO, BLOCK, EFFECT, ARROW }
const TONES := [Color("#ff896e"),Ink.JADE,Ink.GOLD,Ink.GOLD,Color("#ff785e"),Ink.JADE,Color("#c9b5ff")]
const QUIET := Color("#b6c5dc")
const RULE := Color("#b7cef624")

var _entry: Dictionary
var _detail: Label
var _main: Button
var _combined := false

static func _person(pid:int) -> Dictionary:
	var p := GameManager.get_player(pid) if pid>=0 else null
	if not p or not p.character:return {}
	var id := CharacterRegistry.id_for(p.character)
	if id=="mightgai" and p.gate_count>=8:id="mightgai_gate"
	return {"seat":pid+1,"name":CharacterRegistry.short_name(p.character),"id":id,"art":p.character.portrait}

static func action(pid:int,move:String,mark:int,result:String,target:=-1,hand:=0) -> Dictionary:
	var actor:=_person(pid)
	var other:=_person(target) if target!=pid else {}
	if not actor or (target>=0 and target!=pid and not other):return {}
	return {"actor":actor,"other":other,"move":move,"mark":mark,"result":result,"hand":hand}

static func damage(amount:float) -> String:
	return "−"+str(amount).trim_suffix(".0") if amount>0 else "0"

static func status(pid:int,field:String,result:String) -> Dictionary:
	for rule:Dictionary in Tags.schema.items:
		if rule.field!=field:continue
		var event:=action(pid,rule.label,Mark.EFFECT,result)
		if event:
			event.sigil=rule.icon
			event.tint=Color(Tags.schema.colors[rule.tone])
		return event
	return {}

# 黑白配只汇总已揭晓的选择。点开仍能按号位分清同名角色。
static func palms(choices:Dictionary,winners:Array[int],tie:bool) -> Dictionary:
	if choices.is_empty():return {}
	var faces:=PackedStringArray()
	var backs:=PackedStringArray()
	for pid in choices:
		var person:=_person(int(pid))
		if not person:return {}
		var who:="%d 号%s"%[person.seat,person.name]
		if choices[pid]:faces.append(who)
		else:backs.append(who)
	var extra:=""
	if faces:extra+="\n手心　"+"、".join(faces)
	if backs:extra+="\n手背　"+"、".join(backs)
	if winners.size()==1 and not tie:
		var event:=action(winners[0],"手心手背",Mark.WIN,"单独晋级")
		if event:
			event.extra=extra
			if choices.has(winners[0]):event.revealed=4 if choices[winners[0]] else 5
		return event
	return {"palms":[faces.size(),backs.size()],"extra":extra,"result":"重选" if tie else "%d人晋级"%winners.size()}

func setup(entry:Dictionary) -> void:
	_entry=entry
	size_flags_horizontal=SIZE_EXPAND_FILL
	size_flags_vertical=SIZE_SHRINK_BEGIN
	mouse_filter=MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var text:String=entry.text
	for d in entry.details:text+="\n"+str(d)
	text+=entry.art.get("extra","")
	if entry.art.get("round_header",false):
		custom_minimum_size.y=28
		return
	if entry.art.is_empty() or entry.art.has("palm_prompt") or entry.art.has("palm_count"):
		var line:=S.wrapped_label(self,text,13,QUIET,600)
		line.custom_minimum_size.y=28
		line.text=text.trim_prefix("── ").trim_suffix(" ──")
		return
	var body:=VBoxContainer.new()
	body.mouse_filter=MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation",0)
	add_child(body)
	_main=Button.new()
	_main.custom_minimum_size.y=35 if entry.art.get("hand",0) else 42
	_main.focus_mode=FOCUS_NONE
	_main.toggle_mode=true
	_main.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_main.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	_main.accessibility_name=text
	S.clear_button_surface(_main)
	body.add_child(_main)
	_detail=S.wrapped_label(body,text,13,QUIET)
	_detail.hide()
	_main.draw.connect(_paint_event)
	_main.toggled.connect(_expand)

# 相邻的阶段通知和判胜结果可以合读。两条原文仍在队列中，换筛选或裁剪后可单独显示。
func combine(next:Dictionary) -> bool:
	var art:Dictionary=_entry.art
	if art.has("palm_prompt") and next.art.has("palm_count"):
		get_child(0).text="手心手背　·　%d 人"%next.art.palm_count
		return true
	if not art.has("revealed") or not next.art.get("resolved",false):return false
	if art.actor.seat!=next.art.actor.seat:return false
	_combined=true
	_detail.text+="\n"+next.text
	_main.accessibility_name=_detail.text
	_main.queue_redraw()
	return true

func _expand(open:bool) -> void:
	_detail.visible=open
	if open:
		# 先等折叠行和外层 VBox 重新排版，再把最后一行的完整原文滚进可视区。
		await get_tree().process_frame
		if not is_inside_tree() or not _detail.visible:return
		var scroll:=get_parent().get_parent() as ScrollContainer
		scroll.ensure_control_visible.call_deferred(self)

func _draw() -> void:
	if _entry.art.get("round_header",false):
		var text:String=_entry.text
		var width:=S.font(850).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		draw_colored_polygon(Print.slant(Rect2(2,7,7,14),3),Ink.GOLD)
		Print.label(self,text,Rect2(14,0,width,28),14,Ink.GOLD,850)
		draw_line(Vector2(width+24,14),Vector2(size.x-3,14),Color("#e1c89363"))

func _mark(id:int,x:float,y:float,side:float) -> void:
	var cell:=MARKS.get_size()/Vector2(4,2)
	_main.draw_texture_rect_region(MARKS,Rect2(x,y-side*.5,side,side),Rect2(Vector2(id%4,id/4)*cell,cell))

func _actor(person:Dictionary,x:float,y:float,w:float,muted:bool) -> void:
	# 战报默认收起，打开后才为可见行读取与角色名牌相同的半身原画。
	if not person.has("crop"):
		var sheet:=ProfileArt.sheet_for(person.id)
		person.crop=Rect2(0,0,1,1)
		if sheet:
			var face:Vector3=SkyRoster.PortraitTile.FACES.get(person.id,Vector3(904,250,448))
			var span:=face.z*1.13
			var origin:=Vector2(face.x-span*.55,maxf(0,face.y-span*.31))
			person.crop=Rect2(origin/sheet.get_size(),Vector2.ONE*span/sheet.get_size())
			person.art=sheet
	var center:=Vector2(x+15,y)
	var radius:=12. if muted else 14.
	_main.draw_circle(center,radius+1,Color("#465c82"),true,-1,true)
	if person.art:BattleOrb.round_art(_main,person.art,center,radius,person.crop)
	var tab:=Rect2(x+19,y+3,14,12)
	_main.draw_colored_polygon(Print.slant(tab,2),Color("#10182d"))
	Print.label(_main,str(person.seat),tab,10,QUIET)
	var font:=S.font(700 if muted else 850)
	var points:=clampi(floori((w-36)/maxi(1,person.name.length())),10,14)
	_main.draw_string(font,Vector2(x+36,y+5),person.name,HORIZONTAL_ALIGNMENT_LEFT,w-36,points,QUIET if muted else Ink.PAPER)

func _paint_event() -> void:
	var art:Dictionary=_entry.art
	var w:=_main.size.x
	var y:=_main.size.y*.5
	if _main.button_pressed or _main.is_hovered():
		_main.draw_rect(Rect2(Vector2.ZERO,_main.size),Color("#233452"))
	_main.draw_line(Vector2(0,y*2-1),Vector2(w,y*2-1),RULE)
	var d:=Vector2(3,2 if not _main.button_pressed else -2)
	_main.draw_polyline(PackedVector2Array([Vector2(w-9,y)-d,Vector2(w-9,y+d.y),Vector2(w-6,y-d.y)]),Color("#8799b3"),1.4,true)
	if art.has("palms"):
		for i in 2:
			var start:=i*131.
			_main.draw_texture_rect(S.hand(i+4),Rect2(start,y-15,30,30),false)
			Print.label(_main,("手心" if i==0 else "手背")+" ×%d"%art.palms[i],Rect2(start+30,0,81,y*2),14,QUIET)
		Print.label(_main,art.result,Rect2(w-105,0,87,y*2),16,Ink.GOLD)
		return
	var hand:int=art.hand
	var tint:Color=QUIET if hand else art.get("tint",TONES[art.mark])
	var actor_w:=minf(104.,w*.26)
	var result_w:=105.
	var target_x:=w-result_w-actor_w
	_actor(art.actor,1,y,actor_w,hand>0)
	var label_end:=w-result_w-4.
	if not art.other.is_empty():
		_actor(art.other,target_x,y,actor_w,false)
		_mark(Mark.ARROW,target_x-21,y,18)
		label_end=target_x-24
	var box:=Rect2(actor_w+2,0,label_end-actor_w-3,y*2)
	if art.has("revealed"):
		_main.draw_texture_rect(S.hand(art.revealed),Rect2(box.get_center().x-65,y-15,30,30),false)
	var verb:String="单独晋级" if _combined else art.move
	var font:=S.font(650)
	if font.get_string_size(verb,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x>box.size.x:
		verb=verb.left(maxi(1,int(box.size.x/13)-1))+"…"
	Print.label(_main,verb,box,13,QUIET,650)
	var icon_x:=w-result_w+3.
	if hand:
		_main.draw_texture_rect(S.hand(hand),Rect2(icon_x-5,y-16,32,32),false)
	elif art.has("sigil"):
		_main.draw_texture_rect_region(Tags.SIGILS,Rect2(icon_x,y-11,22,22),Tags.icon_cell(art.sigil))
	else:
		_mark(art.mark,icon_x,y,21)
	var result:String="行动权" if _combined else art.result
	var points:=14 if hand else (18 if art.mark in [Mark.HIT,Mark.HEAL,Mark.ENERGY] else 16)
	var number:=S.font(900)
	while points>11 and number.get_string_size(result,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x>54.:points-=1
	_main.draw_string(number,Vector2(icon_x+25,y+roundf(points*.35)),result,HORIZONTAL_ALIGNMENT_RIGHT,54,points,tint)
