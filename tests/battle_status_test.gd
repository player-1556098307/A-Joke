## 在真实八席热区检查挂印、折叠项与苦无。沿用输入测试的点击与场地初始化。
extends "res://tests/arena_input_test.gd"

func check_tabs(panel:GameUI.StatusPanel) -> void:
	var tabs:=panel._tabs.get_global_rect()
	check(panel._buttons.get_child_count()==5 and panel._count.text.ends_with("/5"),"detail has five labelled states")
	for mark in panel._buttons.get_children():
		check(tabs.encloses(mark.get_global_rect()),"visible tab "+mark.accessibility_name)
	check(not panel._next.visible and not panel._prev.visible,"no paging when all five fit")

func check_ticket(panel:GameUI.StatusPanel) -> void:
	check(ui.hud.trim.compact,"detailed ticket makes room for action and aim")
	for button in [ui.hud.mode,ui.hud._face,ui.hud._stock]:
		check(button.is_visible_in_tree() and not panel.get_rect().intersects(button.get_rect()),"compact ticket control "+button.name)

func _ready() -> void:
	surface.size = Vector2i(1189,540)
	add_child(surface)
	gm = GameManager
	gm.odd_even_auto = false
	ui = preload("res://scenes/game_ui.tscn").instantiate()
	surface.add_child(ui)
	await start(["minato","big_herta","sasuke","oberon","caster","minato","shisui_new","mightgai"])
	var card: ArenaUnit = ui._player_cards[2]
	var p := card.player
	p.ftg_marked_by.assign([0,5])
	p.jiedu_by.assign([1])
	p.shield = 2
	p.paralyze_turns = 1
	p.burning = true
	card.refresh()
	await settle()
	check(card.badge_order==PackedInt32Array([0,3,2,1,4]) and card.visible_badges==3,"control promoted, mark and shield stay visible")
	check(card.badges[1][5]=="jiedu_by" and card.badges[3][5]=="paralyze_turns","snapshot still in catalog order")
	var more := card.global_position+card.status_box.end-Vector2(5,10)
	await click(more)
	var panel := ui._skill_tooltip as GameUI.StatusPanel
	check(panel and panel.unit==card and card.inspected_badge==1 and panel._pages[3].visible,"+N opens first hidden badge after promotion")
	if panel:
		check_tabs(panel)
		check(not ui.hud.trim.compact,"normal gesture ticket remains full")
		check(not ui._has_modal() and not panel.get_rect().intersects(ui._odd_even_panel.get_rect()),"no gesture mask")
		await click(panel._buttons.get_child(0).get_global_rect().get_center())
		var text := ""
		for line in panel.find_children("*","Label",true,false):
			if line.is_visible_in_tree():text+=line.text
		check(card.inspected_badge==0 and "飞雷神标记" in text and "1 号" in text and "6 号" in text,"two actual mark owners")
		await click(panel._tabs.get_global_rect().get_center(),MOUSE_BUTTON_WHEEL_DOWN)
		check(card.inspected_badge==3 and panel._pages[1].is_visible_in_tree(),"wheel selects promoted control")
		surface.size = Vector2i(960,540)
		await settle()
		check_tabs(panel)
		check(surface.get_visible_rect().encloses(panel.get_rect()) and not panel.get_rect().intersects(ui._odd_even_panel.get_rect()),"resize in safe area")
		await click(panel._close.get_global_rect().get_center())
		check(not ui._tooltip_fixed and card.inspected_badge==-1,"close clears active badge")
		await hold(card.global_position+card.status_box.position+Vector2(card.badge_widths[0]+4,12))
		check(ui._tooltip_fixed and card.inspected_badge==3,"holding a promoted icon keeps its original index")
		await system_back()
		var adjacent: ArenaUnit = ui._player_cards[4]
		adjacent.player.jiedu_by.assign([1])
		adjacent.player.shield = -1
		adjacent.player.immune_next_attack = true
		adjacent.player.skill_disabled_turns = 1
		adjacent.player.burning = true
		adjacent.refresh()
		await settle()
		var before := adjacent.status_box
		var neighbour: ArenaUnit = ui._player_cards[5]
		neighbour.player.hp = 1.
		neighbour.refresh()
		await settle()
		var mark:=Rect2(adjacent.position+adjacent.status_box.position,adjacent.status_box.size)
		var alert:=Rect2(neighbour.position+neighbour.plate_rect().position,neighbour.plate_rect().size)
		check(adjacent.status_box==before and not mark.grow(16).intersects(alert),"fold stays below owner and clear of next low-health warning")
		check(adjacent.badges[1][0]==30 and adjacent.badges[1][2]==0 and adjacent.badge_order[1]==1,"single-use shield has a dedicated unnumbered glyph")
		adjacent.player.jiedu_by.clear()
		adjacent.player.shield = 0
		adjacent.player.immune_next_attack = false
		adjacent.player.skill_disabled_turns = 0
		adjacent.player.burning = false
		adjacent.refresh()
		neighbour.player.hp = neighbour.player.get_max_hp()
		neighbour.refresh()
	var me := gm.get_player(0)
	for n in [0,1,3,12]:
		me.ftg_marks = n
		ui._refresh_player_card(0)
		await click(ui.hud._stock.get_global_rect().get_center())
		panel = ui._skill_tooltip as GameUI.StatusPanel
		check(panel and panel._count.text.contains(str(n)+" 枚"),"actual stock "+str(n))
		if panel:check(not panel._pages[0].get_v_scroll_bar().visible,"stock text fits")
		await system_back()
		check(not ui._tooltip_fixed and me.ftg_marks==n,"reading stock is free")
	await click(ui._odd_even_panel.get_child(0).get_global_rect().get_center())
	for i in range(1,8):gm.submit_odd_even(i,false)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	await settle()
	for width in [960,1189]:
		surface.size=Vector2i(width,540)
		await settle()
		var original:=ui.hud._face.get_rect()
		var original_bar:=ui.action_panel.get_rect()
		await click(card.global_position+card.status_box.end-Vector2(4,4))
		panel=ui._skill_tooltip as GameUI.StatusPanel
		check(ui._tooltip_fixed and ui.action_panel.visible and not panel.get_rect().intersects(ui.action_panel.get_rect()),"action cards and expanded statuses have separate docks")
		check_ticket(panel)
		check_tabs(panel)
		var strip:=ui.skills_container.get_parent() as ScrollContainer
		check(ui.btn_charge.is_visible_in_tree() and ui.skills_container.get_child_count()==5 and not ui._more_skills.visible,"all six actions available")
		for skill in ui.skills_container.get_children():
			check(strip.get_global_rect().encloses(skill.get_global_rect()),"unclipped action "+skill.caption)
		await click(ui.hud._stock.get_global_rect().get_center())
		panel=ui._skill_tooltip as GameUI.StatusPanel
		check(panel and panel._stock==12 and ui.action_panel.visible,"compact stock click does not spend a mark")
		await system_back()
		check(not ui.hud.trim.compact and ui.hud._face.get_rect()==original and ui.action_panel.get_rect()==original_bar,"action view restored")
	# 另一名水门挂标后多出「飞雷神拔除」，聚气加六张技能依然要全部露出。
	surface.size=Vector2i(960,540)
	me.ftg_marked_by.assign([5])
	ui.action_panel.hide()
	ui._on_action_required(0)
	await settle()
	await click(card.global_position+card.status_box.end-Vector2(4,4))
	await settle()
	var frame:=ui.skills_container.get_parent() as ScrollContainer
	check(ui.skills_container.get_child_count()==6 and not ui._more_skills.visible,"six skills plus charge with removable mark")
	for skill in ui.skills_container.get_children():
		check(frame.get_global_rect().encloses(skill.get_global_rect()),"seventh action fits "+skill.caption)
	await system_back()
	check(ui.btn_charge.size.x==104 and ui._more_skills.visible,"default charge card and paging restored")
	me.ftg_marked_by.clear()
	ui.action_panel.hide()
	ui._on_action_required(0)
	await settle()
	await click(button("飞雷神"))
	for width in [960,1189]:
		surface.size = Vector2i(width,540)
		await settle()
		await click(card.global_position+card.status_box.end-Vector2(4,4))
		panel=ui._skill_tooltip as GameUI.StatusPanel
		check_ticket(panel)
		check_tabs(panel)
		check(ui._tooltip_fixed and ui.target_panel.visible and not ui._skill_tooltip.get_rect().intersects(ui.target_panel.get_rect()),"status while aiming")
		check(ui._skill_tooltip.position.y>=416 and card.inspected_badge==1,"aim fold opens first hidden entry in bottom dock")
		for neighbour:ArenaUnit in ui._player_cards.values():
			var strip:=Rect2(neighbour.position+neighbour.status_box.position,neighbour.status_box.size)
			check(not strip.intersects(ui._skill_tooltip.get_rect()),"aim panel leaves all foot stamps clear")
		var info:ScrollContainer = ui.target_panel.find_children("*","ScrollContainer",true,false)[0]
		check(info.is_visible_in_tree() and info.get_child(0).size.y<=info.size.y and ui._aim_detail.is_visible_in_tree() and ui.target_panel.find_child("CancelTarget",true,false).is_visible_in_tree(),"full description and aim controls remain visible while reading")
		await click(panel._buttons.get_child(1).get_global_rect().get_center())
		check(card.inspected_badge==3 and panel._count.text=="2/5" and not panel._pages[1].get_v_scroll_bar().visible,"second tab fully readable while aiming")
		await system_back()
		check(not ui._tooltip_fixed and not ui.hud.trim.compact and ui.target_panel.visible and me.ftg_marks==12,"back keeps pending aim and restores personal ticket")
		check(info.is_visible_in_tree() and info.get_child(0).size.y<=info.size.y and not info.get_global_rect().intersects(ui._aim_detail.get_global_rect()),"back restores full Flying Thunder God description")
	# 真实可见宽度不足时，左右按钮和滚轮仍可逐个查看超出范围的印记。
	surface.size=Vector2i(960,540)
	p.bell_count=2
	p.gate_count=2
	p.clone_count=2
	p.phantom_count=2
	card.refresh()
	await settle()
	await click(card.global_position+card.status_box.end-Vector2(4,4))
	panel=ui._skill_tooltip as GameUI.StatusPanel
	check(panel and panel._prev.is_visible_in_tree() and panel._next.is_visible_in_tree(),"overflow exposes both paging controls")
	var start_index:=card.inspected_badge
	for i in panel._buttons.get_child_count():
		await click(panel._next.get_global_rect().get_center())
		var index:=panel._order.find(card.inspected_badge)
		var tab:Button=panel._buttons.get_child(index)
		check(tab.button_pressed and panel._tabs.get_global_rect().encloses(tab.get_global_rect()),"selected tab remains visible after paging")
	check(card.inspected_badge==start_index and ui.target_panel.visible and me.ftg_marks==12,"status carousel wraps without casting")
	await click(panel._prev.get_global_rect().get_center())
	check(card.inspected_badge!=start_index,"previous status button works")
	# 同一个名牌仍可查看全技能。
	await click(ui.hud._face.get_global_rect().get_center())
	check(ui._tooltip_fixed and ui._has_modal() and not ui._skill_tooltip is GameUI.StatusPanel,"portrait opens original skills")
	await system_back()
	gm.end_session()
	surface.queue_free()
	await settle()
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
