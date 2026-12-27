# 由 Godot --main-pack 载入墨锋正式包。只在隔离预览进程中设置测试状态。
extends SceneTree

const CAST = ["minato","big_herta","sasuke","oberon","caster","emiya","shisui_new","mightgai"]
const SIZES = [Vector2i(1280,581),Vector2i(960,540),Vector2i(1280,720)]
const CASES = ["day","bare","one","three","five","dense","critical","pair","shield","aim","night","limit","tower"]
var registry
var tags
var gm
var sm
var ui
var field
var output
var snapshots = {}
var errors = 0

func _initialize():call_deferred("run")

func settle(n):
	for i in n:await process_frame

func begin(key):
	gm.end_session()
	var team = []
	var ids = CAST.duplicate()
	if key in ["pair","limit"]:ids[5]="minato"
	if key=="tower":ids=["minato","big_herta","oberon"]
	for id in ids:
		var chr = registry.get_character(id)
		team.append({"name":registry.short_name(chr),"character":chr,"is_human":true})
	if key=="tower":
		sm.last_game_config={}
		sm.last_tower_config={"players":team,"checkpoint":true,"run_seed":2}
		var level=load("res://scenes/tower/tower_battle.tscn").instantiate()
		level.fast_mode=true
		change_scene_to_node(level)
		await scene_changed
		ui=level._ui
	else:
		sm.last_game_config={"players":team,"allow_watch":true}
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		ui=current_scene.get_node("GameUI")
	field=ui.players_container
	await settle(15)

func assign_state(p, data):
	for k in data:
		if data[k] is Array:p.get(k).assign(data[k])
		else:p.set(k,data[k])

func configure(key):
	var cfg=root.get_node("SettingsManager")
	cfg.reduced_fx=true
	var crowded={"ftg_marked_by":[0],"jiedu_by":[1],"shield":2,"paralyze_turns":1,"burning":true}
	var states=[
		{},{"ftg_marked_by":[0],"shield":2,"paralyze_turns":1},crowded,
		{"night_curtain_active":true},{"shield":2},{"paralyze_turns":1},
		{"phantom_count":2},{"gate_count":3}
	]
	match key:
		"bare":states=[{},{},{},{},{},{},{},{}]
		"one":states=[{"shield":-1},{"ftg_marked_by":[0]},{"jiedu_by":[1]},{"night_curtain_active":true},{"shield":2},{"paralyze_turns":1},{"phantom_count":2},{"gate_count":3}]
		"three":states=[
			{"shield":2,"damage_double_next":true,"burning":true},states[1],
			{"jiedu_by":[1],"shield":3,"paralyze_turns":1},{"ftg_marked_by":[0],"night_curtain_active":true,"immune_next_attack":true},
			{"shield":4,"skill_disabled_turns":1,"burning":true},{"shield":-1,"knockdown_turns":2,"binding_field_turns":3},
			{"ftg_marked_by":[0],"paralyze_turns":1,"phantom_count":2},{"shield":1,"gate_count":4,"burning":true}]
		"five":
			states[4]={"shield":7,"skill_disabled_turns":1,"knockdown_turns":2,"damage_double_next":true,"burning":true,"bati_active":true}
			states[7]={"ftg_marked_by":[0],"shield":3,"paralyze_turns":1,"burning":true,"gate_count":3,"immortal_medal":true}
		"dense","night":
			states=[
				{"shield":3,"damage_double_next":true,"nine_tails_stage":2,"burning":true},
				{"ftg_marked_by":[0],"immune_next_attack":true,"paralyze_turns":1,"skill_disabled_turns":2,"bati_active":true},
				crowded,{"shield":4,"knockdown_turns":1,"night_curtain_active":true,"immortal_medal":true},
				{"jiedu_by":[1],"shield":-1,"skill_disabled_turns":1,"immune_next_attack":true,"burning":true},
				{"shield":2,"paralyze_turns":1,"burning":true,"binding_field_turns":3,"damage_double_next":true},
				{"ftg_marked_by":[0],"shield":3,"phantom_count":2,"damage_double_next":true},
				{"counter_stance":true,"shield":3,"gate_count":6,"burning":true,"berserker":true}]
		"critical":
			states[0]={"shield":2,"skill_disabled_turns":1}
			states[3]={"night_curtain_active":true,"knockdown_turns":1}
			states[5]={"paralyze_turns":2,"burning":true}
			states[7]={"skill_disabled_turns":1,"gate_count":3}
		"pair","limit":
			states[2]={"ftg_marked_by":[0,5],"shield":2,"paralyze_turns":1}
			states[5]={"ftg_marked_by":[0]}
			states[6]={"ftg_marked_by":[0,5],"phantom_count":2}
			states[1]={"ftg_marked_by":[0,5],"shield":5,"skill_disabled_turns":2,"burning":true}
		"shield":
			states[2].shield=12
			states[1]={"ftg_marked_by":[0],"shield":18,"skill_disabled_turns":1,"damage_double_next":true,"burning":true}
			states[6]={"ftg_marked_by":[0],"shield":32,"phantom_count":2,"stomp_active":2}
			states[4]={"shield":-1}
			states[7]={"shield":10,"gate_count":7,"knockdown_turns":1}
		"tower":
			states=[{"shield":2,"damage_double_next":true},{"shield":-1,"immune_next_attack":true},{"night_curtain_active":true}]
	for i in field.seats.size():
		var p=gm.get_player(field.seats[i])
		if key!="tower":
			if key!="bare":
				p.hp=[6.5,5,4,3,5,1.5,4.5,11][i]
				if key=="critical":p.hp=[.5,2,1,2,5,1,4,4][i]
				if i==7 and key=="dense":p.hp=11.5
				p.energy=[3,2,1,2,5,0,2,4][i]
				if key in ["dense","night","shield"]:p.energy=[10,2,12,6,7,10,5,8][i]
			p.night_curtain_active=false
			if i==0:p.ftg_marks=3 if key=="bare" else (0 if key=="critical" else (12 if key=="shield" else 2))
		if i<states.size():assign_state(p,states[i])
		elif i>=3:assign_state(p,{"ftg_marked_by":[0],"shield":6,"jiedu_by":[1],"burning":true})
	if key=="limit":
		var p=gm.get_player(2)
		for r in tags.schema.items:
			match r.value:
				"owners":p.get(r.field).assign([0,5] if r.field=="ftg_marked_by" else [1])
				"delayed":p.delayed_damages.assign([{"damage":1.5,"attacker_id":0,"trigger_in":2}])
				"copy":p.projected_skill=gm._get_skill_by_name(gm.get_player(0),"飞雷神")
				"flag","double","once":p.set(r.field,true)
				_:p.set(r.field,2)
	if key=="night":
		field.stage.garden.time_of_day=.5
		field.stage.garden.seek=-1.
	ui._refresh_all_cards()
	if key=="aim":
		ui._odd_even_panel.hide()
		ui._on_action_required(0)
		ui._show_target_panel(0,gm._get_skill_by_name(gm.get_player(0),"飞雷神"))
	await settle(4)
	cfg.reduced_fx=false

