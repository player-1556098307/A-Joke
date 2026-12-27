## 使用真实界面与事件回调，检查战报的角色归属、保密、读数和滚动。
extends "res://tests/arena_input_test.gd"

func _ready() -> void:
	var saved:=SettingsManager.reduced_fx
	SettingsManager.reduced_fx=true
	surface.size=Vector2i(960,540)
	add_child(surface)
	gm=GameManager
	ui=preload("res://scenes/game_ui.tscn").instantiate()
	surface.add_child(ui)
	await start(["mightgai","minato","minato","caster"])
	await click(ui.hud.toggle.get_global_rect().get_center())
	check(ui.hud._log_open and ui.log_scroll.is_visible_in_tree(),"report opens")
	check(not ui.get_node("LogPanelBg").get_rect().intersects(ui.gesture_panel.get_rect()),"hands stay usable")
	await click(ui.btn_rock.get_global_rect().get_center())
	check(not ui._log_entries.any(func(e):return e.art.get("hand",0)),"conceal hands before reveal")
	for i in [1,2,3]:gm.submit_gesture(i,PlayerState.Gesture.SCISSORS)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	await settle()
	check(ui._log_entries.filter(func(e):return e.art.get("hand",0)).size()==4,"one image per revealed gesture")
	check(ui._log_entries.filter(func(e):return e.art.get("round_header",false)).size()==1,"one header per round")
	check(ui._log_entries.any(func(e):return e.art.get("result","")=="行动权"),"winner highlighted")
	var before:=ui._log_entries.size()
	var effects:Array[Dictionary]=[
		{"attacker_id":0,"target_id":1,"skill_name":"普攻","effect_type":SkillEffect.EffectType.DAMAGE,"result":{"damage_dealt":1.25,"shield_absorbed":0.5,"remaining_hp":5.75}},
		{"attacker_id":3,"target_id":2,"skill_name":"治疗","effect_type":SkillEffect.EffectType.HEAL,"result":{"heal_amount":1.5,"remaining_hp":7.5}},
	]
	ui._on_skill_applied(effects)
	await settle()
	check(ui._log_entries.size()==before+2,"one record per effect")
	var a:Dictionary=ui._log_entries[-2]
	var b:Dictionary=ui._log_entries[-1]
	check(a.art.other.name==b.art.other.name and a.art.other.seat==2 and b.art.other.seat==3,"duplicate names use actual seat ids")
	check(a.art.result=="−1.25" and b.art.result=="+1.5","damage and recovery keep fractions")
	check("0.5" in a.text and "5.75" in a.text,"block and remaining life retained")
	var row:GameUI.LogRow=ui._log_rows[-1]
	await click(row._main.get_global_rect().get_center())
	await settle()
	check(row._detail.is_visible_in_tree() and row._detail.text==b.text,"tap opens the original message")
	check(row.get_global_rect().end.y<=ui.log_scroll.get_global_rect().end.y+1,"last detail scrolls into view")
	ui.hud.log_filter.select(2)
	ui.hud.log_filter.item_selected.emit(2)
	await settle()
	check(ui._log_filter_pid==1 and ui._log_rows.any(func(r):return r._entry==a) and not ui._log_rows.any(func(r):return r._entry==b),"filter distinguishes duplicate targets")
	ui.hud.log_filter.select(0)
	ui.hud.log_filter.item_selected.emit(0)
	await settle()
	ui.log_scroll.scroll_vertical=0
	ui._append_log("未知事件",GameUI.LT_STATUS,0,["附加内容"])
	await settle()
	check(ui.log_scroll.scroll_vertical==0 and ui._log_rows[-1].get_child(0).text.contains("附加内容"),"fallback text and manual scroll position")
	for dim in [Vector2i(1189,540),Vector2i(960,540),Vector2i(960,720)]:
		surface.size=dim
		await settle()
		var panel:Rect2=ui.get_node("LogPanelBg").get_rect()
		check(surface.get_visible_rect().encloses(panel) and panel.encloses(ui.log_scroll.get_rect()),"panel within safe area")
		check(not panel.intersects(ui.action_panel.get_rect()) and not panel.intersects(ui.hud.toggle.get_rect()),"action and toolbar exposed")
	await click(ui.hud._close_log.get_global_rect().get_center())
	check(not ui.hud._log_open and ui.action_panel.visible,"closing leaves action intact")
	await start(["mightgai","minato","minato","caster","emiya","hashirama","sasuke","oberon"])
	await click(ui.hud.toggle.get_global_rect().get_center())
	var visible:=ui._log_rows.filter(func(r):return r.visible)
	check(visible[-1].get_child(0).text.contains("8 人"),"phase announcements share one line")
	for id in 8:gm.submit_odd_even(id,id==1)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	await settle()
	visible=ui._log_rows.filter(func(r):return r.visible)
	var solo:GameUI.LogRow=visible[-1]
	check(solo._combined and solo._entry.art.actor.seat==2,"solo advancement and winner share one summary")
	check(solo._detail.text.contains("手心") and solo._detail.text.contains("手背") and solo._detail.text.contains("获胜方"),"all revealed hands and raw winner available")
	var different:=GameUI.LogRow.action(2,"本轮胜出",GameUI.Mark.WIN,"行动权")
	different.resolved=true
	check(not solo.combine({"art":different}),"forced winner on another seat is separate")
	await system_back()
	check(not ui.hud._log_open,"back collapses report")
	gm.end_session()
	surface.queue_free()
	await settle()
	SettingsManager.reduced_fx=saved
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
