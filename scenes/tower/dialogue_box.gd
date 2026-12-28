## DialogueBox — 通用剧情对话控件
## 可内嵌到任何场景中，支持：打字机效果、分支选项、多角色头像、旁白模式
## 用法：add_child(DialogueBox.new()) → start(dialogue_data) → 连接 dialogue_finished 信号
class_name DialogueBox
extends Control

signal dialogue_finished
signal line_shown(speaker: String, text: String, line_index: int)
signal choice_made(choice_index: int)

const S = preload("res://ui/sky_theme.gd")

## ---- 打字机配置 ----
var typewriter_speed: float = 0.04  ## 每字间隔秒数
var _typewriter_timer: float = 0.0
var _typewriter_char_index: int = 0
var _typewriter_full_text: String = ""
var _typewriter_active: bool = false

## ---- 对话数据 ----
var _lines: Array[Dictionary] = []  ## [{speaker, text, portrait, choices}]
var _index: int = -1
var _is_active: bool = false

## ---- UI引用 ----
var _bg: ColorRect
var _name_bar: Panel
var _name_label: Label
var _dialogue_panel: Panel
var _dialogue_label: RichTextLabel
var _hint_label: Label
var _portrait_rect: TextureRect
var _choices_container: VBoxContainer
var _skip_btn: Button

## ---- 选项回调 ----
var _choice_callback: Callable = Callable()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_build_ui()
	_hide_all()
	visibility_changed.connect(func():
		if not is_visible_in_tree(): Soundscape.end_dialogue(self))

func _exit_tree() -> void:
	Soundscape.end_dialogue(self)

func _process(delta: float) -> void:
	if not _typewriter_active:
		return
	_typewriter_timer += delta*SettingsManager.anim_speed
	while _typewriter_timer >= typewriter_speed and _typewriter_char_index < _typewriter_full_text.length():
		_typewriter_timer -= typewriter_speed
		_typewriter_char_index += 1
		_dialogue_label.visible_characters = _typewriter_char_index
	if _typewriter_char_index >= _typewriter_full_text.length():
		_typewriter_active = false
		_dialogue_label.visible_characters = -1
		_on_line_complete()

# ============================================================
#  公开API
# ============================================================

## 开始对话，dialogue_data 格式：
## { "speaker": "名字", "lines": [
##     { "text": "台词", "speaker": "可选覆盖", "portrait": "可选路径", "voice": "语音文件名（不含扩展名）" },
##     { "text": "带选项", "choices": [{ "label": "选项1" }, { "label": "选项2" }] },
##   ]
## }
func start(data: Dictionary) -> void:
	_typewriter_active = false
	_lines.clear()
	var speaker_name: String = data.get("speaker", "")
	for line_data: Dictionary in data.get("lines", []):
		var voice: String = line_data.get("voice", "")
		if SettingsManager.short_keeper_voice:
			voice = line_data.get("short_voice", voice)
		if SettingsManager.sage_voice_ja:
			voice = line_data.get("voice_ja", voice)
		var entry: Dictionary = {
			"voice": voice,
			"speaker": line_data.get("speaker", speaker_name),
			"text": line_data.get("text", ""),
			"portrait": line_data.get("portrait", ""),
			"choices": line_data.get("choices", []),
		}
		_lines.append(entry)
	if _lines.is_empty():
		force_finish()
		return
	_index = -1
	_is_active = true
	_show_all_ui()
	_advance()

## 带回调的选项选择
func set_choice_callback(cb: Callable) -> void:
	_choice_callback = cb

func is_active() -> bool:
	return _is_active

func force_finish() -> void:
	_typewriter_active = false
	_is_active = false
	_hide_all()
	dialogue_finished.emit()

# ============================================================
#  内部逻辑
# ============================================================

func _advance() -> void:
	if _typewriter_active:
		# 打字机进行中 → 立即显示全文
		_typewriter_active = false
		_dialogue_label.visible_characters = -1
		_on_line_complete()
		return

	_index += 1
	if _index >= _lines.size():
		_is_active = false
		_hide_all()
		dialogue_finished.emit()
		return

	var entry: Dictionary = _lines[_index]
	_show_entry(entry)
	Soundscape.dialogue_line(self, entry.voice)
	line_shown.emit(entry.get("speaker", ""), entry.get("text", ""), _index)

