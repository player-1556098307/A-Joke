extends Node

var passed := 0
var failed := 0
var screen := SubViewport.new()

func check(value: bool, message: String) -> void:
	if value:
		passed += 1
	else:
		print("FAIL: ",message)
		failed += 1

func settle(frames := 3) -> void:
	for i in frames:
		await get_tree().process_frame

func click(pos: Vector2) -> void:
	var hover := InputEventMouseMotion.new()
	hover.position=pos
	screen.push_input(hover,true)
	for active in [true,false]:
		var button := InputEventMouseButton.new()
		button.position=pos
		button.button_index=MOUSE_BUTTON_LEFT
		button.button_mask=1 if active else 0
		button.pressed=active
		screen.push_input(button,true)
	await settle()

func button(container: Control, prefix: String) -> Button:
	for b in container.find_children("*","Button",true,false):
		if b.text.begins_with(prefix) and b.is_visible_in_tree():
			return b
	return null

func press(container: Control, prefix: String) -> void:
	var b:=button(container,prefix)
	check(is_instance_valid(b),"missing button "+prefix)
	if b: await click(b.get_global_rect().get_center())

func _ready() -> void:
	add_child(screen)
	screen.size=Vector2i(960,540)
	await settle()
	test_touch()
	test_round()
	test_skills()
	await winter()
	await royale()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)

func finger(id: int, pos: Vector2, down: bool) -> InputEventScreenTouch:
	var event:=InputEventScreenTouch.new()
	event.index=id
	event.position=pos
	event.pressed=down
	return event

func test_touch() -> void:
	var input:=BoardGestures.new()
	var area:=Rect2(0,0,400,300)
	var taps: Array=[]
	var zoom: Array=[]
	input.tapped.connect(func(p): taps.append(p))
	input.zoomed.connect(func(_p,v): zoom.append(v))
	input.handle(finger(0,Vector2(30,40),true),area)
	input.handle(finger(1,Vector2(120,40),true),area)
	var drag:=InputEventScreenDrag.new()
	drag.index=1
	drag.position=Vector2(172,40)
	input.handle(drag,area)
	input.handle(finger(1,drag.position,false),area)
	input.handle(finger(0,Vector2(30,40),false),area)
	check(zoom.size()==1 and zoom[0]>1.0 and taps.is_empty(),"pinch cannot move")
	input.handle(finger(1,Vector2(90,80),true),area)
	input.handle(finger(1,Vector2(91,81),false),area)
	check(taps.size()==1,"single tap after zoom")

func test_round() -> void:
	var game:=HGW2Game.new()
	var party: Array=[{"name":"我","kit_id":"lancer"}]
	for i in 6: party.append({"name":str(i)})
	game.setup({"players":party,"seed":99})
	var ids: Array=[]
	for p in game.players:
		check(p.kit_id not in ids,"no repeat class")
		ids.append(p.kit_id)
	var index:=0
	for p in game.players:
		p.pos=[index+2,3 if index<2 else 12]
		index+=1
	game.players[1].pos=[6,3]
	check(game.await_pid()==0,"lancer first")
	check(game.attack_targets(0).is_empty(),"no distant attack")
	check(game.commit_move(0,[4,3]) and not game.commit_move(0,[5,3]),"move once only")
	var targets: Array=game.legal_actions(0).skill_targets
	check(targets.has({"player":1}) and game.attack_targets(0).is_empty(),"post-move bonus range")
	var before: int=game.players[1].hp
	game.apply_action(0,{"action":{"type":"skill","target":{"player":1}}})
	check(game.players[1].hp==before-5 and game.players[0].mp==6,"hit after moving")
	game.setup({"players":party,"seed":99})
	check(game.round==1 and game.leylines.size()==HGW2Config.LEY_WAVES.size(),"setup resets run")
	game.grail.open=true
	game.grail.hp=1
	game.players[0].pos=[10,6]
	check(not game.legal_actions(0).skill_targets.has({"grail":true}),"grail requires basic")
	game.apply_action(0,{"action":{"type":"attack","target":{"grail":true}}})
	check(game.over and game.phase=="over" and game.winner==0,"final action cannot reopen battle")

