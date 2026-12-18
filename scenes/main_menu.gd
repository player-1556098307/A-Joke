## 次元枢纽。入口保持原有节点名，布局跟随当前安全区。
extends Control

const S = preload("res://ui/sky_theme.gd")
const MODES := [
	["BtnPvE", "duel", "经典对战", "1–7 名 AI 对手", "res://scenes/character_select.tscn"],
	["BtnPvP", "party", "联机对战", "自由混战  /  2 对 2", "res://scenes/net/lobby.tscn"],
	["BtnTower", "tower", "慈悲尖塔", "单人或组队闯关", "res://scenes/tower/tower_select.tscn"]
]

var _stack := Control.new()
var _stars := Control.new()
var _settings := Button.new()
var _quit := Button.new()
var _buttons: Array[Button] = []
var _title := TextureRect.new()
var _brand: Label
var _version: Label
var _elapsed := 0.0

func _ready() -> void:
	if OS.has_feature("dedicated_server") or OS.get_cmdline_user_args().has("--server"):
		get_tree().change_scene_to_file.call_deferred("res://server/server_main.tscn")
		return
	S.backdrop(self,"res://assets/sky/atlas_land.png")
	add_child(_stars)
	_stars.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stars.mouse_filter = MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	add_child(_stack)
	_title.texture = preload("res://assets/sky/interface/celestial_title.png")
	_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	_stack.add_child(_title)
	_brand = S.label(_stack,"A  -  J  O  K  E",13,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_brand.add_theme_font_override("font",S.font(700,true))
	for i in MODES.size():
		_make_entry(i)
	for b in [_settings, _quit]:
		add_child(b)
		S.style_button(b,false,14,21)
		SkyGlyph.attach(b,"settings" if b == _settings else "power",S.IVORY,23).position = Vector2(10,10)
	_settings.name = "BtnSettings"
	_settings.tooltip_text = "设置"
	_settings.pressed.connect(func(): SceneManager.go_to("res://scenes/settings.tscn"))
	_quit.name = "BtnQuit"
	_quit.tooltip_text = "退出游戏"
	_quit.visible = not OS.has_feature("mobile") and not OS.has_feature("web")
	_quit.pressed.connect(func():
		Soundscape.stop_audio()
		get_tree().quit())
	_version = S.label(self,"v" + str(ProjectSettings.get_setting("application/config/version")),11,S.MIST)
	resized.connect(_layout)
	_layout()
	S.reveal(_title,.42)
	S.reveal(_brand,.42,.055)
	for i in _buttons.size():
		S.reveal(_buttons[i],.29,.09+i*.075)
	if OS.has_feature("web") and OS.has_feature("web_packs"):
		var selected := int(JavaScriptBridge.get_interface("window").ajoke.takeMode())
		if selected >= 0 and selected < MODES.size():
			SceneManager.go_to.call_deferred(MODES[selected][4])

func _make_entry(i: int) -> void:
	var item: Array = MODES[i]
	var b := ModePortal.new()
	b.name = item[0]
	b.configure(i,item[2],item[3])
	_buttons.append(b)
	_stack.add_child(b)
	b.mouse_entered.connect(_highlight.bind(i))
	b.focus_entered.connect(_highlight.bind(i))
	b.pressed.connect(SceneManager.go_to.bind(item[4]))

func _highlight(index: int) -> void:
	for i in _buttons.size():
		(_buttons[i] as ModePortal).active = i==index

func _layout() -> void:
	var safe := S.safe_area(size)
	var w := clampf(safe.size.x*.326,306,349)
	var left := safe.position.x+clampf(safe.size.x*.058,30,99)
	var h := 418.0
	S.place(_stack,left,safe.get_center().y-h*.5-6,w,h)
	S.place(_title,-10,-8,w+12,165)
	S.place(_brand,0,145,w,26)
	for i in MODES.size():
		S.place(_buttons[i],0,190+i*72,w,64)
	S.place(_settings,safe.end.x-(114 if _quit.visible else 62),safe.position.y+17,43,43)
	S.place(_quit,safe.end.x-62,safe.position.y+17,43,43)
	S.place(_version,left,safe.end.y-34,w,22)
	_stars.queue_redraw()

func _process(delta: float) -> void:
	if not _stars.is_inside_tree() or SettingsManager.reduced_fx:
		return
	var tick := int(_elapsed * 24)
	_elapsed += delta
	if int(_elapsed * 24) != tick:
		_stars.queue_redraw()

func _draw_stars() -> void:
	var c := _stack.position+Vector2(_stack.size.x*.5,158)
	for d in [Vector2.LEFT,Vector2.RIGHT]:
		var edge: Vector2 = c+d*(_stack.size.x*.43)
		_stars.draw_line(c+d*59,edge,Color("#ecc484b6"),1.0,true)
		S.compass(_stars,edge,4.5,S.GOLD)
	for i in 2:
		var mid := _stack.position+Vector2(30,258+72*i)
		_stars.draw_line(mid+Vector2(0,-9),mid+Vector2(0,9),Color("#e9c58aab"),1.2,true)
		S.compass(_stars,mid,3.5,S.GOLD)
	for i in 43:
		var t := _elapsed * (0.038 + (i % 5) * 0.006)
		var p := Vector2(fmod(0.43 + i * 0.618, 1.0), 1.0 - fmod(t+i*0.071,1.0))
		p.x = 0.37 + 0.65 * p.x + sin(i+t*5.0)*0.02
		var light := Color("#fff4c7")
		light.a = (0.52 + 0.42*sin(t * 14.0+i)) * sin(p.y*PI)
		if i % 6 == 0:
			S.compass(_stars,p * size,3.4,light,t)
		else:
			_stars.draw_circle(p*size,1.3,light)
