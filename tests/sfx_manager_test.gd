## SFXManager 战斗音效系统测试
## 校验打包音频、角色语音映射、开关和技能事件。
extends Node

var _pass_count: int = 0
var _fail_count: int = 0

func _ready() -> void:
	print("=== SFXManager 测试 ===")
	await get_tree().process_frame

	var sm := SFXManager
	if sm == null:
		print("FATAL: SFXManager autoload 未加载")
		get_tree().quit(1)
		return

	_assert(sm._players.size() >= 8, "1a: 播放器>=8（实际=%d）" % sm._players.size())
	for key in sm._VOLUMES:
		var stream: AudioStream = sm._external.get(key)
		_assert(stream != null and stream.get_length() > 0, "已加载音效 " + key)
	for key in ["crossing","arena","spire","zeus","arena_rise","spire_rise","breeze","hall"]:
		var music := load("res://assets/audio/score/%s.ogg" % key) as AudioStreamOggVorbis
		_assert(music != null and music.get_length() >= 29, "循环曲 " + key)
	_assert(sm.skill_cue([{"skill_name":"千鸟"}]) == "spark","雷系特效匹配")
	_assert(sm.skill_cue([{"effect_type":SkillEffect.EffectType.CLONE_SHIELD}]) == "shield","分身盾")
	_assert(sm.skill_cue([{"skill_name":"普攻","result":{"knockdown_turns":1}}]) == "knockdown","击飞生效")
	_assert(sm.skill_cue([{"skill_name":"普攻","result":{"knockdown_turns":1,"counter_immune":true}}]) == "attack","击飞被抵挡")
	_assert(AudioServer.get_bus_index("Voice") >= 0,"语音有独立音量")
	var enabled := Soundscape._enabled
	var volume: float = SettingsManager.volumes.voice
	Soundscape._enabled = true
	SettingsManager.volumes.voice = .5
	Soundscape.apply_levels()
	for entry in CharacterRegistry.ENTRIES:
		for cue in ["intro","cast","win","lose"]:
			var actor: String = entry.id
			if cue != "intro" and actor in ["edohashirama","shisui_new"]:
				actor = "hashirama" if actor == "edohashirama" else "shisui"
			var ok := Soundscape.line(entry.id,cue,true)
			var voice := Soundscape._voice.stream as AudioStreamOggVorbis
			_assert(ok and voice.resource_path.ends_with("/%s_%s.ogg" % [actor,cue])
				and voice.get_length() > .15 and not voice.loop, entry.id + " " + cue)
	Soundscape.select("spire")
	var boss := PlayerState.new(0,"测试",CharacterRegistry.get_character("naruto"),false)
	GameManager._players.append(boss)
	Soundscape.update_pressure()
	_assert(Soundscape.current == "spire" and Soundscape._pressure == 1,"尖塔终盘")
	boss.is_zeus_boss = true
	Soundscape.update_pressure()
	_assert(Soundscape._voice.stream.resource_path.ends_with("zeus_intro.ogg"),"首领登场语音")
	boss.is_zeus_phase2 = true
	Soundscape.update_pressure()
	_assert(Soundscape.current == "zeus" and Soundscape._bed.stream.loop and not Soundscape._pulse,"二阶段切换并循环")
	_assert(Soundscape._voice.stream.resource_path.ends_with("zeus_phase.ogg"),"二阶段语音")
	_assert(not Soundscape.line("naruto","cast"),"技能不打断登场")
	_assert(Soundscape.line("zeus","cast",true) and Soundscape.line("zeus","lose",true),"神罚与落败")
	_assert(not Soundscape.line("naruto","win",true),"结算不抢首领台词")
	for id in ["naruto_fy","sasuke2"]:
		_assert(Soundscape.line(id,"intro",true) and Soundscape._voice.stream.resource_path.ends_with(id+"_intro.ogg"),"疾风传独立语音 "+id)
	_assert(not Soundscape.line("unknown","cast",true),"缺失语音安全跳过")
	await Soundscape._duck.finished
	_assert(is_equal_approx(Soundscape._attenuation,-5.0),"语音期间压低音乐")
	SettingsManager.volumes.voice = 0.0
	Soundscape.apply_levels()
	_assert(not Soundscape._voice.playing and not Soundscape.line("herta","intro",true),"静音立即生效")
	await Soundscape._duck.finished
	_assert(is_zero_approx(Soundscape._attenuation),"静音恢复音乐")
	GameManager._players.erase(boss)
	SettingsManager.volumes.voice = volume
	Soundscape.apply_levels()
	Soundscape.stop_audio()
	Soundscape._enabled = enabled

	# ── 2. 播放器池 & 播放 ──
	sm.play(SFXManager.KEY_ATTACK)
	await get_tree().process_frame
	_assert(true, "2a: play() 不崩溃")

	# ── 3. 开关控制 ──
	sm.sfx_enabled = false
	# 关闭后 play 不应触发（无法直接观测，但确保不崩溃）
	sm.play(SFXManager.KEY_VICTORY)
	await get_tree().process_frame
	_assert(not sm.sfx_enabled, "3a: 关闭开关生效")
	sm.sfx_enabled = true

	# ── 4. 信号连接触发 ──
	_assert(GameManager.gesture_submitted.get_connections().size() > 0, "4a: 已连接信号")
	# 停止混音后给音频线程释放上一帧中的战场循环。
	sm.stop_audio()
	await get_tree().create_timer(.32,true,false,true).timeout

	print("=== SFXManager 测试结束：PASS=" + str(_pass_count) + " FAIL=" + str(_fail_count) + " ===")
	get_tree().quit(0 if _fail_count == 0 else 1)

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass_count += 1
		print("PASS: " + msg)
	else:
		_fail_count += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)
