## 用真实 SkyActor 检查各图集的姿势表、接触时刻、局部顿帧和收势。
extends Node

const Motion=SkyActor.Motion
var actor:=SkyActor.new()
var passed:=0
var failed:=0
var strikes:={}
var victories:={}

func check(ok:bool,label:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL ",label)

func timing(move:String,contact:float,speed:float) -> void:
	var id:=actor._art_id
	var label:="%s %s / %.3f s / %.1fx"%[id,move,contact,speed]
	var closing:=move in ["rush","ultimate_rush"] or (move=="attack" and Motion.melee(id))
	actor.reset_motion()
	actor.play(move,speed,-1.,contact)
	actor._process((contact-.168)/speed)
	check(actor.frame==(4 if closing else 5),"takeoff or release "+label)
	actor._process(.168/speed)
	check(actor.frame==5 and actor.left and is_equal_approx(actor._time,380.),"contact "+label)
	var pose:=actor._pose.duplicate()
	actor.hold(.064)
	actor._process(.064/speed)
	check(actor._pose==pose and actor.frame==5,"hold "+label)
	actor._process(.49/speed)
	check(actor.frame==0 and actor._move.is_empty() and not actor.left,"recover "+label)

func chain(id:String,key:String,count:int,speed:float) -> void:
	actor.setup(CharacterRegistry.get_character(id))
	var first:=ArenaFX.contact(key,3)
	actor.play("cast",speed,-1.,first,key,count)
	var prev:=0.
	for i in count:
		var at:=ArenaFX.segment(first,i,count)
		var label:="%s %d/%d @%.1fx"%[key,i+1,count,speed]
		if i>0:
			var turn:=at-.063
			actor._process((turn-prev)/speed)
			actor.redirect(-1. if i%2==0 else 1.)
			check(actor.frame==3 and actor.cel==1,"re-arm "+label)
			prev=turn
		actor._process((at-prev)/speed)
		check(is_equal_approx(actor._time,380.) and actor.frame==5 and actor.cel==2,"strike "+label)
		check(actor.left==(i%2==0),"face each target "+label)
		if i<count-1:
			var tick:=ceilf(at*60./speed-.00001)*speed/60.
			var source:=Motion.chain_time((tick-first)*1000.+380.,count)
			check(SkyActor.KeyArt.cel(5,source,"cast")==2,"first rendered contact "+label)
		prev=at
	actor.hold(.062)
	actor._process(.062/speed)
	check(actor.cel==2 and is_equal_approx(actor._time,380.),"chain holds final hit "+key)
	actor._process(.40/speed)
	check(actor._move.is_empty() and actor.cel==-1 and not actor.left,"chain recovery "+key)

func late_contact() -> void:
	actor.setup(CharacterRegistry.get_character("shisui_new"))
	var first:=ArenaFX.contact("日影舞",3)
	var last:=ArenaFX.segment(first,3,4)
	for late in [.051,.111]:
		actor.play("cast",3.,-1.,first,"日影舞",4)
		var take:=actor._track
		actor._process((last+late)/3.)
		actor.hold(.062,take)
		check(actor.cel==2 and is_equal_approx(actor._time,380.),"late frame samples final contact")
		actor._process(.070/3.)
		check(is_equal_approx(actor._time,380.+(late+.008)*1000.),"late frame consumes elapsed pause")
		actor.play("cast",1.,-1.,first,"日影舞",4)
		actor.redirect(1.,take)
		actor.hold(.062,take)
		check(actor.left and actor._hold==0.,"old callbacks cannot redirect or stop a new chain")

# 先采角色，再像正式战场一样派发该帧到期的转身和停顿。
func coarse_chain(hz:float,speed:float) -> void:
	var first:=ArenaFX.contact("日影舞",3)
	actor.play("cast",speed,-1.,first,"日影舞",4)
	var turn:=1
	var hit:=0
	for i in range(1,ceili(1.4*hz/speed)+1):
		actor._process(1./hz)
		var now:=i*speed/hz+.00001
		if turn<4:
			var to:=ArenaFX.segment(first,turn,4)
			if now>=to-.063:
				actor.redirect(-1. if turn%2==0 else 1.,actor._track,to)
				turn+=1
		if hit<4 and now>=ArenaFX.segment(first,hit,4):
			if hit==3:actor.hold(.062,actor._track)
			check(actor.cel==2 and actor.left==(hit%2==0),"%.2f Hz %.1fx segment %d on target"%[hz,speed,hit])
			hit+=1
	check(hit==4 and actor._move.is_empty() and not actor.left,"chain frame sweep recovered")

func examine(cd:CharacterData,gate:=false) -> void:
	actor.setup(cd,false,gate)
	var id:=actor._art_id
	check(Motion.STYLE.has(id),"authored profile "+id)
	for move in SkyActor.MOTION:
		var clip:=Motion.track(id,move)
		var duration:int=680 if id=="ruined_king" and move=="attack" else SkyActor.MOTION[move].back()[0]
		if move=="guard" and id in Motion.SHIELD:duration=556
		var valid:bool=clip.front()[0]==0 and clip.back()[0]==duration
		var last:=-1
		for key in clip:
			valid=valid and key.size()==9 and key[0]>last and key[1]>=0 and key[1]<8
			last=key[0]
		check(valid,"ordered keys, valid frames and Web duration "+id+" "+move)
	strikes[Motion.track(id,"attack")]=true
	victories[Motion.track(id,"finish")]=true
	if id in ["warden","gargoyle","bloom","zeus_phase1","zeus_phase2"]:
		for speed:float in [.5,1.,3.]:
			actor.play("guard",speed)
			actor._process(.38/speed)
			check(actor.frame==3,"defensive stance at shield contact "+id)
			actor._process(.23/speed)
			check(actor._move.is_empty() and actor.frame==0,"recover from shield "+id)
	actor._idle=.01
	actor._process(.0)
	check(actor.frame==2,"blink "+id)
	var first:=actor._pose.duplicate()
	actor._process(.64)
	check(actor.frame==0 and actor._pose!=first,"breath "+id)
	actor._process(2.56)
	check(actor.frame==2 and is_equal_approx(first[6],actor._pose[6]),"loop "+id)
	for speed in [.5,1.,1.5,2.,3.]:
		if id=="ruined_king":
			actor.reset_motion()
			actor.play("attack",speed,-1.,.274,"普攻")
			actor._process(.426/speed)
			check(actor.left and actor.frame==5 and actor.cel==-1,"blade reaches follow-up before returning")
			actor._process(.025/speed)
			check(actor.left and actor.frame==3 and actor.cel==2,"hand returns to guard before turning")
			check(SkyActor.Item.pose(actor).z>1.5,"blade lowers on the attacking side")
			actor._process(.045/speed)
			check(not actor.left and actor.frame==0 and actor.cel==3,"one hand drops with the resting facing")
			actor._process(.088/speed)
			check(actor.cel==-1 and actor.frame==0 and actor._move.is_empty(),"fully restored after recovery")
		timing("attack",ArenaFX.contact("普攻",1),speed)
		timing("cast",ArenaFX.contact("飞雷神",2),speed)
		timing("rush",ArenaFX.contact("千鸟",3),speed)
		timing("ultimate",ArenaFX.contact("麒麟",4),speed)
		timing("ultimate_rush",ArenaFX.contact("夜凯",4),speed)
	actor.play("rush")
	actor._process(.38)
	actor.play("finish")
	actor._process(.1)
	check(actor.frame==5,"finish holds the striking pose "+id)
	actor._process(.58)
	check(actor.frame==0 and actor._move.is_empty(),"finish recovery "+id)

func _ready() -> void:
	add_child(actor)
	actor.set_process(false)
	for row in CharacterRegistry.list():examine(row.resource)
	examine(CharacterRegistry.get_character("mightgai"),true)
	for name in SkyActor.TOWER_CAST:examine(load("res://resources/characters/tower/"+name+".tres"))
	check(strikes.size()==SkyActor.ALIGNMENT.size(),"individual basic attacks")
	check(victories.size()==SkyActor.ALIGNMENT.size(),"individual finish poses")
	for speed in [.5,1.,1.5,2.,3.]:
		for count in [2,3,4,6]:
			chain("shisui","宇智波流·日晕舞",count,speed)
			chain("shisui_new","日影舞",count,speed)
	check(Motion.chain_time(510.,1)==510. and Motion.chain_time(151.,4)==151.,"single hits and anticipation stay unchanged")
	late_contact()
	for hz in [30.,37.,45.,59.94,60.,73.]:
		for speed in [.5,1.,1.5,2.,3.]:coarse_chain(hz,speed)
	actor.play("block")
	actor._process(.08)
	check(actor.frame==3 and actor._pose[1]<0.,"block absorbs with knees")
	actor.play("wound")
	actor._process(.36)
	check(actor.frame==3 and not actor._down,"wound recovers without defeat")
	actor.setup(CharacterRegistry.get_character("mightgai"),false,true)
	actor.play("transform")
	actor._process(.2)
	check(actor.frame==3,"transformation compression")
	actor._process(.18)
	check(actor.frame==1 and actor._pose[1]>0.,"transformation opens chest")
	actor.hold(.12)
	actor.reset_motion()
	check(actor._hold==0. and actor.frame==0 and actor._move.is_empty(),"cancel clears local pause")
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
