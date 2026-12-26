## 经典对战选人和固定阵容演练。
extends Control

const S = preload("res://ui/sky_theme.gd")
const C = preload("res://ui/menu/selection_style.gd")
const FEATURED := ["mightgai","emiya","hashirama","caster"]
const GRADES := ["","S","A","B","C"]

var selected_character: CharacterData
var ai_count := 3
var all_characters: Array[CharacterData] = []
var _featured: Array[CharacterData] = []
var _fixed := false
var _roster := SkyRoster.new()
var _grades := HBoxContainer.new()
var _details := CharacterPreview.new()
var _back: Button
var _title: Label
var _field: Panel
var _opponents: Label
var _hint: Label
var _minus: Button
var _plus: Button
var _counter: Label
var _start: Button
var _demo: Button
var _print := Control.new()

func _ready() -> void:
	S.menu_gamepad(self)
	for id in FEATURED:
		_featured.append(CharacterRegistry.get_character(id))
	all_characters.assign(_featured)
	for entry in CharacterRegistry.list():
		if not entry.resource in all_characters:
			all_characters.append(entry.resource)
	var stage := C.backdrop(self)
	_print.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_print)
	_print.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_print.draw.connect(_draw_print)
	_back = C.button(self,"返回",C.link.bind(C.Print.Icon.BACK))
	_back.name = "BtnBack"
	_back.pressed.connect(_go_back)
	_title = C.title(self,"经典对战")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.rotation_degrees = -3
	_demo = C.button(self,"四人演练",C.link.bind(C.Print.Icon.PLAYBACK))
	_demo.name = "Featured"
	_demo.pressed.connect(_toggle_demo)
	_field = C.field(self)
	_field.add_child(_grades)
	C.grade_bar(_grades,GRADES,_set_filter)
	_field.add_child(_roster)
	_roster.picked.connect(_select_character)
	_roster.populate(all_characters)
	_details.footer_height = 70
	add_child(_details)
	_details._gallery.visibility_changed.connect(stage.frame_art.bind(_details._gallery))
	_opponents = S.label(self,"AI 对手",17,C.WHITE,800)
	_hint = S.label(self,"",13,C.SOFT,550)
	_minus = C.button(self,"−",_draw_step)
	_plus = C.button(self,"+",_draw_step)
	_minus.accessibility_name = "减少 AI 对手"
	_plus.accessibility_name = "增加 AI 对手"
	_counter = S.label(self,"",26,C.INK,800,HORIZONTAL_ALIGNMENT_CENTER)
	_counter.add_theme_font_override("font",S.font(900))
	_minus.pressed.connect(_count.bind(-1))
	_plus.pressed.connect(_count.bind(1))
	_start = C.button(self,"开始对战",_draw_start)
	_start.name = "BtnStart"
	_start.pressed.connect(_on_start_pressed)
	resized.connect(_layout)
	_layout()
	_set_filter("")
	if not OS.has_feature("mobile"):
		_roster._items[selected_character].grab_focus()
	S.reveal(_field,.2)
	S.reveal(_details,.18)
	S.reveal(_start,.21)

func _layout() -> void:
	var safe := S.safe_area(size)
	var area := Vector2(minf(1196,safe.size.x-36),minf(688,safe.size.y-32))
	var origin := (safe.get_center()-area*.5).round()
	var x := origin.x
	var y := origin.y
	var w := roundf(area.x*.35)
	var d := area.x-w-8
	var panel := CharacterPreview.info_width(d)
	var h := area.y-_details.footer_height
	S.place(_back,x,y,66,44)
	var title_w := minf(w-168,180)
	S.place(_title,x+68+(w-168-title_w)*.5,y-2,title_w,49)
	_title.pivot_offset = _title.size*.5
	_title.add_theme_font_size_override("font_size",clampi(int((w-190)/4.25),22,30))
	S.place(_demo,x+w-98,y,98,44)
	S.place(_field,x,y+51,w,h-51)
	S.place(_grades,0,0,w,44)
	S.place(_roster,0,52,w,h-103)
	S.place(_details,x+w+8,y,d,area.y)
	var bottom := y+h+13
	S.place(_opponents,x+3,bottom+3,w-140,26)
	S.place(_hint,x+3,bottom+29,w-140,23)
	S.place(_minus,x+w-135,bottom+4,45,48)
	S.place(_counter,x+w-90,bottom+4,45,48)
	S.place(_plus,x+w-45,bottom+4,45,48)
	S.place(_start,x+area.x-panel,bottom,panel,57)
	_print.queue_redraw()

func _set_filter(g: String) -> void:
	var pool := _featured if _fixed else all_characters
	C.grade_filter(_grades,GRADES,g,pool)
	_roster.filter(g,pool)
	_count(0)

func _toggle_demo() -> void:
	_fixed = not _fixed
	_title.text = "四人演练" if _fixed else "经典对战"
	_demo.text = "自由选择" if _fixed else "四人演练"
	_demo.accessibility_name = _demo.text
	ai_count = 3
	_set_filter("")

func _count(delta: int) -> void:
	var high := mini(7,all_characters.size()-1)
	ai_count = 3 if _fixed else clampi(ai_count + delta,1,high)
	_hint.text = "固定阵容，另三人为 AI" if _fixed else "随机分配角色"
	_minus.disabled = _fixed or ai_count == 1
	_plus.disabled = _fixed or ai_count == high
	C.sync_focus([_minus,_plus],_demo if _fixed else (_plus if _minus.disabled else _minus))
	_counter.text = str(ai_count)
	_start.text = ("开始演练" if _fixed else "开始对战") + "   /   %d 人" % (ai_count + 1)
	_start.accessibility_name = _start.text
	_start.disabled = selected_character == null
	C.sync_focus([_start],_grades.get_child(0))
	_minus.focus_neighbor_right = _minus.get_path_to(_start if _plus.disabled else _plus)
	_plus.focus_neighbor_left = NodePath() if _minus.disabled else _plus.get_path_to(_minus)
	_plus.focus_neighbor_right = NodePath() if _start.disabled else _plus.get_path_to(_start)
	_start.focus_neighbor_left = NodePath() if _fixed else _start.get_path_to(_minus if _plus.disabled else _plus)
	_print.queue_redraw()

