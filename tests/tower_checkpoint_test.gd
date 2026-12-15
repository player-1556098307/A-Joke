extends Node

const BATTLE := preload("res://scenes/tower/tower_battle.tscn")
var passed := 0
var failed := 0
var save := TowerCheckpoint.new()

func check(valid: bool, detail: String) -> void:
	if valid:
		passed += 1
	else:
		print("FAIL: ",detail)
		failed += 1

func _load_floor(config: Dictionary):
	SceneManager.last_tower_config = config
	var node := BATTLE.instantiate()
	node.checkpoint.path = save.path
	node.fast_mode = config.get("reward",-1) < 0
	add_child(node)
	await get_tree().process_frame
	return node

func close_floor(node: Control) -> void:
	node.queue_free()
	GameManager.end_session()
	await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	save.path = "user://test_tower_checkpoint_v2.run"
	var cfg := {"players":[{"character":CharacterRegistry.get_character("naruto"),"is_human":false},
		{"character":CharacterRegistry.get_character("caster"),"is_human":true}],
		"checkpoint":true,"run_seed":123456789,"floor":10,
		"tower_buffs_per_player":[[{"id":"spring"}],[{"id":"vitality"},{"id":"swift"},{"id":"soul_slash"}]]}
	var code := save.save_run(cfg,10,123456789,{})
	check(code==OK,"save initial team "+error_string(code))
	var loaded := save.load_run()
	check(loaded.get("floor")==10 and loaded.get("run_seed")==123456789,"floor and seed")
	if loaded.is_empty():
		get_tree().quit(1)
		return
	check(loaded.players[1].character==cfg.players[1].character and loaded.players[1].is_human,"human seat retained")
	var initial = await _load_floor(loaded)
	var expected := []
	for p in GameManager._players:
		expected.append([p.character.character_name,p.hp,p.energy,p.shield,p.charge_bonus,p.damage_bonus_basic])
	check(initial.tower_mgr.get_current_floor()==10 and GameManager.get_player(1).hp==7,"start floor with extra life")
	check(GameManager.get_player(1).energy == 7,"charge applied only once")
	await close_floor(initial)
	for i in 17:
		randi()
	var retry = await _load_floor(save.load_run())
	var actual := []
	for p in GameManager._players:
		actual.append([p.character.character_name,p.hp,p.energy,p.shield,p.charge_bonus,p.damage_bonus_basic])
	check(expected==actual,"enemy order and buffs stable across retry")
	GameManager.get_player(0).is_alive = false
	GameManager.get_player(1).limited_skills_used.append("斩魂")
	retry._cleanup_consumed_limited_buffs()
	var buffs: Array = SceneManager.last_tower_config.tower_buffs_per_player
	check(buffs[0].size()==1 and buffs[1].size()==2,"consumables use original seat after teammate death")
	retry._save_checkpoint(10,1)
	await close_floor(retry)
	var draft = await _load_floor(save.load_run())
	check(draft._phase == "reward" and draft._reward_player_index == 1 and draft._reward_ui.visible,"resume exact pending choice")
	var choices: Array = draft._reward_ui._current_choices.duplicate(true)
	await close_floor(draft)
	var resumed = await _load_floor(save.load_run())
	check(choices == resumed._reward_ui._current_choices,"restart does not reroll choices")
	resumed.fast_mode = true
	resumed._on_reward_selected(choices[0])
	check(resumed.tower_mgr.get_current_floor()==11 and GameManager.get_player(1).character==cfg.players[1].character,"advance after reward")
	var next := save.load_run()
	check(next.floor==11 and next.reward==-1 and next.tower_buffs_per_player[1].size()==3,"autosave includes new reward once")
	await close_floor(resumed)
	check(save.finish(3)==OK and save.load_run().is_empty() and save.deaths==3,"completed run clears checkpoint without losing death count")
	save._store({"floor":99,"people":[]})
	check(save.load_run().is_empty(),"invalid save not loaded")
	var a := TowerManager.new()
	var b := TowerManager.new()
	add_child(a)
	add_child(b)
	for t in [a,b]:
		t.config_overrides = {"mirror_only":true}
		t.set_seed(9291)
	a.start_tower(cfg.players)
	for level in range(1,TowerManager.MAX_FLOORS+1):
		if level > 1: a.start_next_floor()
		b.start_tower(cfg.players,level)
		check(a.get_current_enemy_name()==b.get_current_enemy_name(),"deterministic rejoin floor %d" % level)
	print("PASS=%d FAIL=%d" % [passed, failed])
	get_tree().quit(1 if failed else 0)
