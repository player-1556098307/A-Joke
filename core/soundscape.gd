## 音乐、音效、环境与语音分别可调。演出速度不会改变音乐或服务器时钟。
extends Node

const BUSES := {"music":"Music","effects":"SFX","ambience":"Ambience"}
const TRACKS := {
	"main":"arena","tower_battle":"spire","tower_select":"spire","tower_gate":"spire",
	"tower_result":"spire"
}
const INTRO := {"战士":"准备好了！","射手":"我来掩护。","坦克":"跟紧我。","法师":"交给我吧。","刺客":"时机已到。"}
var current := ""
var _bed: AudioStreamPlayer
var _pulse: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _rise: Tween
var _pressure := -1
var _last_tick := 0
var _last_line := 0
var _voices := PackedStringArray()
var _enabled := false

func _ready() -> void:
	for bus in BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.get_bus_count()-1,bus)
	apply_levels()
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server"):
		return
	_enabled = true
	get_tree().node_added.connect(_hook_control)
	get_tree().scene_changed.connect(_on_scene)
	GameManager.phase_changed.connect(_phase)
	GameManager.round_resolved.connect(func(_r): SFXManager.play("reveal"))

func _hook_control(node: Node) -> void:
	if not node is BaseButton:
		return
	var b := node as BaseButton
	b.button_down.connect(func():
		if not b.disabled:
			SFXManager.play("ui_back" if b.text in ["返回","取消","关闭","跳过"] else "ui_click"))
	if not OS.has_feature("mobile"):
		b.mouse_entered.connect(func():
			var now := Time.get_ticks_msec()
			if not b.disabled and now-_last_tick > 120:
				_last_tick = now
				SFXManager.play("ui_tick"))

func _phase(phase: BattleSession.GamePhase) -> void:
	if phase == BattleSession.GamePhase.GESTURE_INPUT:
		update_pressure()

func _on_scene() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var key := scene.scene_file_path.get_file().get_basename()
	select(TRACKS.get(key,"crossing"))
	if key in ["main","tower_battle"]:
		update_pressure()

func apply_levels() -> void:
	for key in BUSES:
		var idx := AudioServer.get_bus_index(BUSES[key])
		var volume: float = SettingsManager.volumes[key]
		AudioServer.set_bus_mute(idx,volume <= 0.001 or (key == "effects" and not SettingsManager.sfx_enabled))
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(.001,volume)))
	if _enabled and SettingsManager.volumes.voice <= 0 and not _voices.is_empty():
		DisplayServer.tts_stop()

func _loop(name_: String, bus: String, gain: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = gain
	add_child(p)
	if OS.has_feature("web") and OS.has_feature("web_packs"):
		_web_music(p, name_)
		return p
	var audio := load("res://assets/audio/score/%s.ogg" % name_) as AudioStreamOggVorbis
	audio.loop = true
	p.stream = audio
	p.play()
	return p

## 网页端切场景时再取音乐。随播放器释放请求，避免旧场景的音乐晚到。
func _web_music(p: AudioStreamPlayer, track: String) -> void:
	var request := HTTPRequest.new()
	p.add_child(request)
	var base: String = JavaScriptBridge.get_interface("document").baseURI
	if request.request(base + track + ".ogg") != OK:
		return
	var response: Array = await request.request_completed
	request.queue_free()
	if response[1] != 200 or not current:
		return
	var audio := AudioStreamOggVorbis.load_from_buffer(response[3])
	if audio:
		audio.loop = true
		p.stream = audio
		p.play()

func select(track: String) -> void:
	duck_boss(false)
	if current == track or not _enabled:
		return
	current = track
	if _rise:
		_rise.kill()
	for p in [_bed,_pulse,_wind]:
		if is_instance_valid(p):
			var fade: Tween = p.create_tween()
			fade.tween_property(p,"volume_db",-58.0,0.64)
			fade.tween_callback(p.queue_free)
	_bed = _loop(track,"Music",-21.0)
	_bed.create_tween().tween_property(_bed,"volume_db",-4.5,1.05)
	_pulse = null
	if track in ["arena","spire"]:
		_pulse = _loop(track+"_rise","Music",-36.0)
	_wind = _loop("hall" if track == "spire" else "breeze","Ambience",-11.0)
	_pressure = -1

func stop_audio() -> void:
	if _rise: _rise.kill()
	for stream in get_children():
		if stream is AudioStreamPlayer:
			stream.stop()
			stream.stream = null
	current = ""

func _exit_tree() -> void:
	stop_audio()

func duck_boss(on: bool) -> void:
	if _bed:
		_bed.stream_paused = on
	if _pulse:
		_pulse.stream_paused = on

func update_pressure() -> void:
	if _pulse == null:
		return
	var living := GameManager.get_alive_players()
	if living.is_empty():
		return
	var tier := 0
	for p in living:
		if p.is_zeus_boss or p.hp <= p.get_max_hp()*.3:
			tier = 2
	if tier == 0 and (living.size() <= 2 or GameManager._current_round_number > 4):
		tier = 1
	if _pressure == tier:
		return
	_pressure = tier
	if _rise:
		_rise.kill()
	_rise = create_tween()
	_rise.tween_property(_pulse,"volume_db",[-30.0,-13.0,-6.0][tier],1.1)

func speak(text: String, preview := false) -> bool:
	if not _enabled or SettingsManager.volumes.voice <= 0 or AudioServer.get_driver_name() == "Dummy":
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	if _voices.is_empty():
		_voices = DisplayServer.tts_get_voices_for_language("zh")
	if _voices.is_empty():
		return false
	var now := Time.get_ticks_msec()
	if not preview and _last_line > 0 and now - _last_line < 4000:
		return false
	_last_line = now
	DisplayServer.tts_speak(text,_voices[0],roundi(SettingsManager.volumes.voice*100),1.03,1.06,0,true)
	return true

func greet(player: PlayerState) -> void:
	if player and not player.character.tags.is_empty():
		speak(INTRO.get(player.character.tags[0],"准备好了。"))
