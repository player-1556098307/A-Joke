## 音乐、音效、环境与语音分别可调。演出速度不会改变音乐或服务器时钟。
extends Node

const BUSES := {"music":"Music","effects":"SFX","ambience":"Ambience","voice":"Voice"}
const TRACKS := {
	"main":"arena","tower_battle":"spire","tower_select":"spire","tower_gate":"spire",
	"tower_result":"spire"
}
## 只共用通用施法及胜败，登场和专属招式优先找本形态。
const CAST := {"edohashirama":"hashirama","shisui_new":"shisui"}
var current := ""
var _bed: AudioStreamPlayer
var _pulse: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _rise: Tween
var _pressure := -1
var _boss_phase := 0
var _last_tick := 0
var _last_line := 0
var _voice: AudioStreamPlayer
var _dialogue_owner := 0
var _pending_dialogue := ""
var _duck: Tween
var _attenuation := 0.0
var _enabled := false

func _ready() -> void:
	for bus in BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.get_bus_count()-1,bus)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)
	_voice.finished.connect(_on_voice_finished)
	apply_levels()
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server"):
		return
	_enabled = true
	get_tree().node_added.connect(_hook_control)
	get_tree().scene_changed.connect(_on_scene)

func _hook_control(node: Node) -> void:
	if not node is BaseButton:
		return
	var b := node as BaseButton
	# 卡牌、人物和手势在成功操作时才发声，避免拖动、长按和键盘操作叠音。
	if not (b is BattleOrb or b is SkillCard or b is SkyRoster.PortraitTile):
		b.button_down.connect(func():
			if not b.disabled and b.name not in ["ConfirmCast","CancelTarget"]:
				SFXManager.play("ui_back" if b is Button and b.text in ["返回","取消","关闭","跳过"] else "ui_click"))
	if not OS.has_feature("mobile"):
		b.mouse_entered.connect(func():
			var now := Time.get_ticks_msec()
			if not b.disabled and now-_last_tick > 120:
				_last_tick = now
				SFXManager.play("ui_tick"))

func _on_scene() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var key := scene.scene_file_path.get_file().get_basename()
	_boss_phase = 0
	if key not in ["game_over","tower_result","tower_gate","main","tower_battle"]:
		stop_voice()
	select(TRACKS.get(key,"crossing"))
	if key in ["main","tower_battle"]:
		update_pressure()
	else:
		set_pressure(0)

func apply_levels() -> void:
	for key in BUSES:
		var idx := AudioServer.get_bus_index(BUSES[key])
		var volume: float = SettingsManager.volumes[key]
		AudioServer.set_bus_mute(idx,volume <= 0.001 or (key == "effects" and not SettingsManager.sfx_enabled))
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(.001,volume)) + (_attenuation if key == "music" else 0.0))
	if _enabled and SettingsManager.volumes.voice <= 0:
		stop_voice()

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
	_wind = _loop("hall" if track in ["spire","zeus"] else "breeze","Ambience",-9.0)
	_pressure = -1

func stop_audio() -> void:
	_dialogue_owner = 0
	_pending_dialogue = ""
	_last_line = 0
	if _rise: _rise.kill()
	if _duck: _duck.kill()
	for stream in get_children():
		if stream is AudioStreamPlayer:
			stream.stop()
			stream.stream = null
	current = ""

func _exit_tree() -> void:
	stop_audio()

func update_pressure() -> void:
	if current not in ["arena","spire","zeus"]:
		return
	var living := GameManager.get_alive_players()
	if living.is_empty():
		return
	if current in ["spire","zeus"]:
		var phase := 0
		for p in living:
			if p.is_zeus_phase2 or p.is_zeus_boss:
				phase = 2 if p.is_zeus_phase2 else 1
				break
		if phase and phase != _boss_phase:
			line("zeus","phase" if phase == 2 else "intro",true)
		_boss_phase = phase
		select("zeus" if phase == 2 else "spire")
	if _pulse == null:
		return
	var tier := 0
	for p in living:
		if p.is_zeus_boss or p.hp <= p.get_max_hp()*.3:
			tier = 2
	if tier == 0 and (living.size() <= 2 or GameManager._current_round_number > 4):
		tier = 1
	set_pressure(tier)