func _draw_print() -> void:
	var ink := C.accent()
	var title := _title.get_rect()
	var w := title.size.x
	_print.draw_set_transform(title.position+Vector2(0,w*.026),deg_to_rad(-3))
	_print.draw_colored_polygon(C.slant(Rect2(-2,4,w-8,45),11),ink)
	C.flag(_print,Rect2(3,-2,w-4,46),C.pigment(),10)
	_print.draw_line(Vector2(13,-1),Vector2(w*.58,-1),ink,2,true)
	_print.draw_set_transform(Vector2.ZERO)
	var bar := _minus.get_rect().merge(_plus.get_rect()).grow(-1)
	C.flag(_print,bar,Color(C.INK,.88))
	_print.draw_colored_polygon(C.slant(_counter.get_rect().grow_individual(3,-1,3,-1),8),Color(ink,.58 if _fixed else 1.0))
	_print.draw_line(bar.position+Vector2(8,0),bar.end-Vector2(0,bar.size.y),Color(ink,.85),1.5)

func _draw_step(b: Button) -> void:
	var hot := (b.has_focus() or b.is_hovered()) and not b.disabled
	var ink := C.accent() if hot else Color(C.WHITE,.35 if b.disabled else 1)
	var p := b.size*.5
	if hot: b.draw_colored_polygon(C.slant(Rect2(4,5,b.size.x-8,b.size.y-10)),Color(ink,.3 if b.button_pressed else .12))
	if b.has_focus(): StarStyle._edge(b.get_canvas_item(),C.slant(Rect2(4,5,b.size.x-8,b.size.y-10)),ink,1.6)
	if b.button_pressed: p.y+=1
	b.draw_line(p-Vector2(7,0),p+Vector2(7,0),ink,2.3)
	if b==_plus: b.draw_line(p-Vector2(0,7),p+Vector2(0,7),ink,2.3)

func _draw_start(b: Button) -> void:
	var w := b.size.x
	var y := b.size.y*.5
	var hot := (b.is_hovered() or b.has_focus()) and not b.disabled
	var fill := Color("#85909b") if b.disabled else C.accent().lerp(C.WHITE,.35 if hot else 0)
	var ink := Color(C.INK,.70 if b.disabled else 1.0)
	var face := C.slant(Rect2(1,1,w-2,2*y-5),9)
	b.draw_colored_polygon(Transform2D(0,Vector2(0,4))*face,Color("#081a20"))
	if b.get_draw_mode()==BaseButton.DRAW_PRESSED:
		b.draw_set_transform(Vector2(0,3))
		fill = fill.darkened(.14)
	b.draw_colored_polygon(face,fill)
	var stub := C.pigment() if not b.disabled else Color("#4b5c6b")
	b.draw_colored_polygon(C.slant(Rect2(w-103,1,102,2*y-5),9),stub)
	StarStyle._edge(b.get_canvas_item(),C.slant(Rect2(6,5,w-12,2*y-13),8),Color(ink,ink.a*.76),2 if hot else 1)
	if b.has_focus(): StarStyle._edge(b.get_canvas_item(),face,Color.WHITE,2)
	for i in 13:
		var x := 10+4*i
		b.draw_line(Vector2(x,b.size.y-9),Vector2(x+18,6),Color(ink,.13))
	b.draw_texture_rect_region(ModePortal.EMBLEMS,Rect2(23,y-20,40,38),Rect2(0,0,144,136),ink)
	b.draw_string(S.font(900),Vector2(0,y+6),b.text.get_slice(" ",0),HORIZONTAL_ALIGNMENT_CENTER,w-61,22,ink)
	b.draw_dashed_line(Vector2(w-94,6),Vector2(w-102,b.size.y-9),C.WHITE,1,4)
	b.draw_string(S.font(750),Vector2(w-89,y+5),"共 %d 人" % (ai_count+1),HORIZONTAL_ALIGNMENT_LEFT,-1,15,C.WHITE)
	C.Print.glyph(b,C.Print.Icon.PLAY,Vector2(w-25,y-1),15,C.WHITE)

func _go_back() -> void:
	SceneManager.go_to("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _details.close_art():
			_go_back()

func _select_character(cd: CharacterData) -> void:
	selected_character = cd
	_roster.select(cd)
	_details.display(cd)
	_details._skills.focus_neighbor_left = _details._skills.get_path_to(_roster._items[cd]) if cd else NodePath()
	_count(0)

func _on_start_pressed() -> void:
	if selected_character == null:
		return
	var pool: Array[CharacterData] = (_featured if _fixed else all_characters).duplicate()
	pool.erase(selected_character)
	if not _fixed:
		pool.shuffle()
	var players := [{"name":"玩家", "is_human":true, "character":selected_character}]
	for ai_char in pool.slice(0,ai_count):
		players.append({"name":"AI-" + ai_char.character_name, "is_human":false, "character":ai_char})
	SceneManager.last_game_config = {"players":players, "allow_watch":true, "debug_force_scissors":OS.get_cmdline_user_args().has("--force-scissors")}
	if _fixed: SceneManager.last_game_config["rehearsal"] = true
	SceneManager.go_to("res://scenes/main.tscn")
