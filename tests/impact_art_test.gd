## 演出只读取结果，测试命中时间、批次、终结确认与回溯。
extends Node

const Effects=preload("res://ui/court/impact.gd")
const START:=Vector3(-2.,.9,0.)
const FOOT:=Vector3(1.2,0.,.6)
const END:=FOOT+Vector3.UP*.78
var fx:=Effects.new()
var camera:=Camera3D.new()
var passed:=0
var failed:=0

func check(ok:bool,reason:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL ",reason)

func tick(dt:float) -> void:
	fx.advance(dt,camera,.17)

func confirm_chain() -> void:
	var lethal:=ArenaFX.IMPACT+ArenaFX.INTERVAL
	for seconds in [.2,.54]:
		fx.reset()
		for index in 3:
			fx.cast(START,END,FOOT,"phase",Color.CYAN,ArenaFX.IMPACT+ArenaFX.INTERVAL*index,false,index==0)
		fx.cast(START,END,FOOT,"heal",Color.GREEN,lethal,false,false)
		for i in 4:tick(seconds*.25)
		check(not fx.confirm_finish(FOOT,lethal-seconds+.04),"wrong impact time cannot select another hit")
		check(fx.confirm_finish(FOOT,lethal-seconds),"second attack confirmed before/after impact")
		var events:=fx.shots+fx.pulses
		var promoted:=events.filter(func(e):return e.power==2)
		check(promoted.size()==1 and promoted[0].kind=="phase","same-time support and subsequent zero hits stay normal")
		if promoted:
			var chosen:Dictionary=promoted[0]
			var remaining:float=chosen.end-chosen.time if chosen.has("end") else -chosen.age
			check(is_equal_approx(remaining,lethal-seconds),"confirmed the exact lethal segment")
	fx.reset()
	fx.cast(START,END,FOOT,"ward",Color.GOLD,ArenaFX.IMPACT,false,true)
	check(not fx.confirm_finish(FOOT,ArenaFX.IMPACT),"a blocked attack is never a finisher")
	tick(.42)
	check(not fx.confirm_finish(FOOT,-.04),"blocked afterglow stays normal")

# 同一逻辑时刻在 60Hz 和不同倍速上都取首个可见帧。
func compare_timing(speed:float) -> void:
	SettingsManager.anim_speed=speed
	var flat:Array[ArenaFX]=[]
	fx.reset()
	var kinds:=["phase","counter","heal","shield","clone","ward"]
	for i in kinds.size():
		var due:=ArenaFX.IMPACT+i*ArenaFX.INTERVAL
		var item:=ArenaFX.new(Vector2.ONE,Vector2(100,84),Color.CYAN,kinds[i],due-ArenaFX.TRAVEL)
		flat.append(item)
		add_child(item)
		item.set_process(false)
		fx.cast(START,END,FOOT,kinds[i],Color.CYAN,due,false,i==0)
	var n:=0
	var previous:=0
	for frame in range(1,ceili((ArenaFX.IMPACT+5.*ArenaFX.INTERVAL)*60./speed)+1):
		tick(speed/60.)
		for item in flat:item._process(1./60.)
		if n>=kinds.size() or not flat[n].arrived:continue
		var expected:=ceili((ArenaFX.IMPACT+n*ArenaFX.INTERVAL)*60./speed)
		check(frame==expected and fx.pulses.back().kind==kinds[n],kinds[n]+" first frame @"+str(speed))
		if n>0:check(absf(frame-previous-ArenaFX.INTERVAL*60./speed)<1.,"multi-hit spacing")
		n+=1
		previous=frame
	check(n==kinds.size(),"no missing strike or support")
	for item in flat:item.queue_free()

func _ready() -> void:
	add_child(camera)
	camera.position=Vector3(0,5,11)
	camera.look_at(Vector3.ZERO)
	fx.floor_material=ShaderMaterial.new()
	fx.floor_material.shader=preload("res://ui/court/stone.gdshader")
	add_child(fx)
	for item in [["昼虎","pressure","vortex"],["夜凯","comet","ember"],["无限剑制","arsenal","flash"],["螺旋手里剑","pinwheel","vortex"]]:
		var form:=ArenaFX.visual(item[0])
		check(form==item[1] and form in Effects.FAMILY and ArenaFX.COLORS.has(form),item[0]+" dedicated visual")
		check(SFXManager.skill_cue([{"skill_name":item[0]}])==item[2],item[0]+" keeps the original audio cue")
	fx.burst(FOOT,"arsenal",ArenaFX.COLORS.arsenal)
	tick(.15)
	check(fx.shock_age>5. and not fx.confirm_finish(FOOT),"sword field is a non-damaging self buff")
	var surface:=fx.field
	for kind in Effects.FAMILY:
		fx.reset()
		fx.cast(START,END,FOOT,kind,Color.CORAL,ArenaFX.IMPACT,false,true)
		tick(.18)
		check(fx.volley.visible_instance_count==1 and fx.impact.visible_instance_count==0,kind+" charge")
		if kind=="vortex":check(fx.orb.visible and fx.focus.z>.8,"vortex vacuum")
		if kind=="pinwheel":check(fx.orb.visible and fx.focus.z>.8 and fx.radius<.3,"rotor has space for four blades")
		if kind in ["pressure","comet"]:check(not fx.orb.visible,"melee silhouettes are not projectile spheres")
		tick(.199)
		check(fx.pulses.is_empty() and fx.shots.size()==1,kind+" in flight")
		if kind=="seal":check(fx.blade.visible,"trident flight")
		tick(.001)
		check(fx.shots.is_empty() and fx.pulses.size()==1 and fx.pulses[0].kind==kind,kind+" contact")
		check(fx.impact.visible_instance_count==1 and not fx.blade.visible and not fx.orb.visible,kind+" payload")
		check(fx.field==surface and fx.field.get_surface_count()==1,kind+" reuses geometry")
		for i in 10:tick(.08)
		if kind=="arsenal":
			check(not fx.pulses.is_empty(),"the placed steel blades outlast the initial field pulse")
			for i in 3:tick(.08)
		check(fx.pulses.is_empty() and fx.impact.visible_instance_count==0,kind+" recovery")
	fx.reset()
	for n in 4:
		for i in 7:
			var at:=FOOT+Vector3.RIGHT*i
			fx.cast(START,at+Vector3.UP*.78,at,"spark",Color.CYAN,ArenaFX.IMPACT+n*ArenaFX.INTERVAL,false,n+i==0)
	check(not fx.confirm_finish(Vector3(0.,0.,-3.)),"unrelated seat cannot receive a finish")
	check(fx.confirm_finish(FOOT) and fx.shots[21].power==2 and fx.shots[0].power==0,"latest hit on the correct seat")
	tick(ArenaFX.IMPACT)
	check(fx.pulses.size()==7 and fx.shots.size()==21 and fx.shock_age>5.,"first volley")
	for i in 3:tick(ArenaFX.INTERVAL)
	check(fx.pulses.size()==28 and fx.impact.visible_instance_count==28 and fx.field==surface,"28 impacts share one surface")
	check(fx.shock_at.is_equal_approx(FOOT) and fx.shock_age<.13,"only the finish leaves a crack")
	var wind:=fx.wind
	check(wind.amount==wind.count and wind.draw_pass_1.get_surface_count()==1,"one GPU particle mesh retains all leaf instances")
	check(wind.serial==wind.solver.get_shader_parameter("serial") and not wind.pending,"same-frame impulses reach the GPU together")
	wind.blast(FOOT,12.,2.)
	fx.reset()
	check(not wind.pending and wind.solver.get_shader_parameter("barrier")==wind.serial,"rewind consumes stale impulse batches")
	check(wind.solver.get_shader_parameter("swirl")==Vector4.ZERO and wind.speed_scale==0.,"hidden stage cannot continue attracting leaves")
	tick(.01)
	check(fx.shots.is_empty() and fx.pulses.is_empty() and fx.impact.visible_instance_count==0,"rewind clears batches")
	check(not fx.halo.visible and fx.lantern.light_energy==0. and fx.floor_material.get_shader_parameter("scar")==0.,"rewind clears light and scars")
	fx.burst(FOOT,"strike",Color.GOLD)
	for i in 5:tick(.08)
	check(wind.solver.get_shader_parameter("serial")==wind.solver.get_shader_parameter("barrier")+1,"first new reaction survives rewind")
	fx.burst(FOOT,"charge",Color.AQUAMARINE)
	check(fx.confirm_finish(FOOT) and fx.pulses[0].power==2 and fx.pulses[1].power==0,"late confirmation ignores support pulses")
	tick(.1)
	check(not fx.confirm_finish(FOOT),"expired confirmation")
	confirm_chain()
	var previous_speed:=SettingsManager.anim_speed
	var reduced:=SettingsManager.reduced_fx
	SettingsManager.reduced_fx=false
	for speed in [1.,1.5,2.]:compare_timing(speed)
	var field:=SkyArena.new()
	add_child(field)
	var guard:=ArenaFX.new(Vector2.ZERO,Vector2.ZERO,Color.GOLD,"parry")
	field.add_child(guard)
	check(guard.arrived and guard.show_behind_parent,"self parry is immediate and below labels")
	field.rewind()
	check(guard.is_queued_for_deletion() and not guard.visible,"rewind clears the 2D layer")
	SettingsManager.anim_speed=previous_speed
	SettingsManager.reduced_fx=reduced
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