func set_pressure(tier: int) -> void:
	if not _pulse or _pressure == tier:
		return
	_pressure = tier
	if _rise:
		_rise.kill()
	_rise = create_tween()
	_rise.tween_property(_pulse,"volume_db",[-50.0,-16.0,-9.0][tier],1.1)

func _duck_music(on: bool) -> void:
	if _duck: _duck.kill()
	_duck = create_tween()
	_duck.tween_method(_set_duck, _attenuation, -5.0 if on else 0.0, .07 if on else .34)

func _set_duck(db: float) -> void:
	_attenuation = db
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"),linear_to_db(maxf(.001,SettingsManager.volumes.music))+db)

func stop_voice() -> void:
	_pending_dialogue = ""
	if _voice and _voice.playing:
		_voice.stop()
		_duck_music(false)
	_last_line = 0

func _on_voice_finished() -> void:
	if not _pending_dialogue.is_empty():
		var key := _pending_dialogue
		_pending_dialogue = ""
		if _play_voice(key, true): return
	_duck_music(false)

func dialogue_line(box: Node, key: String) -> void:
	# 翻页时只打断上一句。纯动作页保留宙斯换阶段的短句。
	if _dialogue_owner and _pending_dialogue.is_empty():
		stop_voice()
	_dialogue_owner = box.get_instance_id()
	_pending_dialogue = ""
	if key.is_empty() or not _enabled or SettingsManager.volumes.voice <= 0: return
	if _voice.playing and _voice.stream.resource_path.ends_with("/zeus_lose.ogg"):
		_pending_dialogue = key
	else:
		_play_voice(key, true)

func end_dialogue(box: Node) -> void:
	if _dialogue_owner != box.get_instance_id(): return
	_dialogue_owner = 0
	if _pending_dialogue.is_empty():
		stop_voice()
	else:
		_pending_dialogue = ""

func line(id: String, cue: String, priority := false) -> bool:
	if _dialogue_owner or id.is_empty() or cue.is_empty():
		return false
	# 首领阵亡和整局胜利可能同帧到达，让落败台词说完。
	if cue == "win" and _voice.playing and _voice.stream.resource_path.ends_with("/zeus_lose.ogg"):
		return false
	var key := id + "_" + cue
	if cue in ["cast","win","lose"] and CAST.has(id) and not ResourceLoader.exists("res://assets/audio/voice/%s.ogg" % key):
		key = CAST[id] + "_" + cue
	return _play_voice(key, priority)

func _play_voice(key: String, priority: bool) -> bool:
	if not _enabled or SettingsManager.volumes.voice <= 0 or not key.is_valid_ascii_identifier():
		return false
	var now := Time.get_ticks_msec()
	if not priority and (_voice.playing or (_last_line > 0 and now-_last_line < 4000)):
		return false
	var path := "res://assets/audio/voice/%s.ogg" % key
	if not ResourceLoader.exists(path):
		return false
	_voice.stream = load(path)
	_voice.play()
	_duck_music(true)
	_last_line = now
	return true

func greet(player: PlayerState) -> void:
	if not player or not player.is_alive: return
	var id := CharacterRegistry.id_for(player.character)
	var opening: Dictionary = GameManager.voices.OPENERS.get(id,{})
	if not opening.is_empty():
		for other in GameManager.get_alive_players():
			if other == player or CharacterRegistry.id_for(other.character) not in opening.others: continue
			var ally := player.team_id != 0 and player.team_id == other.team_id
			if opening.ally == ally and not _boss_phase:
				if line(id,opening.cue,true): return
	line(id,"intro")
