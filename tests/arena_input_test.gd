## 驱动真实的 Control 命中测试，检查宽屏切换、取消选人、非法目标与二次确认。
extends Node

var failed := 0
var passed := 0
var surface := SubViewport.new()
var ui: GameUI
var gm: BattleSession

func check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", msg)

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func system_back() -> void:
	get_window().go_back_requested.emit()
	await settle()

func click(pos: Vector2, code: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var hover := InputEventMouseMotion.new()
	hover.position = pos
	surface.push_input(hover,true)
	for pressed in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = code
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		ev.position = pos
		ev.pressed = pressed
		surface.push_input(ev,true)
	await settle()

func hold(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	surface.push_input(motion,true)
	for pressed in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		ev.pressed = pressed
		surface.push_input(ev,true)
		if pressed:
			await get_tree().create_timer(0.54).timeout
	await settle()

func start(ids: Array) -> void:
	var players := []
	for id in ids:
		players.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true,"team_id":1 if players.size()<2 else 2})
	gm.setup_game({"players":players})
	ui.setup_players(gm.get_alive_players())
	await settle()

func win() -> void:
	await click(ui.btn_rock.get_global_rect().get_center())
	check(gm.get_player(0).current_gesture == PlayerState.Gesture.ROCK, "physical button submitted rock")
	for i in range(1,4):
		gm.submit_gesture(i,PlayerState.Gesture.SCISSORS)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	await settle()
	check(ui.action_panel.visible,"action buttons visible")

func button(prefix: String) -> Vector2:
	for b in ui.skills_container.get_children():
		if b is Button and b.tooltip_text.begins_with(prefix):
			return b.get_global_rect().get_center()
	check(false,"missing button " + prefix)
	return Vector2.ZERO

func check_marks_and_dodge() -> void:
	await start(["minato","big_herta","naruto","minato"])
	var attacker := gm.get_player(3)
	await win()
	await click(button("飞雷神"))
	await click(ui._player_cards[3].get_global_rect().get_center())
	check(attacker.ftg_marked_by == [0],"飞雷神实战挂标")
	attacker.jiedu_by.append(1)
	attacker.shield = 1
	var card: ArenaUnit = ui._player_cards[3]
	card.refresh()
	check(card.marks.is_visible_in_tree() and card.marks.text=="飞雷神 · 解","名牌同时显示两类标记")
	await click(card.marks.get_global_rect().get_center())
	var details := ""
	if ui._skill_tooltip:
		for line in ui._skill_tooltip.find_children("*","Label",true,false):
			details += line.text + "\n"
		await click(ui._skill_tooltip.find_children("*","Button",true,false)[0].get_global_rect().get_center())
	check("飞雷神标记" in details and "1 号" in details and "【解】" in details and "2 号" in details,
		"能区分身上两类标记、施加者和水门自己的库存")
	await click(card.global_position+card.status_box.end-Vector2(4,7))
	check(ui._tooltip_fixed and "+1" in card.state.text,"点按状态条的 +1 也可展开完整列表")
	await system_back()
	check(not ui._tooltip_fixed and attacker.ftg_marked_by == [0] and attacker.jiedu_by == [1],"系统返回关闭详情并保留两类标记")
	for i in 4:
		gm.submit_gesture(i,PlayerState.Gesture.ROCK if i==3 else PlayerState.Gesture.SCISSORS)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	attacker.energy = 2
	var index := attacker.get_all_skills().find(gm._get_skill_by_name(attacker,"螺旋丸"))
	check(gm.submit_action(3,PlayerState.ActionType.USE_SKILL,index,0),"被标记的水门用螺旋丸攻击")
	await settle()
	var dialog := ui._ftg_intercept_dialog
	check(is_instance_valid(dialog) and dialog.is_visible_in_tree(),"零气水门收到飞雷神提示")
	if dialog:
		for option in dialog.find_children("*","Button",true,false):
			if "闪避" in option.text:
				await click(option.get_global_rect().get_center())
				break
	check(gm.get_player(0).hp==8 and gm.get_player(0).energy==0 and not ui._rasengan_counter_dialog
		and attacker.ftg_marked_by.is_empty() and attacker.jiedu_by==[1] and gm._current_round_number==3,
		"点击闪避只移除自己的飞雷神标记，零气时不弹反击")