func _show_entry(entry: Dictionary) -> void:
	var spk: String = entry.get("speaker", "")
	var txt: String = entry.get("text", "")
	var portrait_path: String = entry.get("portrait", "")

	# 名牌
	if spk.is_empty():
		_name_bar.visible = false
	else:
		_name_bar.visible = true
		_name_label.text = spk

	# 头像
	if portrait_path.is_empty():
		_portrait_rect.visible = false
	else:
		var tex: Texture2D = load(portrait_path) as Texture2D
		if tex != null:
			_portrait_rect.texture = tex
			_portrait_rect.visible = true
		else:
			_portrait_rect.visible = false

	# 打字机效果
	_dialogue_label.visible_characters = 0
	_dialogue_label.text = txt
	_typewriter_full_text = txt
	_typewriter_char_index = 0
	_typewriter_timer = 0.0
	_typewriter_active = true

	# 清除旧选项
	_clear_choices()
	_hint_label.visible = true

func _on_line_complete() -> void:
	var entry: Dictionary = _lines[_index]
	var choices: Array = entry.get("choices", [])
	if choices.size() > 0:
		_hint_label.visible = false
		_show_choices(choices)
	else:
		_hint_label.visible = true

func _show_choices(choices: Array) -> void:
	_clear_choices()
	_choices_container.visible = true
	for i in range(choices.size()):
		var choice_data: Dictionary = choices[i]
		var label: String = choice_data.get("label", "...")
		var btn := S.button(_choices_container,label,false,15)
		S.button_surface(btn,S.Plate.Kind.SLOT,false,15)
		S.reveal(btn,.18,i*.04)
		btn.custom_minimum_size.y = 44
		var idx := i
		btn.pressed.connect(func(): _on_choice_selected(idx, choices))


func _on_choice_selected(idx: int, choices: Array) -> void:
	_clear_choices()
	choice_made.emit(idx)
	if _choice_callback.is_valid():
		_choice_callback.call(idx)
	# 选择后自动推进
	_advance()

func _clear_choices() -> void:
	for child in _choices_container.get_children():
		child.queue_free()
	_choices_container.visible = false

func _gui_input(event: InputEvent) -> void:
	if not _is_active or _choices_container.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_advance()

func _input(event: InputEvent) -> void:
	if _is_active and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER and not _choices_container.visible:
			get_viewport().set_input_as_handled()
			_advance()
		elif event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			force_finish()

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color("#05091a38")
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_bg)
	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_portrait_rect)
	_dialogue_panel = S.frame(self,true)
	_dialogue_label = RichTextLabel.new()
	_dialogue_panel.add_child(_dialogue_label)
	_dialogue_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,20)
	_dialogue_label.offset_top = 24
	_dialogue_label.offset_bottom = -34
	_dialogue_label.add_theme_font_override("normal_font",S.font(500))
	_dialogue_label.add_theme_font_size_override("normal_font_size",17)
	_dialogue_label.add_theme_color_override("default_color",S.IVORY)
	_dialogue_label.bbcode_enabled = false
	_dialogue_label.scroll_following = true
	_dialogue_label.mouse_filter = MOUSE_FILTER_IGNORE
	_name_bar = Panel.new()
	_name_bar.add_theme_stylebox_override("panel",S.plate(S.Plate.Kind.SLOT,true))
	_name_bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_name_bar)
	_name_label = S.label(_name_bar,"",15,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_name_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_choices_container = VBoxContainer.new()
	_choices_container.visible = false
	_choices_container.alignment = BoxContainer.ALIGNMENT_END
	_choices_container.add_theme_constant_override("separation",7)
	add_child(_choices_container)
	_hint_label = S.label(self,"点击继续   ▸",13,S.GOLD,600,HORIZONTAL_ALIGNMENT_RIGHT)
	_skip_btn = S.button(self,"跳过   ▸",false,14)
	_skip_btn.pressed.connect(force_finish)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var r := S.safe_area(size).grow(-17)
	var w := minf(828,r.size.x*0.91)
	var x := r.get_center().x-w*.5
	var h := clampf(r.size.y*.337,172,218)
	var y := r.end.y-h
	S.place(_portrait_rect,x+4,y-168,131,165)
	S.place(_dialogue_panel,x,y,w,h)
	S.place(_name_bar,x+20,y-19,209,36)
	S.place(_hint_label,x+w-160,r.end.y-31,140,24)
	S.place(_skip_btn,r.end.x-103,r.position.y,103,42)
	S.place(_choices_container,r.get_center().x-220,r.position.y+60,440,y-r.position.y-93)

func _hide_all() -> void:
	Soundscape.end_dialogue(self)
	visible = false
	_bg.visible = false
	_name_bar.visible = false
	_dialogue_panel.visible = false
	_hint_label.visible = false
	_portrait_rect.visible = false
	_choices_container.visible = false
	_skip_btn.visible = false

func _show_all_ui() -> void:
	visible = true
	_bg.visible = true
	_name_bar.visible = true
	_dialogue_panel.visible = true
	_skip_btn.visible = true
	_hint_label.visible = true
