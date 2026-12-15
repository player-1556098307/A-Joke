## 经典对战选人和固定阵容演练。
extends Control

const S = preload("res://ui/sky_theme.gd")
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
var _hint: Label
var _minus: Button
var _plus: Button
var _counter: Label
var _start: Button
var _demo: Button

func _ready() -> void:
	for id in FEATURED:
		_featured.append(CharacterRegistry.get_character(id))
	all_characters.assign(_featured)
	for entry in CharacterRegistry.list():
		if not entry.resource in all_characters:
			all_characters.append(entry.resource)
	S.backdrop(self,"res://assets/sky/atlas_land.png",Color("#667d97"))
	_back = S.button(self,"← 返回")
	_back.name = "BtnBack"
	_back.pressed.connect(func(): SceneManager.go_to("res://scenes/main_menu.tscn"))
	_title = S.label(self,"经典对战  /  选择角色",21,S.IVORY,700)
	_demo = S.button(self,"四人演练")
	_demo.name = "Featured"
	_demo.tooltip_text = "从四名演练角色中选一名，其余三名由 AI 操作"
	_demo.pressed.connect(_toggle_demo)
	_field = S.frame(self)
	_field.add_child(_grades)
	_grades.add_theme_constant_override("separation",6)
	for g in GRADES:
		var b := S.button(_grades, "全部" if g == "" else g + " 级",false,14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(_set_filter.bind(g))
	_field.add_child(_roster)
	_roster.picked.connect(_select_character)
	_roster.populate(all_characters)
	add_child(_details)
	_hint = S.label(self,"",15,S.IVORY,600)
	_minus = S.button(self,"−",false,23)
	_plus = S.button(self,"+",false,21)
	S.button_surface(_plus,S.Plate.Kind.ROUND,false,22)
	S.button_surface(_minus,S.Plate.Kind.ROUND,false,22)
	_counter = S.label(self,"",20,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_minus.pressed.connect(_count.bind(-1))
	_plus.pressed.connect(_count.bind(1))
	_start = S.button(self,"开始对战",true,18)
	_start.name = "BtnStart"
	_start.pressed.connect(_on_start_pressed)
	resized.connect(_layout)
	_layout()
	_set_filter("")
	S.reveal(_field,.2)
	S.reveal(_start,.21,.042)

func _layout() -> void:
	var r := S.safe_area(size).grow(-16)
	var w := clampf(r.size.x * 0.5,360,665)
	var d := r.size.x - w - 14
	var h := r.size.y - 114
	S.place(_back,r.position.x,r.position.y,77,40)
	S.place(_title,r.position.x+97,r.position.y,w,40)
	S.place(_demo,r.end.x-129,r.position.y,129,40)
	S.place(_field,r.position.x,r.position.y+52,w,h)
	S.place(_grades,12,12,w-24,37)
	S.place(_roster,12,59,w-24,h-68)
	S.place(_details,r.position.x+w+14,r.position.y+52,d,h)
	var bottom := r.end.y-48
	S.place(_hint,r.position.x+3,bottom,w-159,48)
	S.place(_minus,r.position.x+w-142,bottom,45,46)
	S.place(_counter,r.position.x+w-97,bottom,52,46)
	S.place(_plus,r.position.x+w-45,bottom,45,46)
	S.place(_start,r.end.x-d,bottom,d,48)

func _set_filter(g: String) -> void:
	var pool := _featured if _fixed else all_characters
	for i in GRADES.size():
		var b: Button = _grades.get_child(i)
		var grade: String = GRADES[i]
		var has_char := grade == ""
		for c in pool:
			if (c.grade if c.grade != "" else "C") == grade:
				has_char = true
		b.disabled = not has_char
		S.tab(b,g==grade,15)
	_roster.filter(g,pool)
	_count(0)

func _toggle_demo() -> void:
	_fixed = not _fixed
	_demo.text = "返回自由选择" if _fixed else "四人演练"
	S.style_button(_demo,_fixed)
	ai_count = 3
	_set_filter("")

func _count(delta: int) -> void:
	var high := mini(7,all_characters.size()-1)
	ai_count = clampi(ai_count + delta,1,high)
	_hint.text = "固定阵容  ·  其余三人由 AI 操作" if _fixed else "AI 对手     ·     随机分配角色"
	_minus.disabled = _fixed or ai_count == 1
	_plus.disabled = _fixed or ai_count == high
	_counter.text = str(ai_count)
	_start.text = ("开始演练" if _fixed else "开始对战") + "   /   %d 人" % (ai_count + 1)
	_start.disabled = selected_character == null

func _select_character(cd: CharacterData) -> void:
	selected_character = cd
	_roster.select(cd)
	_details.display(cd)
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
	SceneManager.go_to("res://scenes/main.tscn")
