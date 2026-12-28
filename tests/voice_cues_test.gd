extends Node

var passed := 0
var failed := 0
var battle := BattleSession.new()
var heard: Array[String] = []
var files := {}

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", message)

func audio(key: String) -> void:
	if key.is_empty() or files.has(key): return
	files[key] = true
	var clip := load("res://assets/audio/voice/%s.ogg" % key) as AudioStreamOggVorbis
	check(clip != null and not clip.loop and clip.get_length() > .15, key)

func setup(actor: String, target := "naruto") -> PlayerState:
	heard.clear()
	battle.setup_game({"mirror_only":true, "players":[
		{"name":"甲","character":CharacterRegistry.get_character(actor),"is_human":true},
		{"name":"乙","character":CharacterRegistry.get_character(target),"is_human":false},
		{"name":"丙","character":CharacterRegistry.get_character("sasuke"),"is_human":false},
		{"name":"丁","character":CharacterRegistry.get_character("sakura"),"is_human":false}]})
	battle.get_player(0).skill_target_id = 1
	return battle.get_player(0)

func hit(skill: String, result := {}, victim := 1) -> Dictionary:
	return {"attacker_id":0, "target_id":victim,"skill_name":skill,"result":result}

func expect(key: String) -> void:
	battle.voices._flush()
	check(heard.is_empty() if key.is_empty() else heard == [key], "expected %s got %s" % [key,heard])
	heard.clear()

