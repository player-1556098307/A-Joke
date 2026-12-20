extends Node

class Session extends "res://server/browser_session.gd":
	var events := []
	func _send(event: String, data: Dictionary) -> void:
		events.append([event, data])

class FailedSave extends TowerCheckpoint:
	var error := ERR_FILE_CANT_WRITE
	func _store(_data: Dictionary) -> Error:
		return error

var failed := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		print("FAIL: ", label)

func open(key := "", resume := false, hero := "naruto") -> Session:
	var session := Session.new()
	add_child(session)
	session.set_process(false)
	session._handle({"op":"solo","mode":"tower","id":hero,"allies":[],"save":key,"resume":resume})
	return session

func _ready() -> void:
	await get_tree().process_frame
	var first := open()
	var key: String = first.events[0][1].save
	var old: TowerMatchHost = first.solo.tower_host
	var obsolete: TowerCheckpoint = old.save
	var rejected := open(key,false,"missing_hero")
	check(not rejected.connected and old.save == obsolete,"invalid team cannot take over the active save")
	var second := open(key,true)
	var current: TowerMatchHost = second.solo.tower_host
	var file: TowerCheckpoint = second.solo.tower_host.save
	check(current._run_seed == old._run_seed, "second tab continues the existing run")
	check(obsolete.finish(1)==ERR_UNAUTHORIZED and file.load_run().floor==1,"old writer itself cannot erase the new checkpoint")
	for p in current._tm.battle.get_alive_players():
		if p.team_id == 2: p.hp = 0
	current._tm.battle._enter_phase(BattleSession.GamePhase.ELIMINATION)
	second._handle({"op":"reward","id":current._offers[0][0].id,"floor":1.0})
	check(file.load_run().get("floor") == 2, "current tab saves the next floor")
	old._on_floor_changed(1,old._tm.get_current_enemy_name())
	check(file.load_run().get("floor") == 2, "late floor event cannot roll progress back")
	old._tm.battle.get_player(0).hp = 0
	old._tm.battle._enter_phase(BattleSession.GamePhase.ELIMINATION)
	check(file.load_run().get("floor") == 2, "old defeat cannot clear current progress")
	var third := open(key,true)
	check(third.solo != null and third.solo.tower_host._tm.get_current_floor() == 2, "new tab can resume floor two")
	check(file.finish(1)==ERR_UNAUTHORIZED and file.load_run().floor==2,"late write from second tab is rejected")
	var restart := open(key)
	check(file.load_run().get("floor") == 1, "intentional restart replaces checkpoint")
	restart.solo.tower_host._on_run_over(false)
	check(file.load_run().is_empty(), "current defeat clears checkpoint")
	check_failures()
	check_repeated_floor()
	for setup in [[1,1],[1,0],[16,1]]:
		check_action(setup[0],setup[1])
	print("Browser checkpoint FAIL=",failed)
	get_tree().quit(1 if failed else 0)

func check_repeated_floor() -> void:
	var save := TowerCheckpoint.new()
	var key := "00000000000000000000000000009abc"
	save.path = "user://tower-"+key+".run"
	var team := {"players":[{"character":CharacterRegistry.get_character("naruto"),"is_human":true}],"tower_buffs_per_player":[[]]}
	for level in [9,10,11,13,14,15]:
		check(save.save_run(team,level,103,{}) == OK,"prepare checkpoint "+str(level))
		var a: TowerMatchHost = open(key,true).solo.tower_host
		var b: TowerMatchHost = open(key,true).solo.tower_host
		check(not a._enemy_buffs.is_empty() and a._enemy_buffs == b._enemy_buffs,"same seed restores same enemy rolls "+str(level))

func check_failures() -> void:
	var s := open()
	var tower = s.solo.tower_host
	var disk: TowerCheckpoint = tower.save
	var broken := FailedSave.new()
	broken.path = disk.path
	tower.save = broken
	for err in [ERR_FILE_CANT_WRITE,ERR_FILE_NO_PERMISSION,ERR_CANT_CREATE]:
		broken.error = err
		tower._tm.start_next_floor()
		check(not s.events[-1][1].get("save_error","").is_empty(),"24: warn about failed checkpoint "+str(err))
		check(disk.load_run().floor==1,"24: last good checkpoint still readable")
	tower._on_run_over(false)
	check(s.events[-1][0]=="65" and not s.events[-1][1].get("save_error","").is_empty(),"24: failed finish reaches result screen")
	var resumed := open(s.events[0][1].save,true)
	check(resumed.solo.tower_host._tm.get_current_floor()==1,"24: resume previous checkpoint after failed finish")
	resumed.solo.tower_host._tm.start_next_floor()
	check(disk.load_run().floor==2,"24: recovered session saves new progress")
	tower._on_floor_changed(1,"")
	check(disk.load_run().floor==2,"24: replaced session cannot overwrite recovered checkpoint")

func check_action(hp: int, regen: int) -> void:
	var s := open("",false,"mightgai")
	var gm := s.solo._game_manager
	var p := gm.get_player(0)
	p.hp = hp
	p.energy = 0
	p.regen_per_round = regen
	p.gate_count = 8
	p.unlocked_skills.append(load("res://resources/characters/skills/夕象.tres"))
	gm._sole_winner_id = 0
	gm._enter_phase(BattleSession.GamePhase.ACTION_INPUT)
	var frames := s.events.filter(func(e): return e[0]=="10" and e[1].kind=="action")
	check(frames.size()==1,"22: single action prompt")
	var frame: Dictionary = frames[0][1]
	var skill: Dictionary = frame.skills.filter(func(k): return k.name=="夕象")[0]
	check(frame.players[0].hp == p.hp and skill.issue.is_empty()==(p.hp>=2),"22: action uses authoritative post-regen health")
	s.solo.sync()
	var sync: Dictionary = s.events[-1][1]
	check(sync.players[0].hp == frame.players[0].hp and sync.skills == frame.skills,"22: fresh sync and first action agree")
	check(s.solo.turns.submit(0,frame.ticket,"action",[2,skill.index,1,1]) == skill.issue.is_empty(),"22: web and server agree on blood payment")
