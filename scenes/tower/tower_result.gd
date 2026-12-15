## 尖塔整局战报。联机使用服务器逐层累积的数据。
extends Control

const S = preload("res://ui/sky_theme.gd")
var _main: Panel
var _again: Button
var _home: Button
var _result := {}

func _ready() -> void:
	_result = SceneManager.pending_game_result
	var won: bool = _result.get("tower_victory",false)
	var floor_num: int = _result.get("floors_cleared",TowerManager.MAX_FLOORS) if won else _result.get("failed_floor",1)
	S.backdrop(self,"res://assets/sky/tower_entry.png",Color("#93778c"))
	_main = S.frame(self,true)
	S.reveal(_main,.28)
	var body := VBoxContainer.new()
	_main.add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,22)
	body.add_theme_constant_override("separation",13)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",22)
	body.add_child(header)
	SkillArt.framed(header,SkillArt._cell(SkillArt.DIR+"blessing_end.png",2 if won else 3,2,2),106)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(info)
	S.label(info,"慈悲尖塔   /   %d 层   ·   累计阵亡 %d 次" % [floor_num,SceneManager.tower_death_count],14,S.MIST)
	S.label(info,"征服尖塔" if won else "第 %d 层  ·  挑战结束" % floor_num,28,S.GOLD if won else S.RUBY,800)
	var summary := "你是第一百零七人中，第一个走出来的人。" if won else "守层者   " + str(_result.get("enemy_name",""))
	S.label(info,summary,15,S.IVORY,600)
	var line := HBoxContainer.new()
	body.add_child(line)
	for i in TowerManager.MAX_FLOORS:
		var cleared := won or i<floor_num-1
		var mark := S.label(line,str(i+1),13,S.GOLD if cleared else (S.RUBY if i==floor_num-1 else S.MIST),700,HORIZONTAL_ALIGNMENT_CENTER)
		mark.custom_minimum_size.y = 29
		mark.size_flags_horizontal = SIZE_EXPAND_FILL
		mark.add_theme_stylebox_override("normal",S.plate(S.Plate.Kind.TAB,cleared))
		S.reveal(mark,.18,.055+i*.033)
	var cols := HBoxContainer.new()
	body.add_child(cols)
	_row(cols,["成员","猜拳获胜","伤害","承伤","抵挡","治疗"],S.GOLD)
	for p in _result.get("tower_stats",[]):
		var row := HBoxContainer.new()
		body.add_child(row)
		var cells := [p.char_name]
		for key in ["win_count","damage_dealt","damage_taken","damage_blocked","healing"]:
			cells.append(str(p[key]).trim_suffix(".0"))
		_row(row,cells,S.IVORY if p.is_human else S.MIST)
	if not won:
		var quotes := ["塔会记住你怕什么。你越怕，它越往下长。","每个死人都说下次能行。","你欠这塔的次数，还没还清。"]
		S.label(body,quotes[SceneManager.tower_death_count%3],14,S.MIST,500,HORIZONTAL_ALIGNMENT_CENTER)
	_again = S.button(self,"重新组队",true,17)
	_home = S.button(self,"返回主菜单")
	_home.pressed.connect(_leave.bind("main_menu"))
	_again.pressed.connect(_leave.bind("tower/tower_select"))
	resized.connect(_layout)
	_layout()

func _row(row: HBoxContainer, cells: Array, color: Color) -> void:
	for i in cells.size():
		var cell := S.label(row,cells[i],15,color,600,HORIZONTAL_ALIGNMENT_LEFT if i==0 else HORIZONTAL_ALIGNMENT_CENTER)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = 2.5 if i==0 else 1.0
		cell.custom_minimum_size.y = 25

func _layout() -> void:
	var r := S.safe_area(size)
	var c := r.get_center()
	var w := minf(824,r.size.x-56)
	S.place(_main,c.x-w/2,c.y-233,w,390)
	S.place(_home,c.x-208,c.y+176,192,49)
	S.place(_again,c.x+16,c.y+176,192,49)

func _leave(path: String) -> void:
	if SceneManager.last_game_config.get("is_network",false):
		NetworkManager.disconnect_from_game()
	SceneManager.last_game_config = {}
	SceneManager.go_to("res://scenes/"+path+".tscn")
