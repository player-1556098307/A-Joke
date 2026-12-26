## 从大厅进入两个真实客户端，驱动建房、加入、选人、换位、时限和开战。
extends Node

var seat := 0
var code := ""
var stage := "init"
var sync := {}
var launch := {}

func fail(reason: String) -> void:
	print("V2_FAIL ",seat," ",stage," ",reason)
	set_process(false)
	get_tree().quit(1)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("GAME_SERVER_IP") != "127.0.0.1" or args.size()<3:
		get_tree().quit()
		return
	seat = int(args[1])
	code = args[2]
	RoomManager.lobby_sync_received.connect(func(data): sync=data)
	RoomManager.game_starting.connect(func(data): launch=data)
	RoomManager.join_failed.connect(fail)
	NetworkManager.connection_failed.connect(fail)
	get_tree().current_scene = null
	get_tree().create_timer(55.0).timeout.connect(func(): fail("timeout"))
	SceneManager.go_to.call_deferred("res://scenes/net/lobby.tscn")

func _process(_delta: float) -> void:
	var scene = get_tree().current_scene
	if not scene or not scene.is_node_ready():
		return
	if stage=="init" and scene.name=="Lobby":
		stage="joined"
		scene._nickname.text = "测试席%s" % seat
		if seat==0:
			for b in scene.find_children("*","Button",true,false):
				if b.text=="2 对 2":
					b.pressed.emit()
					return
			fail("missing mode")
		else:
			scene._code.text = code.to_lower()
			scene._code.text_submitted.emit(scene._code.text)
	elif stage=="joined" and scene.name=="Room" and not scene.room_code.is_empty():
		stage="choose"
		code=scene.room_code
		print("V2_ROOM ",code)
		if scene.mode!="2v2" or scene.max_players!=4 or scene._is_host!=(seat==0):
			fail("room type")
			return
		var chara := CharacterRegistry.get_character("caster" if seat==0 else "naruto")
		scene._roster._items[chara].pressed.emit()
	elif stage=="choose" and sync.slots.size()>seat and sync.slots[seat].character!="":
		if seat==0:
			scene._clocks.pressed.emit()
			var changes := 0
			for b in scene._dialog.find_children("*","Button",true,false):
				if b.text=="+" and changes==0:
					b.pressed.emit()
					changes+=1
				if b.text=="应用到本房间":
					b.pressed.emit()
			stage="add2"
		else:
			if scene._start.disabled:
				fail("ready unavailable")
				return
			scene._start.pressed.emit()
			stage="play"
	elif stage=="add2" and sync.slots.size()==2 and sync.slots[1].is_ready:
		if sync.limits.gesture!=RoomTurns.DEFAULTS.gesture+1:
			fail("time limit UI")
			return
		scene._add_ai.pressed.emit()
		stage="add3"
	elif stage=="add3" and sync.slots.size()==3:
		scene._add_ai.pressed.emit()
		stage="swap"
	elif stage=="swap" and sync.slots.size()==4:
		scene._seat_buttons[1].pressed.emit()
		scene._seat_buttons[2].pressed.emit()
		stage="start"
	elif stage=="start" and sync.slots[2].character=="naruto" and not sync.slots[2].is_ai:
		if scene._start.disabled:
			fail("start unavailable")
			return
		scene._start.pressed.emit()
		stage="play"
	elif stage=="play" and scene.has_node("GameUI") and GameManager._players.size()==4:
		var expected := 2*seat
		if launch.my_player_id!=expected or GameManager.get_player(expected).team_id!=seat+1:
			fail("wrong team/seat")
			return
		var ui = scene.get_node("GameUI")
		if not ui.gesture_panel.visible or ui._human_player_id!=expected:
			return
		if ui.hud.location.text!="联机 2v2" or ui.hud.trim.court!=ui.players_container.court or not ui.btn_rock.printed:
			fail("team match missing battle HUD")
			return
		stage="done"
		ui.btn_rock.pressed.emit()
		print("V2_PASS F",seat," lobby to battle, seat=",expected," team=",seat+1)
		get_tree().create_timer(0.75).timeout.connect(func():get_tree().quit(0))