func _ready() -> void:
	add_child(surface)
	surface.size = Vector2i(960,540)
	gm = GameManager
	gm.odd_even_auto = false
	var previous_back := get_tree().quit_on_go_back
	ui = preload("res://scenes/game_ui.tscn").instantiate()
	surface.add_child(ui)
	check(not get_tree().quit_on_go_back,"系统返回不能直接退出对战")
	await start(["naruto","sasuke","sakura","minato","shisui"])
	await click(ui._odd_even_panel.get_child(0).get_global_rect().get_center())
	for pid in range(1,5):
		gm.submit_odd_even(pid,false)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	await settle()
	check(ui.action_panel.visible and not ui.gesture_panel.visible and not ui._odd_even_panel.visible,"sole palm winner can act without another input")
	check(ui._last_logged_round==1 and not ui._log_entries.any(func(row): return row.text.contains("进入石头剪刀布")),"solo win logs the round without announcing RPS")
	await start(["naruto","sasuke","sakura"])
	check(ui.gesture_panel.visible,"manual gesture is initially available")
	await click(ui.hud.mode.get_global_rect().get_center())
	var buttons := ui._mode_dialog.find_children("*","Button",true,false)
	await click(buttons[3].get_global_rect().get_center())
	check(not ui.gesture_panel.visible and ui.phase_label.text.contains("自动"),"automatic gesture does not prompt")
	await click(ui.hud.mode.get_global_rect().get_center())
	buttons = ui._mode_dialog.find_children("*","Button",true,false)
	await click(buttons[0].get_global_rect().get_center())
	check(ui.gesture_panel.visible,"taking over makes the pending gesture available again")
	ui._on_tiebreak_started([1,2])
	ui._on_phase_changed(gm.GamePhase.TIEBREAK_INPUT)
	check(not ui.gesture_panel.visible and not ui.phase_label.text.contains("请出拳"),"not in tiebreak, no prompt")
	ui._on_phase_changed(gm.GamePhase.TIEBREAK_RESOLVING)
	check(not ui.hud.waiting.visible or ui.hud.waiting.text!=ui.phase_label.text,"no repeated tiebreak caption")
	var ids := ["caster","mightgai","emiya","hashirama","minato","shisui","sasuke","sakura"]
	for n in range(2,9):
		await start(ids.slice(0,n))
		for dim in [Vector2i(1189,540),Vector2i(1200,540),Vector2i(960,720),Vector2i(960,540)]:
			surface.size = dim
			await settle()
			var field := ui.players_container.get_global_rect()
			var hitboxes: Array[Rect2] = []
			for card in ui._player_cards.values():
				var rect: Rect2 = card.get_global_rect()
				check(field.encloses(rect), "unit off board %s/%d" % [dim,n])
				var plate := ArenaUnit.Tags.nameplate(rect.size)
				check(card._has_point(plate.position+Vector2(10,8)) and card._has_point(plate.end-Vector2(10,8)),
					"both ends of the nameplate are tappable %s/%d" % [dim,n])
				plate.position += rect.position
				check(plate.position.y>=60 and not plate.intersects(ui.hud.menu.get_global_rect()),
					"nameplate below toolbar %s/%d" % [dim,n])
				for last in hitboxes:
					check(not last.intersects(rect), "seats overlap %s/%d %s %s" % [dim,n,last,rect])
				hitboxes.append(rect)
			for rect in hitboxes:
				for section in [ui.gesture_panel,ui.action_panel,ui.target_panel,ui._odd_even_panel]:
					if section.visible:
						for option in section.get_children():
							if option is Button and option.is_visible_in_tree():
								check(not rect.intersects(option.get_global_rect()),"seat clear of %s" % option.name)
	await start(ids.slice(0,4))
	await win()
	await click(button("Around"))
	check(ui.target_panel.visible,"enter support targeting")
	var blank := Vector2(surface.size)*.5
	for card in ui._player_cards.values():
		check(not card.get_global_rect().has_point(blank),"cancel point is on unoccupied ground")
	await click(blank)
	check(ui.action_panel.visible and gm.get_player(0).energy == 5, "cancel on floor without cost")
	await click(button("普攻"))
	await click(ui._player_cards[1].get_global_rect().get_center())
	check(ui.target_panel.visible and gm.get_player(0).energy == 5,"friendly attack rejected")
	await click(ui.target_panel.find_child("CancelTarget",true,false).get_global_rect().get_center())
	await click(button("Around"))
	await click(ui._player_cards[1].get_global_rect().get_center())
	check(gm.get_player(1).damage_double_next and gm.get_player(0).energy == 2, "support applied to tapped ally")
	var caster: SkyActor = ui._player_cards[0].actor
	check(caster.left, "cast a shield toward the ally on the left")
	caster._process(1.0)
	check(not caster.left, "support caster returns to idle facing after recovery")
	var modal := ui._target_pick_dialog
	check(is_instance_valid(modal) and surface.get_visible_rect().encloses(modal.get_global_rect()),"follow-up visible")
	if modal:
		await click(modal.find_children("*","Button",true,false)[0].get_global_rect().get_center())
	check(gm._current_round_number == 2,"completed full turn")
	await start(["mightgai","caster","emiya","hashirama"])
	gm.get_player(0).energy = 5
	await win()
	await hold(button("昼虎"))
	check(ui._tooltip_fixed and is_instance_valid(ui._skill_tooltip),"hold previews skill")
	check(ui.action_panel.visible and not ui.target_panel.visible and gm.get_player(0).energy == 5,"hold does not cast")
	await system_back()
	check(not ui._tooltip_fixed and ui.action_panel.visible,"系统返回只关闭技能说明")
	await click(button("昼虎"))
	await system_back()
	check(ui.action_panel.visible and not ui.target_panel.visible and gm.get_player(0).energy == 5,"系统返回取消瞄准且不扣气")
	await system_back()
	check(is_instance_valid(ui._menu_dialog),"对战时系统返回打开菜单")
	await system_back()
	check(not is_instance_valid(ui._menu_dialog) and ui.action_panel.visible,"再次返回继续行动")
	await click(button("昼虎"))
	var target := gm.get_player(3)
	var before := target.hp
	await click(ui._player_cards[3].get_global_rect().get_center())
	check(target.hp == before and is_instance_valid(ui._confirm) and ui._confirm.visible,"high-cost skill waits for confirmation")
	if is_instance_valid(ui._confirm):
		await click(ui._confirm.get_global_rect().get_center())
	check(target.hp < before and gm.get_player(0).energy == 0,"confirmation commits once")
	await start(["shisui_new","caster","emiya","hashirama"])
	gm.get_player(0).energy = 3
	await win()
	await click(button("日影舞"))
	check(ui._tooltip_fixed and ui.action_panel.visible and not ui.target_panel.visible,"unaffordable card explains missing resource")
	if ui._skill_tooltip:
		await click(ui._skill_tooltip.find_children("*","Button",true,false)[0].get_global_rect().get_center())
	check(gm.get_player(0).energy == 3,"inspecting disabled card has no cost")
	await check_marks_and_dodge()
	ui.queue_free()
	await settle()
	check(get_tree().quit_on_go_back == previous_back,"离开战斗后还原系统返回行为")
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
