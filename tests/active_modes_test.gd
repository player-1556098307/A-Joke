extends Node

var passed := 0
var errors := 0

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		print("FAIL: ",message)
		errors += 1

func _ready() -> void:
	var window := SubViewport.new()
	window.size = Vector2i(960,540)
	add_child(window)
	var home = preload("res://scenes/main_menu.tscn").instantiate()
	window.add_child(home)
	var active := ["BtnPvE","BtnPvP","BtnTower"]
	check(home.MODES.size()==active.size(),"three modes only")
	check(home.find_child("BtnHGW*",true,false)==null,"no retired entry")
	for shape in [Vector2i(960,540),Vector2i(1200,540),Vector2i(960,720)]:
		window.size = shape
		await get_tree().process_frame
		await get_tree().process_frame
		var boxes: Array[Rect2] = []
		for i in active.size():
			var button := home.find_child(active[i],true,false) as Button
			check(button!=null and not button.disabled and button.is_visible_in_tree(),"entry available " + active[i])
			if button:
				var rect := button.get_global_rect()
				check(window.get_visible_rect().encloses(rect) and rect.size.y>=44,"visible tap surface")
				check(not boxes.any(func(r): return r.intersects(rect)),"no overlap")
				boxes.append(rect)
			check(ResourceLoader.exists(home.MODES[i][4]),"registered mode scene")
	home.queue_free()
	var roster = preload("res://scenes/character_select.tscn").instantiate()
	window.add_child(roster)
	await get_tree().process_frame
	check(roster.all_characters.size()==CharacterRegistry.list().size(),"full classic roster")
	check(roster.selected_character!=null and not roster._start.disabled,"start available")
	roster._demo.pressed.emit()
	check(roster._featured.size()==4 and roster._fixed and roster.ai_count==3,"four-character rehearsal")
	roster._demo.pressed.emit()
	roster._count(12)
	check(roster.ai_count==7,"up to eight participants")
	var titles := {}
	var profiles := 0
	for item in CharacterRegistry.list():
		var title := CharacterRegistry.short_name(item.resource)
		check(not titles.has(title),item.id+" distinct battle name")
		titles[title]=true
		roster._select_character(item.resource)
		check(roster._details._rows.get_child_count()==item.resource.skills.size(),item.id+" skill count")
		check(roster._details._portrait.identity==item.id,item.id+" portrait")
		var details: CharacterPreview=roster._details
		if item.id not in ProfileArt.IDS:
			check(not details._expand.visible and not details._gallery.visible,item.id+" no unrelated figure")
			continue
		profiles+=1
		details._expand.pressed.emit()
		await get_tree().process_frame
		var gallery:=details._gallery
		check(gallery.visible and not details._skills.visible,item.id+" opens in place")
		check(gallery._id==item.id and gallery._sheet.get_size()==Vector2(1254,1254),item.id+" correct art atlas dimensions")
		if item.id=="mightgai":
			gallery._form.pressed.emit()
			check(gallery._id=="mightgai_gate" and roster.selected_character==item.resource,"second appearance is cosmetic")
		gallery._return.pressed.emit()
		check(not gallery.visible and details._skills.visible and details._expand.visible,item.id+" return to skills")
	check(profiles==17,"profile count")
	window.size=Vector2i(960,540)
	await get_tree().process_frame
	roster._select_character(CharacterRegistry.get_character("edohashirama"))
	await get_tree().process_frame
	await get_tree().process_frame
	var long_list: ScrollContainer=roster._details._skills
	long_list.scroll_vertical=70
	await get_tree().process_frame
	var before_scroll:=long_list.scroll_vertical
	roster._details._expand.pressed.emit()
	await get_tree().process_frame
	roster._details._gallery._return.pressed.emit()
	await get_tree().process_frame
	check(before_scroll>0 and before_scroll==long_list.scroll_vertical,"portrait preserves skill scroll position %d -> %d, height=%d, max=%d" % [before_scroll,long_list.scroll_vertical,long_list.size.y,long_list.get_v_scroll_bar().max_value])
	print("PASS=%d FAIL=%d" % [passed,errors])
	get_tree().quit(1 if errors else 0)
