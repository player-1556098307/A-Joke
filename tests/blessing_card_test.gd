## 验证整副祝福的图集和真实点击。覆盖长文案、缩放布局、重选和关闭。
extends Node

var passed := 0
var failed := 0
var surface := SubViewport.new()
var chosen: Array[String] = []

func check(ok: bool, detail: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL: ",detail)

func tap(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=pos
	surface.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		surface.push_input(event,true)

func _ready() -> void:
	surface.size = Vector2i(960,540)
	add_child(surface)
	var page := TowerRewardUI.new()
	surface.add_child(page)
	page.set_subtitle("疾风小樱    ·    第 12 层    ·    25 秒后自动选择")
	page.reward_selected.connect(func(data): chosen.append(data.id))
	var cards := page.get_reward_pool()
	var reduced := SettingsManager.reduced_fx
	SettingsManager.reduced_fx = false
	page.start_with_choices([cards[0],cards[12],cards[19]])
	await get_tree().process_frame
	var buttons := page._card_container.get_children()
	for b in buttons:
		tap(b.get_global_rect().get_center())
	check(chosen.is_empty() and page.visible,"no accidental pick while cards are hidden")
	await get_tree().create_timer(.38).timeout
	check(buttons.all(func(b): return not b.disabled and b.modulate.a==1),"all cards fully visible and enabled together")
	tap(buttons[1].get_global_rect().get_center())
	check(chosen==[cards[12].id],"physical click works after reveal")
	SettingsManager.reduced_fx = true
	var sources := {}
	for reward in cards:
		var art := TowerRewardUI.illustration(reward.id)
		check(art!=null,"illustration "+reward.id)
		if not art: continue
		var key := art.atlas.resource_path+str(art.region)
		check(not sources.has(key),"different illustration "+reward.id)
		sources[key]=true
		check(Rect2(Vector2.ZERO,art.atlas.get_size()).encloses(art.region),"inside atlas "+reward.id)
	check(sources.size()==20,"all twenty illustrations")
	for shape in [Vector2i(960,540),Vector2i(1200,540),Vector2i(960,720)]:
		surface.size = shape
		for i in cards.size():
			var options: Array[Dictionary] = [cards[i],cards[(i+1)%cards.size()],cards[(i+2)%cards.size()]]
			page.start_with_choices(options)
			await get_tree().process_frame
			await get_tree().process_frame
			var last := Rect2()
			for j in 3:
				var b: BlessingCard = page._card_container.get_child(j)
				var r := b.get_global_rect()
				var desc := b._desc
				check(b.title==options[j].name and b.rare==(options[j].tier=="elite"),"title and tier "+b.title)
				check(b.unique==options[j].get("unique",false),"unique mark "+b.title)
				check(surface.get_visible_rect().encloses(r) and not last.intersects(r) and not page._subtitle_label.get_global_rect().intersects(r),"card hitbox "+b.title)
				check(desc.get_visible_line_count()>=desc.get_line_count() and r.encloses(desc.get_global_rect()),"description fully visible "+b.title)
				last=r
			var index := i%3
			var card: BlessingCard = page._card_container.get_child(index)
			var target := card.get_global_rect()
			var n := chosen.size()
			var pos := target.position + target.size*Vector2(.5,[.3,.68,.84][index])
			tap(pos)
			tap(pos)
			check(chosen.size()==n+1 and chosen.back()==options[index].id and not page.visible,"one effect per double tap "+options[index].name)
	SettingsManager.reduced_fx = reduced
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
