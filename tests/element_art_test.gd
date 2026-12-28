## 变速施法、溅射与拦截共用正式战场的批次和命中逻辑。
extends Node

const Effects=preload("res://ui/court/impact.gd")
const START:=Vector3(-3.,.9,0.)
const FOOT:=Vector3(2.,0.,0.)
const END:=FOOT+Vector3.UP*.78
var fx:=Effects.new()
var camera:=Camera3D.new()
var passed:=0
var failed:=0

func check(ok:bool,title:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL ",title)

func tick(dt:float) -> void:
	fx.advance(dt,camera,.22)

func test_contact_axis() -> void:
	# 起步在目标的另一侧，走过纵深后从内侧水平出手。不能沿原来的座位连线反冲。
	for side:float in [-1.,1.]:
		var a:=END+Vector3(.36*side,.12,-4.)
		var reach:=Vector3(-side,0.,4.)
		fx.reset()
		fx.cast(a,END,FOOT,"comet",Color.RED,.65,true,true,reach,false,"夜凯")
		tick(.65)
		check(fx.pulses[0].pose.basis.x.normalized().x*side>.99,"horizontal contact after crossing depth")
		fx.reset()
		fx.cast(a,END,FOOT,"ward",Color.GOLD,.5,false,true,reach,false,"千鸟")
		tick(.499)
		var edge:=FOOT.x-.62*side
		check(absf(fx.lantern.position.x-edge)<.011,"flight ends on the near shield face")
		tick(.001)
		check(absf(fx.lantern.position.x-edge)<.011,"blocked energy stays on the same face")

func test_hand_contact() -> void:
	for key in ["普攻","怪力","铁锤","须佐能乎·斩"]:
		fx.reset()
		var point:=FOOT+Vector3(-.26,.13 if key=="怪力" else .84,-.29)
		fx.cast(START,END,FOOT,ArenaFX.visual(key),Color.GOLD,.4,key=="怪力",true,Vector3(4.,0.,0.),false,key,0)
		fx.grip(0,point,Vector3.ZERO)
		tick(.397)
		check(fx.lantern.position.is_equal_approx(point),"melee light follows wrist "+key)
		tick(.003)
		var glow:=fx.lantern.position
		if key=="须佐能乎·斩":point+=Vector3(.12,.205,0.)
		check(glow.distance_to(point)<.005,"energy meets posed hand or blade "+key)
		var pulse:Dictionary=fx.pulses[0]
		var center:Vector3=pulse.pose.origin+pulse.pose.basis.y*pulse.phase
		check(center.distance_to(point)<.005,"off-axis flash stays on the same contact "+key)
		check(fx.pulses[0].point==FOOT,"ground identity for confirmed finish "+key)
	for key in ["木人之术","重劈","蛙组手","飞雷神拔除","飞雷神聚"]:
		fx.reset()
		if key.begins_with("飞雷神"):fx.burst(FOOT,"seal",Color.GOLD,false,false,key)
		else:fx.cast(START,END,FOOT,ArenaFX.visual(key),Color.GOLD,.24,false,true,Vector3.ZERO,false,key)
		tick(.26)
		check(fx.pulses[0].form==Effects.MOTIF[key],key+" separate silhouette")
		check(fx.invocation.visible_instance_count=={"飞雷神聚":0,"飞雷神拔除":2}.get(key,1),key+" correct atlas count")
		tick(.65)
		check(fx.invocation.visible_instance_count==0 and fx.pulses.is_empty(),"clean release "+key)

func test_pinion() -> void:
	var forms:={}
	for skill in ["千鸟","千鸟锐枪","麒麟"]:
		forms[Effects.motif("spark",skill)]=true
	check(forms.size()==3 and forms.has("pinion"),"distinct palm, lance and storm silhouettes")
	var at:=ArenaFX.contact("千鸟",3)
	for outcome in ["spark","ward","immune","clone","parry"]:
		fx.reset()
		fx.cast(START,END,FOOT,outcome,Color.CYAN,at,true,true,Vector3(4.,0.,0.),false,"千鸟",0)
		var hand:=START+Vector3(.2,-.4,.1)
		fx.grip(0,hand,Vector3.ZERO)
		tick(at-.071)
		check(fx.shots[0].form=="pinion" and fx.lantern.position.distance_to(hand)<.001,"electric fan stays at the moving palm before "+outcome)
		tick(.071)
		check(fx.pulses[0].form==("pinion" if outcome=="spark" else outcome),"actual contact takes precedence "+outcome)
		check((fx.shock_age<.1)==(outcome=="spark") and fx.invocation.visible_instance_count==0,"no scar on defended contact or extra sprite "+outcome)

func test_props() -> void:
	var meshes:=[]
	for id in ArenaFX.THROWS:
		fx.reset()
		fx.cast(START,END,FOOT,"ward",Color.CYAN,.274,false,true,Vector3.ZERO,false,"普攻",0,id)
		var grip:=START+Vector3(0.,.13,.12)
		fx.grip(0,grip,Vector3.ZERO)
		tick(.09)
		check(fx.relic.visible and fx.relic.position.distance_to(grip)<.001,id+" held before release")
		tick(.1)
		check(fx.relic.visible and not meshes.has(fx.relic.mesh) and fx.relic.position.distance_to(grip)>.1,id+" distinct projectile")
		meshes.append(fx.relic.mesh)
		tick(.09)
		check(not fx.relic.visible and fx.pulses[0].form=="ward",id+" dissipates against guard")
	for key in ["魔法","圣剑锻造","砸钟"]:
		fx.reset()
		var form:String=Effects.MOTIF[key]
		var family:=ArenaFX.visual(key)
		fx.cast(START,END,FOOT,family,ArenaFX.cast_color(key),.64,true,true,Vector3.ZERO,false,key)
		tick(.59)
		var prop:=fx.grant if form=="forge" else fx.relic
		check(prop.visible,key+" materializes")
		tick(.05)
		check(fx.pulses[0].form==form and fx.pulses[0].kind==family,key+" form preserves the original event")
		if key=="圣剑锻造":check(fx.shock_age>5. and not fx.confirm_finish(FOOT),key+" is not damage")
		var mesh:=prop.mesh
		check(mesh and mesh.get_surface_count()==1 and not meshes.has(mesh),key+" uses unique joined geometry")
		meshes.append(mesh)
		fx.reset()
		check(not prop.visible and fx.light_kind=="" and fx.light_age>5.,key+" cancels cleanly")
	# 锻造触发的是同帧免费施法，赠予的圣剑不能抢占施法者的主法器。
	fx.cast(START,END,FOOT,"nova",Color.VIOLET,.66,false,true,Vector3.ZERO,false,"魔法")
	fx.burst(START,"charge",Color.GOLD,false,false,"圣剑锻造")
	tick(.16)
	check(fx.relic.visible and fx.grant.visible and fx.relic.mesh!=fx.grant.mesh,"forged sword and cast crystal coexist")
	fx.reset()
	for key in ["麒麟","昼虎","火遁·豪龙火","木龙之术","仙法·真数千手","于彼方点缀的梦之童话","明神门","第七圣典·断罪死","双龙戏珠"]:
		fx.cast(START,END,FOOT,ArenaFX.visual(key),ArenaFX.cast_color(key),.68,true,true,Vector3.ZERO,false,key)
		tick(.73)
		if key=="第七圣典·断罪死":tick(.08)
		check(fx.invocation.visible_instance_count>={"双龙戏珠":2,"仙法·真数千手":7,"第七圣典·断罪死":7}.get(key,1),key+" emits the intended layered silhouette")
		if key=="明神门":check(fx.shock_age>5. and not fx.confirm_finish(FOOT),"a seal has no damaging crack")
		tick(.4)
		check(fx.invocation.visible_instance_count==0,key+" dissolves in time")
		fx.reset()
	for key in Effects.MOTIF:
		check(Effects.MOTIF[key] in Effects.FAMILY,key+" has a GPU id")
		check(Effects.motif("immune",key)=="immune",key+" never hides immunity")
	fx.cast(START,END,FOOT,"immune",Color.GOLD,.79,true,true,Vector3.ZERO,false,"麒麟")
	tick(.72)
	check(fx.light_kind=="spark" and fx.light_age<0. and fx.lantern.light_color==ArenaFX.cast_color("麒麟"),"preserve the original attack until interception")
	tick(.07)
	check(fx.light_kind=="immune" and fx.invocation.visible_instance_count==0 and fx.shock_age>5.,"dissolve at contact")
	fx.reset()
	for n in 4:
		fx.cast(START,END,FOOT,"phase",Color.CYAN,ArenaFX.segment(.46,n,4),n==3,n==0,Vector3.ZERO,false,"日影舞",0)
	tick(.85)
	var phases:=[]
	for p in fx.pulses:
		if p.form=="shadow":phases.append(p.phase)
	phases.sort()
	check(phases==[.0,.25,.5,.75],"four distinct shadow slashes")

func test_echoes() -> void:
	fx.reset()
	var actor:=SkyActor.new()
	var figure:=preload("res://ui/court/figure.gd").new()
	add_child(actor)
	add_child(figure)
	actor.setup(CharacterRegistry.get_character("naruto"))
	actor.play("rush",1.,1.)
	actor._process(.29)
	actor.sync_rig(figure.model)
	figure.update_art(actor,actor.sheet,1.)
	fx.afterimage(figure.model,actor,true)
	var ghost:=fx.ghosts[0]
	var hand:=actor._rig.get_bone_pose(SkyActor.Rig.WRIST_F)
	check(ghost.mesh==figure.model.mesh and ghost.rig!=actor._rig,"the afterimage shares geometry and owns a skeleton")
	actor._process(.12)
	actor.sync_rig(figure.model)
	tick(.16)
	check(ghost.rig.get_bone_pose(SkyActor.Rig.WRIST_F).is_equal_approx(hand),"the previous pose stays frozen")
	check(fx.ghosts[0].position.x<0. and fx.ghosts[1].position.x>0.,"clones split around the source")
	for n in 16:fx.afterimage(figure.model,actor)
	var peak:=fx.get_child_count()
	check(fx.ghosts.size()==4,"bounded snapshots during overlapping dashes")
	tick(.02)
	check(fx.ghosts[0].ink.get_shader_parameter("trail").y==0.,"coincident afterimages leave the face clear")
	figure.model.position.x+=1.
	tick(.02)
	check(fx.ghosts[0].ink.get_shader_parameter("trail").y>.95,"separated silhouette becomes visible")
	figure.model.position=Vector3.FORWARD*1.7
	tick(.02)
	var front:Vector2=fx.ghosts[0].ink.get_shader_parameter("trail")
	check(front.y>.0 and front.y<.4,"a foreground ghost on the same column stays behind the palm highlight")
	tick(.45)
	check(fx.ghosts.is_empty() and not ghost.visible,"expired silhouettes disappear")
	for n in 12:fx.afterimage(figure.model,actor)
	fx.reset()
	check(fx.get_child_count()==peak and fx.ghosts.is_empty(),"reset reuses the bounded pool")
	figure.queue_free()
	actor.queue_free()

func _ready() -> void:
	add_child(camera)
	camera.position=Vector3(0,5,11)
	camera.look_at(Vector3.ZERO)
	add_child(fx)
	for kind in ["ward","immune","parry","heal","shield","clone","arsenal"]:
		fx.reset()
		fx.cast(START,END,FOOT,kind,Color.GOLD,.65,true,true)
		tick(.65)
		check(fx.shock_age>5. and fx.gust.z<.5,kind+" avoids a heavy ground hit")
		check(not fx.confirm_finish(FOOT),kind+" cannot become a lethal hit")
	fx.reset()
	fx.cast(START,END,FOOT,"pinwheel",Color.CYAN,.65,true,true,Vector3.ZERO,false,"螺旋手里剑",0)
	for i in 3:
		var target:=FOOT+Vector3.BACK*(i+1)
		fx.cast(START,target+Vector3.UP*.78,target,"pinwheel",Color.CYAN,.65,false,false,Vector3.ZERO,false,"螺旋手里剑",0)
	tick(.59)
	check(fx.volley.visible_instance_count==1 and fx.orb.visible,"one projectile before a splash")
	tick(.06)
	check(fx.impact.visible_instance_count==4 and fx.shock_at==FOOT,"contact stays on the primary target")
	for due in [.28,.38,.65,.78,1.1,1.35]:
		fx.reset()
		check(Effects.approach_fraction(due-.23,due)==0. and Effects.approach_fraction(due,due)==1. and Effects.approach_fraction(due+.28,due)==0.,"approach window %s"%due)
		fx.cast(START,END,FOOT,"ember",Color.RED,due,false,true,Vector3.ZERO,false,"豪火球之术",1)
		var hand:=START+Vector3(.23,.08,.0)
		fx.grip(1,START,Vector3.ZERO)
		fx.grip(1,hand,Vector3.ZERO)
		tick(due-Effects.FLIGHT)
		check(fx.orb.visible and fx.orb.position.distance_to(hand)<.001,"release at wrist %s"%due)
		tick(Effects.FLIGHT*.5)
		check(fx.orb.position.x>hand.x and fx.orb.position.x<END.x,"mid flight %s"%due)
		tick(Effects.FLIGHT*.5)
		check(fx.shots.is_empty() and fx.pulses.size()==1 and fx.pulses[0].point==FOOT,"arrives %s"%due)
	test_props()
	test_contact_axis()
	test_hand_contact()
	test_pinion()
	test_echoes()
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