func actions() -> void:
	for actor in battle.voices.MOVES:
		for skill in battle.voices.MOVES[actor]:
			var p := setup("naruto" if actor == "zeus" else actor)
			p.is_zeus_boss = actor=="zeus"
			battle.skill_applied.emit([hit(skill)])
			expect(actor+"_"+battle.voices.MOVES[actor][skill])
	var user := setup("naruto")
	user.energy = 4
	var clone := battle._get_skill_by_name(user,"影分身")
	var targets: Array[PlayerState] = [user]
	battle._publish_hits(RoundResolver.apply_effects(user,clone,targets,battle._distance_system))
	await get_tree().process_frame
	check(heard==["naruto_shadow_clone"],"一次真实施放只发一个语音事件")
	heard.clear()
	battle.energy_gathered.emit(0,2)
	expect("naruto_clone_charge")
	battle.clone_destroyed.emit(0)
	battle.clone_destroyed.emit(0)
	expect("naruto_decoy")
	battle.clone_destroyed.emit(0)
	expect("")
	setup("naruto_fy")
	battle.skill_applied.emit([hit("螺旋手里剑",{"knockdown_turns":1}),hit("螺旋手里剑",{"knockdown_turns":1},2)])
	expect("naruto_fy_group_launch")
	setup("sasuke")
	battle.skill_applied.emit([hit("千鸟",{"turns":1, "counter_immune":true})])
	expect("sasuke_chidori")
	battle.skill_applied.emit([hit("千鸟",{"turns":1})])
	expect("sasuke_paralyze")
	setup("sasuke2")
	battle.skill_applied.emit([hit("火遁·豪龙火",{"skill_name":"麒麟"},0)])
	expect("sasuke2_kirin_ready")
	user = setup("sakura")
	user.hp = 3
	battle.skill_applied.emit([hit("治疗",{"heal_amount":2},0)])
	expect("sakura_heal_low")
	battle.skill_applied.emit([hit("治疗",{"heal_amount":2},0)])
	expect("sakura_heal")
	setup("sakura_fy")
	battle.skill_applied.emit([hit("恢复",{"heal_amount":1},0)])
	expect("sakura_fy_restore")
	setup("hashirama")
	battle.counter_stance_triggered.emit(0,1)
	expect("hashirama_parry")
	battle.skill_applied.emit([hit("木龙之术·豪",{"paralyze_bonus":1})])
	expect("hashirama_dragon")
	user = setup("edohashirama")
	user.stomp_active = 1
	battle._on_damage_taken(battle.get_player(1),user,1)
	expect("edohashirama_stomp")
	setup("mightgai")
	battle.skill_applied.emit([hit("分身",{"clone_count":1},0)])
	expect("mightgai_double")
	battle.eighth_gate_opened.emit(0)
	expect("mightgai_last_gate")
	user = setup("minato")
	user.energy = 0
	battle.ftg_dodge_triggered.emit(0,1)
	expect("minato_evade")
	battle.ftg_swap_triggered.emit(0,2,0)
	expect("minato_swap")
	battle.ftg_mark_applied.emit(1,0)
	expect("minato_mark")
	battle.nine_tails_attack.emit(0,1,0.5,[1])
	expect("minato_fox")
	battle.nine_tails_attack.emit(0,3,2.0,[1])
	expect("minato_fox_end")
	setup("izuna","hashirama")
	battle.glory_unlocked_changed.emit(0,true)
	expect("izuna_ready")
	battle.glory_takeover.emit(0,1,0.,0.,false)
	expect("izuna_senju")
	battle.glory_takeover.emit(0,1,1.,0.,false)
	expect("izuna_seize")
	battle.uchiha_counter_triggered.emit(0,1)
	expect("izuna_riposte")
	setup("shisui")
	battle.skill_applied.emit([hit("日晕舞")])
	battle.skill_applied.emit([hit("须佐能乎·九十九")])
	expect("shisui_volley")
	battle.kotoamatsukami_takeover.emit(0,1)
	expect("shisui_takeover")
	battle.takeover_reverted.emit(0)
	expect("shisui_return")
	setup("shisui_new")
	battle.phantom_changed.emit(0,3)
	expect("shisui_new_shadows")
	battle.hiroari_used.emit(0,[1,2,1,2])
	expect("shisui_new_dance")
	battle.phantom_dodge_triggered.emit(0,1)
	expect("shisui_new_dodge")
	battle.backtrack_performed.emit(0,3)
	expect("shisui_new_rewind")
	user = setup("emiya")
	user.force_win_next_round = true
	user.binding_field_force_win = true
	battle._apply_round_result({"winners":[1],"losers":[0],"is_draw":false})
	expect("emiya_forced_hand")
	setup("emiya")
	battle.projected_skill_gained.emit(0,"技能")
	expect("emiya_project")
	battle.projected_skill_lost.emit(0,"麒麟")
	battle.skill_applied.emit([hit("麒麟")])
	expect("emiya_borrowed")
	battle.binding_field_started.emit(0,5,[])
	expect("emiya_blade_field")
	setup("xiye","edohashirama")
	battle.skill_applied.emit([hit("第七圣典·断罪死",{"instant_kill":true})])
	expect("xiye_sentence")
	battle.skill_applied.emit([hit("普攻",{"damage_dealt":1,"crit":true})])
	expect("xiye_phase_crit")
	battle.skill_applied.emit([hit("普攻",{"damage_dealt":1})])
	expect("xiye_edo_agent")
	user = setup("oberon","caster")
	user.team_id = 1
	battle.get_player(1).team_id = 1
	battle.dream_end_used.emit(0,1)
	expect("oberon_dream_caster")
	battle.dream_end_used.emit(0,2)
	expect("oberon_wake")
	battle.night_curtain_activated.emit(0)
	expect("oberon_curtain")
	battle.immune_next_attack_triggered.emit(0)
	expect("oberon_false_target")
	battle.skill_applied.emit([hit("仲夏夜之梦",{"shield_gained":1},0)])
	expect("oberon_midsummer")
	battle.skill_applied.emit([hit("仲夏夜之梦",{"shield_value":3,"shield_gained":0},0)])
	expect("oberon_cast")
	setup("caster")
	battle.pilgrimage_shield_gained.emit(0)
	battle.sword_forge_unlocked_signal.emit(0)
	expect("caster_forge_ready")
	battle.pilgrimage_shield_gained.emit(0)
	expect("caster_pilgrim")
	battle.sword_forge_used.emit(0,1,"螺旋丸")
	expect("caster_forge")
	battle.sword_forge_fallback.emit(0,1)
	expect("caster_forge_gift")
	battle.caliburn_used.emit(0,1)
	expect("caster_caliburn")
	battle.lake_blessing_used.emit(0,1)
	expect("caster_lake")
	setup("herta","big_herta")
	battle.skill_applied.emit([hit("普攻",{"damage_dealt":1})])
	expect("herta_big_target")
	battle.skill_applied.emit([hit("普攻",{"damage_dealt":1},2)])
	expect("herta_closer")
	battle.herta_diamond_triggered.emit(0,[1])
	expect("herta_brick")
	battle.herta_diamond_triggered.emit(0,[1])
	battle.herta_diamond_triggered.emit(0,[2])
	expect("herta_chain")
	user = setup("big_herta","herta")
	user.energy = 2
	battle._reward_open_mind([0])
	expect("big_herta_insight")
	battle.skill_applied.emit([hit("普攻",{"damage_dealt":1})])
	expect("big_herta_little_target")
	battle.skill_applied.emit([hit("普攻",{"damage_dealt":1},2)])
	expect("big_herta_read")
	battle.skill_applied.emit([hit("魔法",{"damage_dealt":2})])
	expect("big_herta_magic")
	battle.skill_applied.emit([hit("魔法",{"damage_dealt":2}),hit("魔法",{"damage_dealt":1},2)])
	expect("big_herta_all_answers")
	user = setup("naruto")
	user.is_zeus_boss = true
	battle.skill_applied.emit([hit("神盾",{"shield_gained":1},0)])
	expect("zeus_aegis")
	battle.skill_applied.emit([hit("神大罚",{"hp_set_to":1})])
	expect("zeus_judgement")
	battle.skill_applied.emit([hit("变异军团",{"summon_id":1})])
	expect("zeus_mutant")
	user.is_zeus_phase2 = true
	battle.skill_applied.emit([hit("变异军团",{"summon_id":2})])
	expect("zeus_clodia")
	battle.zeus_summon_destroyed.emit(2,3,0)
	expect("zeus_backlash")