func test_skills() -> void:
	var order: Array=[RPSModal.Gesture.ROCK,RPSModal.Gesture.SCISSORS,RPSModal.Gesture.PAPER]
	for i in 3:
		for j in 3:
			check(HGWGameManager.attack_hits(order[i],order[j])==(j==(i+1)%3),"gesture icons agree with result")
	for cd in GrailWarKits.roster():
		var icons: Array=[]
		for skill in GrailWarKits.kit_for_character(cd).skills:
			var icon:=CityArt.winter(cd,skill.name) as AtlasTexture
			check(icon!=null,cd.character_name+" "+skill.name)
			if icon:
				var role:=icon.atlas.resource_path+str(icon.region)
				check(role not in icons,"distinct "+role)
				icons.append(role)
	for key in ["caster","hashirama"]:
		var battle:=HGWGameManager.new()
		add_child(battle)
		battle.setup({"num_players":2,"players":[{"character":CharacterRegistry.get_character(key),"is_human":true},
			{"character":CharacterRegistry.get_character("sasuke"),"is_human":true}]})
		battle.end_move_phase(0)
		var p:=battle.get_player(0)
		p.mana=5
		p.servant.shield=true
		check(not battle.submit_self_skill(0,0) and p.mana==5 and not p.acted,"no charge for illegal self skill "+key)
		if key=="caster":
			p.servant.shield=false
			p.servant.skill_uses["圣盾巡礼"]=2
			check(not battle.submit_self_skill(0,0) and p.mana==5 and not p.acted,"limited shield cost checked first")
		battle.queue_free()

func winter() -> void:
	var board=preload("res://scenes/hgw/hgw_battle.tscn").instantiate()
	screen.add_child(board)
	await settle(5)
	await press(board,"进入战场")
	check(not is_instance_valid(board._intro),"briefing closes on tap")
	var unit=board._gm.get_player(0).servant
	var center: Vector2=board._map_to_screen(board._hex_to_pixel(unit.q,unit.r))
	check(board._map_window.get_global_rect().has_point(center),"local servant starts on screen")
	await press(board,"从者")
	check(board._selected_kind==unit.kind and not board._reachable.is_empty(),"focus selects unit")
	if not board._reachable.is_empty():
		var cell: Vector2i=board._reachable[0]
		var pt: Vector2=board._map_to_screen(board._hex_to_pixel(cell.x,cell.y))
		await click(pt)
		check(unit.q==cell.x and unit.r==cell.y,"tap moves to reachable hex")
	await press(board,"结束移动")
	check(board._gm.get_phase()==HGWGameManager.Phase.ACTION,"touch end move")
	await press(board,"攻击技能")
	check(board._skill_panel.visible and button(board,"普攻").icon is AtlasTexture,"winter action has art")
	board.queue_free()
	await settle()

func royale() -> void:
	var board=preload("res://scenes/hgw2/hgw2_battle.tscn").instantiate()
	screen.add_child(board)
	await settle(4)
	await click(board._party.get_child(1).get_global_rect().get_center())
	check(board._kit=="lancer","pick non-default class")
	await press(board,"开始对战")
	check(board._awaiting_human,"player acts first")
	if board._moves.is_empty():
		check(false,"reachable cells")
		return
	var cell: Array=board._moves[0]
	board._zoom_at(board._window.get_global_rect().get_center(),1.01)
	var pt: Vector2=board._board.get_global_transform()*board._center(cell)
	await click(pt)
	check(board._picked_move==cell,"board point after scaling")
	await press(board,"确认移动")
	check(board.game.get_player(0).pos==cell and board._awaiting_human and board._moves.is_empty(),"commit retains action")
	await press(board,"战况")
	check(board._actions_box.get_child_count()==7,"all combatants accessible")
	board.queue_free()
	await settle()
