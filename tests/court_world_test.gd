## 正式回合场的三维投影、动画时序、回溯和简化模式检查。
extends Node

var pass_count:=0
var failed:=0
var screen:=SubViewport.new()

func check(ok:bool,what:String) -> void:
	if ok:pass_count+=1
	else:
		failed+=1
		print("FAIL ",what)

func frames(n:int) -> void:
	for i in n:await get_tree().process_frame

func check_geometry(yard:Node3D) -> void:
	var triangles:=0
	var collapsed:=0
	for item in yard.get_children():
		if not item is MeshInstance3D or not item.mesh is ArrayMesh:continue
		var data:Array=item.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			var a:=points[indices[i]]
			var b:=points[indices[i+1]]
			var c:=points[indices[i+2]]
			triangles+=1
			if (b-a).cross(c-a)==Vector3.ZERO:collapsed+=1
	check(triangles>0 and collapsed==0,"static scene contains no collapsed faces (%d of %d)"%[collapsed,triangles])

func _ready() -> void:
	var reduced:=SettingsManager.reduced_fx
	SettingsManager.reduced_fx=false
	SettingsManager.anim_speed=1.
	var team:=[]
	for id in ["minato","big_herta","shisui_new","sakura","emiya","mightgai","oberon","caster"]:
		team.append({"character":CharacterRegistry.get_character(id),"name":id,"is_human":true})
	screen.size=Vector2i(960,540)
	add_child(screen)
	SceneManager.last_game_config={"players":team}
	var scene:=preload("res://scenes/main.tscn").instantiate()
	screen.add_child(scene)
	await frames(5)
	var ui:GameUI=scene.get_node("GameUI")
	var arena:=ui.players_container
	var stage:=arena.stage
	check(stage.active and stage.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and stage.figures.size()==8,"8 fighters in the live 3D viewport")
	check(stage.garden.light.shadow_enabled and stage.garden.clouds.size()>1,"sun and drifting clouds")
	check_geometry(stage.garden)
	var temple:=preload("res://ui/court/garden.gd").new()
	temple.temple=true
	screen.add_child(temple)
	check_geometry(temple)
	temple.free()
	var start:=stage.garden.clouds[0].position
	var sun:=stage.garden.light.global_basis
	for shape in [Vector2i(960,720),Vector2i(1189,540),Vector2i(1600,540),Vector2i(960,540)]:
		screen.size=shape
		for view in 3:
			stage.view=view
			stage.tilt=[0.,1.,-.74][view]
			await frames(3)
			for id in arena.seats:
				var base:Vector3=stage.figures[id].position
				var foot:Vector2=stage.camera.unproject_position(base)*arena.size/Vector2(stage.viewport.size)
				var unit:ArenaUnit=arena.cards[id]
				check(foot.distance_to(unit.position+unit.size*Vector2(.5,1.))<1.1,"projected foot and hit area agree")
				check(absf(base.x)<8. and absf(base.z)<6.85,"fighters inside clear space %s %s %s %s"%[id,shape,view,base])
	check(start!=stage.garden.clouds[0].position and sun!=stage.garden.light.global_basis,"wind and daylight advance independently of input")
	var target:=GameManager.get_player(1)
	target.ftg_marked_by.assign([0])
	target.jiedu_by.assign([2])
	target.shield=2
	target.paralyze_turns=1
	ui._refresh_all_cards()
	var marked:ArenaUnit=arena.cards[1]
	check(marked.badges.size()==4 and marked.mark_labels(true).size()==2,"status icons preserve owner details")
	marked.set_intent("就绪")
	arena.aim(GameManager._get_skill_by_name(GameManager.get_player(0),"螺旋丸"))
	await frames(2)
	check(marked.status_box.has_area() and marked._has_point(marked.status_box.get_center()) and marked.badges.size()==4,"status strip stays interactive while aiming")
	arena.reveal(1,1)
	var hand:TextureRect=marked.get_child(-1)
	check(not hand.get_rect().intersects(marked.status_box),"gesture clears the status symbols")
	arena.aim(null)
	check(ArenaFX.defense({"invincible":true,"shield_absorbed":2})=="无敌","immunity is not a shield")
	check(ArenaFX.defense({"clone_destroyed":true,"shield_absorbed":1})=="分身挡伤","clone absorption")
	for i in 8:GameManager.submit_odd_even(i,i in [0,7])
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	await frames(2)
	check(arena.cards[0].advancing and arena.cards[7].advancing and not arena.cards[2].advancing,"only the two advancing players stay highlighted")
	check(not arena.get_children().any(func(n):return n is Label and n.text=="晋级"),"advancement stays on the nameplate, clear of the hand")
	GameManager.get_player(0).energy=2
	GameManager.submit_gesture(0,PlayerState.Gesture.ROCK)
	GameManager.submit_gesture(7,PlayerState.Gesture.SCISSORS)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	var actor:=GameManager.get_player(0)
	var spell:=GameManager._get_skill_by_name(actor,"螺旋丸")
	var before:=target.hp
	target.shield=0
	check(GameManager.submit_action(0,PlayerState.ActionType.USE_SKILL,actor.get_all_skills().find(spell),1),"cast accepted")
	check(target.hp==before-3 and actor.energy==0 and stage.fx.shots.size()==1,"real combat cost and hit occur once")
	check(stage.fx.shots[0].kind=="vortex" and stage.rush.has(0),"Minato rush with a visible vortex")
	for i in 3:stage.fx.advance(.06,stage.camera,.25)
	check(stage.fx.orb.visible and stage.fx.pulses.is_empty(),"orb forms before contact")
	check(stage.fx.radius<stage.fx.shots[0].a.y*.56 and marked.trail_age>.33,"charge is hand-sized and the HP trail waits for impact")
	for i in 4:stage.fx.advance(.06,stage.camera,.25)
	check(not stage.fx.orb.visible and stage.fx.shock_age<.2,"contact displaces leaves and marks floor")
	arena.rewind()
	check(stage.fx.shots.is_empty() and stage.rush.is_empty() and stage.fx.shock_age>5.,"rewind clears pending visuals")
	ui._on_menu_pressed()
	var toggle:Button=ui._menu_dialog.find_child("Lighting",true,false)
	var view_button:Button=toggle.get_parent().get_child(toggle.get_index()+1)
	toggle.pressed.emit()
	await frames(2)
	check(not stage.visible and arena.court.visible and marked.actor.self_modulate.a==1.,"2D fallback restores sprites")
	check(view_button.disabled,"static mode disables 3D-only actions")
	toggle.pressed.emit()
	await frames(2)
	check(not view_button.disabled,"3D actions return on resume")
	ui._menu_dialog.queue_free()
	check(stage.visible and not arena.court.visible and stage.figures.size()==8,"3D can be restored in place")
	for kind in ArenaFX.ELEMENTS:
		stage.aim_cast(0,1,kind,ArenaFX.COLORS[kind],ArenaFX.IMPACT,false,true)
		for i in 7:stage.fx.advance(.06,stage.camera,.25)
		check(stage.fx.shots.is_empty() and stage.fx.pulses.back().kind==kind and stage.fx.field.get_surface_count()>0,"impact geometry for "+kind)
		stage.fx.reset()
	var old_character:=target.character
	target.character=load("res://resources/characters/tower/术师.tres").duplicate()
	marked.refresh()
	await frames(2)
	var model:MeshInstance3D=stage.figures[1].get_child(0)
	check(not marked.actor.sheet and model.visible and model.material_override.get_shader_parameter("medallion"),"portrait-only enemy has a lit figure")
	target.character=old_character
	marked.refresh()
	await frames(2)
	check(marked.actor.sheet and not model.material_override.get_shader_parameter("medallion"),"sprite returns after replacing a portrait")
	target.hp-=1.5
	ui._on_nine_tails_attack(0,1,.5,[1])
	check(stage.garden.domain>0. and stage.fx.shots.back().kind=="ember","limited skill changes the lighting and launches a strike")
	check(arena.get_children().any(func(n):return n is Label and n.text=="−1.5"),"nine tails shows the actual total HP loss")
	arena.rewind()
	SettingsManager.reduced_fx=true
	await frames(2)
	check(not stage.active and ui._odd_even_panel.visible,"reduced effects preserve input")
	SettingsManager.reduced_fx=reduced
	GameManager.end_session()
	scene.queue_free()
	await frames(4)
	print("PASS=%d FAIL=%d"%[pass_count,failed])
	get_tree().quit(1 if failed else 0)
