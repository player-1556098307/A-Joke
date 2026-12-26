## 模拟从角色卡内部开始的触摸。滑动只滚动，轻点只选一次。
extends Node

var errors := 0
var passed := 0
var view := SubViewport.new()
var picked := 0

func check(ok: bool, message: String) -> void:
	if ok: passed+=1
	else:
		print("FAIL: ",message)
		errors+=1

func touch(p: Vector2, down: bool, emulate_mouse := true) -> void:
	var finger := InputEventScreenTouch.new()
	finger.position=p
	finger.pressed=down
	view.push_input(finger,true)
	if not emulate_mouse: return
	var ev := InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	ev.position=p
	ev.pressed=down
	view.push_input(ev,true)

func drag(p: Vector2, distance: float, steps := 6, emulate_mouse := true) -> void:
	touch(p,true,emulate_mouse)
	for i in steps:
		var delta := Vector2(0,distance/steps)
		p+=delta
		var move := InputEventScreenDrag.new()
		move.position=p
		move.relative=delta
		view.push_input(move,true)
		if emulate_mouse:
			var mouse := InputEventMouseMotion.new()
			mouse.button_mask=MOUSE_BUTTON_MASK_LEFT
			mouse.position=p
			mouse.relative=delta
			view.push_input(mouse,true)
		await get_tree().process_frame
	touch(p,false,emulate_mouse)
	await get_tree().process_frame

func _ready() -> void:
	view.size=Vector2i(1080,540)
	add_child(view)
	for path in ["character_select","tower/tower_select","net/room"]:
		var scene = load("res://scenes/"+path+".tscn").instantiate()
		view.add_child(scene)
		var roster: SkyRoster=scene._roster
		roster.picked.connect(func(_cd): picked+=1)
		await get_tree().process_frame
		await get_tree().process_frame
		roster.scroll_vertical=0
		await get_tree().process_frame
		var p := roster.get_global_rect().position+Vector2(64,76)
		var start := picked
		await drag(p,-29)
		check(roster.scroll_vertical>8,path+" drag inside a single card")
		check(picked==start,path+" dragging does not select")
		await drag(p+Vector2(0,114),-135)
		check(roster.scroll_vertical>100,path+" can cross card boundaries")
		check(picked==start,path+" no selection after large drag")
		await get_tree().create_timer(.29).timeout
		roster.scroll_vertical=0
		await get_tree().process_frame
		var slot: Button = roster._grid.get_child(0)
		var center:=slot.get_global_rect().get_center()
		touch(center,true)
		touch(center,false)
		await get_tree().process_frame
		check(picked==start+1,path+" tap selects exactly once")
		var next := roster._grid.get_child(1) as Button
		await drag(next.get_global_rect().get_center(),-8,4)
		check(roster.scroll_vertical>=8 and picked==start+1,path+" 8px is a drag, not a pick")
		var gap := Vector2((slot.get_global_rect().end.x+next.global_position.x)*.5,center.y)
		touch(gap,true)
		var stopped := roster.scroll_vertical
		await get_tree().create_timer(.1).timeout
		check(roster.scroll_vertical==stopped,path+" touching the gap stops inertia")
		touch(gap,false)
		await drag(gap,-36)
		check(roster.scroll_vertical>=stopped+24 and picked==start+1,path+" gap scrolls without selecting")
		# 只推触摸事件，防止鼠标模拟掩盖触屏失效。
		await get_tree().create_timer(.29).timeout
		roster.scroll_vertical=0
		await get_tree().process_frame
		await drag(center,-32,4,false)
		check(roster.scroll_vertical>=32 and picked==start+1,path+" touch-only drag scrolls without picking")
		scene.queue_free()
		await get_tree().process_frame
	print("PASS=%d FAIL=%d" % [passed,errors])
	get_tree().quit(1 if errors else 0)
