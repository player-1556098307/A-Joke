extends Node

var failed := 0
var passed := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FAIL: ", what)
	else:
		passed += 1

func _players(prefix: String, size_: int) -> Array:
	var players := []
	for i in size_:
		players.append({"name": prefix + str(i), "character": CharacterRegistry.get_character("naruto"), "is_human": false})
	return players

func _ready() -> void:
	await get_tree().process_frame
	var a := NetworkGameHost.new()
	var b := NetworkGameHost.new()
	add_child(a)
	add_child(b)
	a.initialize_from_config({"players":_players("A", 2)})
	var first := a._game_manager.get_player(0)
	first.energy = 3
	b.initialize_from_config({"players":_players("B", 3)})
	check(a._game_manager != b._game_manager, "one session per room")
	check(a._game_manager != GameManager, "server independent of local match")
	check(a._game_manager.get_player(0) == first and first.energy == 3, "opening B preserves A")
	check(a._game_manager.get_alive_players().size() == 2 and b._game_manager.get_alive_players().size() == 3, "separate rosters")
	GameManager.setup_game({"players":_players("local",4)})
	await get_tree().process_frame
	check(a._game_manager.get_player(0).player_name == "A0", "local match leaves A untouched")
	check(b._game_manager.get_player(0).player_name == "B0", "local match leaves B untouched")
	a.queue_free()
	await get_tree().process_frame
	check(is_instance_valid(b._game_manager) and b._game_manager.get_player(2).player_name == "B2", "closing A leaves B playable")
	check(GameManager.get_alive_players().size() == 4, "local roster retained")
	print("PASS=%d FAIL=%d" % [passed, failed])
	get_tree().quit(1 if failed else 0)