func dialogue(data: Dictionary) -> void:
	for row in data.get("lines",[]):
		var only_action: bool = row.text.replace("……","").strip_edges().is_empty() or (row.text.begins_with("（") and row.text.ends_with("）"))
		check(row.has("voice") != only_action,row.text)
		if row.has("voice"): audio(row.voice)

func story() -> void:
	var gate := preload("res://scenes/tower/tower_gate.gd").new()
	dialogue(gate._build_opening_dialogue())
	for count in range(1,11):
		for level in range(17):
			var d := gate._build_death_dialogue(count,level)
			dialogue(d)
			if count < 10: check(d.lines[0].voice.ends_with("_%02d"%count),"死亡数")
			if count <= 5: check(d.lines[1].voice.ends_with("_%02d"%level),"楼层")
	var t := TowerDialogueData.new()
	for level in [4,8,12,16]:
		dialogue(t.get_floor_entry(level))
		dialogue(t.get_floor_exit(level))
	dialogue(t.get_victory_dialogue())
	dialogue(t.get_zeus_phase_transition_dialogue())
	var old := Soundscape._enabled
	var volume: float = SettingsManager.volumes.voice
	Soundscape._enabled = true
	SettingsManager.volumes.voice = .5
	for actor in GameManager.voices.OPENERS:
		var rule: Dictionary = GameManager.voices.OPENERS[actor]
		var left := PlayerState.new(0,"甲",CharacterRegistry.get_character(actor),true)
		var right := PlayerState.new(1,"乙",CharacterRegistry.get_character(rule.others[0]),false)
		left.team_id = 1
		right.team_id = 1 if rule.ally else 2
		GameManager._players.assign([left,right])
		Soundscape.stop_voice()
		Soundscape.greet(left)
		var key: String = actor+"_"+rule.cue
		check(Soundscape._voice.stream.resource_path.ends_with("/"+key+".ogg"),"关系句 "+key)
		audio(key)
	GameManager._players.clear()
	Soundscape.stop_voice()
	var box := DialogueBox.new()
	add_child(box)
	box.start(gate._build_opening_dialogue())
	check(Soundscape._voice.stream.resource_path.ends_with("/metatron_halt.ogg"),"开场")
	box._advance()
	check(box._index==0 and Soundscape._voice.playing,"展开全文不打断声音")
	box._advance()
	check(Soundscape._voice.stream.resource_path.ends_with("/tower_g087.ogg"),"完整自报姓名")
	check(not Soundscape.line("zeus","cast",true),"剧情中不抢话")
	check(box._skip_btn.is_visible_in_tree(),"剧情显示跳过按钮")
	box._skip_btn.pressed.emit()
	check(not box.is_active() and not Soundscape._voice.playing,"点击跳过立即停声并结束剧情")
	box.start(gate._build_death_dialogue(3,15))
	box._advance()
	box._advance()
	check(Soundscape._voice.stream.resource_path.ends_with("/tower_g128_15.ogg"),"神官按楼层朗读完整对白")
	box.start(t.get_floor_exit(8))
	check(not Soundscape._voice.playing,"纯动作不配音")
	box._advance()
	box._advance()
	check(Soundscape._voice.stream.resource_path.ends_with("/tower_d063_ja.ogg"),"仙人退场默认日语")
	check(box._lines[1].text=="下一次……螺旋丸……一定……","退场保留中文字幕")
	box.hide()
	check(not Soundscape._voice.playing,"隐藏停声")
	var scene := preload("res://scenes/tower/tower_battle.gd").new()
	scene._dialogue_box = box
	for enemy in ["破败王者（怒）","漩涡鸣人（仙人模式）","司马懿（狂）"]:
		var cd := load("res://resources/characters/tower/%s.tres"%enemy) as CharacterData
		var foe := PlayerState.new(1,"乙",cd,false)
		scene._show_enemy_low_hp_narrative(foe)
		check(box._lines.size()==2 and box._lines[0].voice.is_empty(),enemy)
		audio(box._lines[1].voice)
		if enemy=="漩涡鸣人（仙人模式）":
			box._advance()
			box._advance()
			check(Soundscape._voice.stream.resource_path.ends_with("/tower_b725_ja.ogg"),"仙人重伤默认日语")
			check(box._lines[1].text=="我……我还是不够强吗……","重伤保留中文字幕")
		box.force_finish()
	scene._phase = "battle"
	var member := PlayerState.new(0,"甲",CharacterRegistry.get_character("naruto"),true)
	member.team_id = 1
	GameManager._players.append(member)
	scene._on_player_eliminated(0)
	check(box._lines[0].voice=="tower_b755","队友淘汰旁白")
	audio(box._lines[0].voice)
	GameManager._players.clear()
	GameManager.tower_dialogue_paused = false
	scene.free()
	gate.free()
	box.free()
	SettingsManager.volumes.voice = volume
	Soundscape._enabled = old

func _ready() -> void:
	add_child(battle)
	battle.voices.requested.connect(func(_pid: int,actor: String,cue: String):
		heard.append(actor+"_"+cue)
		audio(actor+"_"+cue))
	await actions()
	story()
	for entry in CharacterRegistry.ENTRIES:
		for cue in ["intro","cast","win","lose"]:
			var actor: String = entry.id if cue=="intro" else Soundscape.CAST.get(entry.id,entry.id)
			audio(actor+"_"+cue)
	for cue in ["intro","phase","lose"]: audio("zeus_"+cue)
	# 旧语音仍随资源保留，剧情不再选择短句或仙人普通话。
	for key in ["metatron_intro","metatron_bait","metatron_return_cold","metatron_return_ink",
			"metatron_return_shadow","metatron_return_page","metatron_tower_will","metatron_blank_page",
			"tower_b725","tower_d063"]:
		check(not files.has(key),"已停用的对白 "+key)
		audio(key)
	check(files.size()==284,"已覆盖 %d/284 个语音文件"%files.size())
	Soundscape.stop_audio()
	battle.queue_free()
	await get_tree().create_timer(.25).timeout
	print("VOICE_CUES PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(0 if not failed else 1)
