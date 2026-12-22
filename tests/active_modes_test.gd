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
	for shape in [Vector2i(960,540),Vector2i(1200,540),Vector2i(1260,540),Vector2i(960,600),Vector2i(960,720)]:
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
		for button in home._rail:
			var r: Rect2 = button.get_global_rect()
			check(window.get_visible_rect().encloses(r) and r.size.y>=44,"footer hit area "+button.name)
			check(not boxes.any(func(other): return other.intersects(r)),"footer overlap "+button.name)
			boxes.append(r)
	for button in home._buttons:
		for part in ["Shadow","Ticket/Letterpress","Ticket/Emblem","Ticket/Heading","Ticket/Description","Ticket/Stub"]:
			var layer := button.get_node_or_null(part) as Control
			check(layer!=null and layer.mouse_filter==Control.MOUSE_FILTER_IGNORE,"non-blocking "+part)
	window.size=Vector2i(1200,540)
	await get_tree().process_frame
	_check_boot(window,home)
	home.queue_free()
	await get_tree().process_frame
	await _check_menu_themes(window)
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

func _check_boot(window: SubViewport,home: Control) -> void:
	if not home.has_node("BootTicket"):
		home._reveal_boot()
	var ticket = home.get_node("BootTicket")
	ticket._frame(.62)
	check(home._cover.actors.modulate.a>0 and home._stack.modulate.a==0,"cast appears ahead of controls")
	# 20∶9 的旧误触点 (350,561)。只计激活次数，不让测试切换到选人场景。
	ticket._frame(.327)
	check(home._stack.modulate.a==0.0 and home._cover.actors.modulate.a==0.0,"ticket clears before actors and actions")
	var entry := home.find_child("BtnPvE",true,false) as ModePortal
	var hover := InputEventMouseMotion.new()
	hover.position = home.find_child("BtnTower",true,false).get_global_rect().get_center()
	hover.global_position = hover.position
	window.push_input(hover,true)
	check(entry.active,"hidden tower cannot steal initial selection")
	for link in entry.pressed.get_connections():
		entry.pressed.disconnect(link.callable)
	var hits := []
	entry.pressed.connect(func(): hits.append(1))
	for i in 2:
		for down in [true,false]:
			var click := InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=down
			click.position=Vector2(350,561)*.75
			window.push_input(click,true)
		check(hits.size()==i,"first click only skips, next click activates once")
	check(not ticket.visible and home._stack.modulate.a==1.0 and home._cover.actors.modulate.a==1.0 and home.get_node("Cover/AJOKE").visible,"skip restores full menu")

func _check_menu_themes(window: SubViewport) -> void:
	# 模拟从配置启动，不把测试选择写回用户目录。
	var saved_theme := SettingsManager.menu_theme
	var reduced := SettingsManager.reduced_fx
	var pair := SceneManager.cover_pair.duplicate()
	var cast = preload("res://ui/menu/cover_cast.gd")
	check(pair.size()==2 and pair[0]!=pair[1],"two different players")
	for id in cast.POOL:
		check(ResourceLoader.exists("res://assets/sky/menu/cast/"+id+".png"),"independent art "+id)
		var actor = cast.Actor.new()
		actor.configure(id)
		for left in [true,false]:
			check(_hand_stays_on_side(actor,left),"forearm stays on its side "+id)
		actor.free()
	var subjects := ["Whale","Medusa","Astrolabe","StairsRoute"]
	var skies := ["clouds","ocean","storm","stairs_sky"]
	for i in subjects.size():
		SettingsManager.menu_theme = i
		SettingsManager.reduced_fx = true
		var menu = preload("res://scenes/main_menu.tscn").instantiate()
		window.add_child(menu)
		await get_tree().process_frame
		var cover = menu.get_node("Cover")
		check(not menu.find_child("Theme0",true,false),"themes only in settings")
		check(cover.sky.get_node_or_null(subjects[i])!=null,"art for "+subjects[i])
		if i==cover.Backdrop.ThemeId.STAIRS:
			for layer in ["StairsSky","StairsRoute"]:
				var plate := cover.sky.get_node_or_null(layer) as Sprite2D
				check(plate!=null and plate.texture!=null and plate.texture.get_size()==Vector2(2880,900),"full-width "+layer)
		check(not cover.sky.is_processing() and not cover.actors.is_processing(),"reduced effects "+subjects[i])
		check(SceneManager.cover_pair==pair,"same pair after return")
		menu.queue_free()
		await get_tree().process_frame
		var settings = preload("res://scenes/settings.tscn").instantiate()
		window.add_child(settings)
		await get_tree().process_frame
		check(settings._tabs.get_global_rect().end.x <= settings._body.global_position.x,"settings navigation left of paper")
		check(settings.get_node("Scenery").texture.resource_path.ends_with(skies[i]+".png"),"settings landscape "+skies[i])
		check(settings._scroll.get_rect().end.y >= settings._body.size.y-24,"no reserved footer or tip")
		settings._show_tab(3)
		await get_tree().process_frame
		await get_tree().process_frame
		var preview = settings.find_child("CoverPreview",true,false)
		check(settings.find_child("Theme"+str(i),true,false).button_pressed,"selected theme "+subjects[i])
		check(preview.sky.get_node_or_null(subjects[i])!=null,"matching preview "+subjects[i])
		check(preview.get_global_rect().end.y <= settings.find_child("Theme0",true,false).global_position.y,"theme choices below preview")
		check(absf(preview.size.x*0.45-preview.size.y)<1.0,"cover preview proportions")
		for slot in 2:
			check(preview.actors.get_child(slot).name==pair[slot].to_pascal_case(),"preview player "+str(slot))
		settings.queue_free()
		await get_tree().process_frame
	SettingsManager.menu_theme = saved_theme
	SettingsManager.reduced_fx = reduced

func _hand_stays_on_side(actor: Node2D, left: bool) -> bool:
	var hand := actor.get_node("Shoulder/Forearm") as Polygon2D
	for shape in [Vector2(550,247.5),Vector2(960,432),Vector2(960,600),Vector2(1260,432)]:
		actor.fit(Rect2(Vector2.ZERO,shape),left)
		for frame in 48:
			actor.pose(frame*.16,left)
			var xform: Transform2D = actor.transform*hand.get_parent().transform*hand.transform
			for vertex in hand.polygon:
				var point := xform*(vertex+hand.offset)
				if (point.x<shape.x*.5)!=left: return false
	return true
