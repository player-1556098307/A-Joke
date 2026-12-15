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

func touch(p: Vector2, down: bool) -> void:
	var finger := InputEventScreenTouch.new()
	finger.position=p
	finger.pressed=down
	view.push_input(finger,true)
	var ev := InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	ev.position=p
	ev.pressed=down
	view.push_input(ev,true)

func drag(p: Vector2, distance: float) -> void:
	touch(p,true)
	for i in 6:
		var delta := Vector2(0,distance/6)
		p+=delta
		var move := InputEventScreenDrag.new()
		move.position=p
		move.relative=delta
		view.push_input(move,true)
		var mouse := InputEventMouseMotion.new()
		mouse.button_mask=MOUSE_BUTTON_MASK_LEFT
		mouse.position=p
		mouse.relative=delta
		view.push_input(mouse,true)
		await get_tree().process_frame
	touch(p,false)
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
		scene.queue_free()
		await get_tree().process_frame
	print("PASS=%d FAIL=%d" % [passed,errors])
	get_tree().quit(1 if errors else 0)
