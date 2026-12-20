## 由 Godot 4.7.2 重构前的主机和客户端分别采样，固定协议 2 的现有摘要格式。
extends Node

const RASENGAN := preload("res://resources/characters/skills/螺旋丸.tres")
const KIRIN := preload("res://resources/characters/skills/kirin.tres")
const MUTANT := preload("res://resources/characters/tower/异种.tres")

var host := NetworkGameHost.new()
var ui: GameUI = preload("res://scenes/game_ui.tscn").instantiate()

var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ",label)

func compare(label: String, expected: int) -> void:
	var remote := host._compute_state_hash()
	var local := ui._compute_local_state_hash()
	check(remote == expected,"%s 主机期望 %d，实际 %d" % [label,expected,remote])
	check(local == expected,"%s 客户端期望 %d，实际 %d" % [label,expected,local])
	if remote == local:
		ui._on_state_hash_received(remote)

func add_player(battle: BattleSession, id: int, hero: String, hp: float) -> PlayerState:
	var p := PlayerState.new(id,hero,CharacterRegistry.get_character(hero),true)
	p.hp = hp
	battle._players.append(p)
	return p

func setup_party(battle: BattleSession) -> void:
	var guard := add_player(battle,1,"hashirama",8)
	guard.bell_count = 3
	guard.counter_stance = true
	var gai := add_player(battle,3,"mightgai",10.5)
	gai.gate_count = 8
	gai.invincible_turns = 2
	gai.burning = true
	gai.berserker = true
	var minato := add_player(battle,4,"minato",3)
	minato.ftg_marks = 3
	minato.nine_tails_stage = 2
	var edo := add_player(battle,5,"edohashirama",2)
	edo.max_energy = 6
	edo.stomp_active = 2
	var shisui := add_player(battle,6,"shisui_new",5)
	shisui.phantom_count = 3
	shisui.skill_disabled_turns = 1
	add_player(battle,0,"emiya",7)

func _ready() -> void:
	await get_tree().process_frame
	add_child(host)
	add_child(ui)
	var server := host._game_manager
	var other := NetworkGameHost.new()
	add_child(other)
	compare("空对局",5381)
	for battle: BattleSession in [server,GameManager]:
		var naruto := add_player(battle,2,"naruto",4.5)
		naruto.shield = -1
		naruto.energy = 4
		naruto.clone_count = 2
		naruto.paralyze_turns = 1
		naruto.knockdown_turns = 3
	compare("半点生命与圣盾",3749263165)
	for battle: BattleSession in [server,GameManager]:
		setup_party(battle)
	GameManager._players.reverse()
	compare("多角色状态与乱序",1931370635)
	for battle: BattleSession in [server,GameManager]:
		battle.get_player(0).projected_skill = RASENGAN
		battle.get_player(0).projected_used_this_round = true
	compare("投影路径和使用标记",1647293585)
	for battle: BattleSession in [server,GameManager]:
		var emiya: PlayerState = battle.get_player(0)
		emiya.binding_field_turns = 5
		emiya.binding_field_targets.assign([1,2])
		emiya.binding_field_skills.append(KIRIN)
	compare("结界与投影并存",1735438809)
	for battle: BattleSession in [server,GameManager]:
		var summon := PlayerState.new(108,"异种",MUTANT,false)
		summon.hp = 2.5
		battle._players.append(summon)
		battle._distance_system = DistanceSystem.new()
		var seats: Array[int] = [0,1,2,3,4,5,6,108]
		battle._distance_system.setup(seats)
		battle._distance_system.swap_seats(4,108)
	compare("召唤物与换位",1747897226)
	server.get_player(2).hp -= 0.5
	check(host._compute_state_hash() == 497467941,"主机收到半点伤害")
	check(ui._compute_local_state_hash() == 1747897226,"客户端在同步前保留原状态")
	check(other._compute_state_hash() == 5381,"另一个空房间不读取本局或客户端状态")
	GameManager.get_player(2).hp -= 0.5
	compare("同步半点伤害",497467941)
	check(server._players.front().player_id == 2 and GameManager._players.front().player_id == 0,"计算摘要不重排成员")
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