func save_frame(key, dims):
	var tag = key+"-"+str(dims.x)+"x"+str(dims.y)
	var anchors={}
	var unit_id=-1
	for id in field.seats:
		var u=field.cards[id]
		var center=u.foot_anchor()
		anchors[str(id)]=[center.x,center.y,u.visible_badges]
		if unit_id<0 and u.visible_badges:unit_id=id
		# Hide the marking layer only. Keep the real footprint, turn and focus ring.
		u.badge_canvas.self_modulate=Color.TRANSPARENT
	paused=true
	Engine.time_scale=0.
	await process_frame
	await RenderingServer.frame_post_draw
	var clean=root.get_texture().get_image()
	if clean.get_size()!=dims:errors+=1
	if clean.save_webp(output+"/foot-"+tag+".webp",false):errors+=1
	paused=false
	Engine.time_scale=1.
	var dock=[]
	if unit_id>=0:
		ui._inspect_badge(unit_id,0)
		await settle(3)
		var panel=ui._skill_tooltip
		dock=[panel.position.x,panel.position.y,panel.size.x,panel.size.y]
		if key=="aim":
			panel.hide()
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_webp(output+"/foot-"+tag+"-detail.webp",false):errors+=1
		ui._hide_skill_tooltip()
	for id in field.seats:field.cards[id].badge_canvas.self_modulate=Color.WHITE
	snapshots[tag]={"positions":anchors,"dock":dock}
	print("FRAME ",tag," ",ui.size," ",anchors.size()," players")
	await settle(2)

func run():
	var args=OS.get_cmdline_user_args()
	output=args[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.borderless=true
	root.position=Vector2i(-4800,-4100)
	gm=root.get_node("GameManager")
	sm=root.get_node("SceneManager")
	registry=load("res://data/character_registry.gd")
	tags=load("res://ui/four_tags.gd")
	var cfg=root.get_node("SettingsManager")
	cfg.sfx_enabled=false
	root.get_node("Soundscape")._enabled=false
	cfg.gesture_timeout=60
	cfg.reduced_fx=false
	cfg.anim_speed=1.
	for key in CASES:
		root.size=SIZES[0]
		await begin(key)
		await configure(key)
		for dim in SIZES:
			root.size=dim
			root.position=Vector2i(-4800,-4100)
			await settle(5)
			await save_frame(key,dim)
		if args.size()>1 and args[1]=="sample":break
	gm.end_session()
	sm.last_game_config={}
	sm.last_tower_config={}
	ui=null
	field=null
	registry=null
	tags=null
	unload_current_scene()
	root.get_node("Soundscape").stop_audio()
	root.get_node("SFXManager").stop_audio()
	var f=FileAccess.open(output+"/data.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(snapshots))
	f.close()
	await settle(16)
	print("SNAPSHOTS ",snapshots.size()," FAIL=",errors)
	quit(1 if errors else 0)
