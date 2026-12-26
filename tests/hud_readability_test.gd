## 名札和状态取真实座位。检查密集点按、极值、回溯后换边与生命残影。
extends Node

const Tags=preload("res://ui/four_tags.gd")
const IDS=["minato","big_herta","sasuke","shisui_new","caster","naruto_fy","emiya","mightgai"]
var surface:=SubViewport.new()
var ui:GameUI
var passed:=0
var failed:=0

func check(ok:bool,what:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		if failed<=12:print("FAIL ",what)

func settle() -> void:
	for i in 3:await get_tree().process_frame

func inspect_layout(field:SkyArena,aiming:bool) -> void:
	var boxes:Array[Rect2]=[]
	for id in field.seats:
		var card:ArenaUnit=field.cards[id]
		var plate:=card.plate_rect()
		var status:=card.status_box
		var tag:=Tags._intent_box(card,plate.position,Tags._intent(card,id==0,card.selection and card.valid))
		check(status.has_area() and card.visible_badges in [1,2,3],"status count")
		check(card._has_point(status.get_center()) and card._has_point(status.end-Vector2(2,2)),"status tap")
		check(not status.intersects(plate) and not status.intersects(tag),"separate lanes")
		if aiming and card.valid:check(tag.has_area(),"ordinal visible")
		for r in [plate,status,tag]:
			if not r.has_area():continue
			var rect:=Rect2(card.position+r.position,r.size)
			var name:="%d seats %s #%d %s"%[field.seats.size(),surface.size,id,rect]
			check(Rect2(Vector2.ZERO,field.size).encloses(rect) and rect.position.y>=60,name+" outside")
			check(not boxes.any(func(b:Rect2):return b.intersects(rect)),name+" overlap")
			if field.travel<1. and not field._teleport:
				for other_id in field.seats:
					var other:ArenaUnit=field.cards[other_id]
					var w:=other.size.x
					var face:=Rect2(other.position+Vector2(.28*w,42+.15*w),Vector2(.44*w,.28*w))
					check(not rect.intersects(face),name+" covers face "+str(other_id))
			boxes.append(rect)

func tap(at:Vector2) -> void:
	var move:=InputEventMouseMotion.new()
	move.position=at
	surface.push_input(move,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=at
		event.pressed=down
		surface.push_input(event,true)
	await settle()

func check_hits(unit:ArenaUnit) -> void:
	var speed:=SettingsManager.anim_speed
	var p:=unit.player
	unit.set_process(false)
	var at:=ArenaFX.IMPACT
	var gap:=ArenaFX.INTERVAL
	for rate:float in [1.,2.]:
		SettingsManager.anim_speed=rate
		p.hp=8.
		unit.refresh()
		# 结算已结束，画面仍应依次显示 8 → 5.5 → 2 → 0。
		p.hp=0.
		p.is_alive=false
		check(unit.queue_hp(5.5,at) and unit.queue_hp(2.,at+gap) and unit.queue_hp(0.,at+gap*2),"three distinct impacts")
		check(not unit.queue_hp(0.,at+gap*3) and not unit.queue_hp(-3.,at+gap*4),"overkill ignored")
		unit.fall()
		unit.refresh()
		unit._process((at-.001)/rate)
		check(unit.visible and unit.shown_hp()==8. and p.hp==0. and not unit._death_tween,"hold prior life until contact")
		unit._process(.001/rate)
		check(unit.shown_hp()==5.5 and is_equal_approx(unit.trailing_hp(),8.),"first impact")
		unit.refresh()
		unit._process(gap/rate)
		check(unit.shown_hp()==2. and unit.trailing_hp()>=5.5,"matching snapshot keeps second impact")
		unit._process((gap-.001)/rate)
		check(unit.has_pending_hp() and not unit._death_tween and unit.scale==Vector2.ONE,"no early fall")
		unit._process(.001/rate)
		check(not unit.has_pending_hp() and unit.shown_hp()==0. and unit._death_tween!=null,"fall on first lethal impact")
		await settle()
		p.hp=8.
		p.is_alive=true
		unit.refresh()
		check(unit.visible and unit.scale==Vector2.ONE and unit.modulate==Color.WHITE and not unit._death_tween and unit.shown_hp()==8.,"revival clears lethal animation")
	p.hp=4.
	unit.queue_hp(4.,at)
	unit.refresh()
	p.hp=6.
	unit.refresh()
	check(unit.shown_hp()==6. and not unit.has_pending_hp(),"changed snapshot supersedes queue")
	p.hp=4.
	unit.queue_hp(4.,at)
	unit.refresh()
	unit.player=PlayerState.new(p.player_id,p.player_name,p.character,p.is_human)
	unit.player.hp=4.
	unit.refresh()
	check(not unit.has_pending_hp() and unit.shown_hp()==4.,"new roster object cancels pending damage even at matching HP")
	unit.player=p
	unit.refresh()
	p.hp=2.
	unit.queue_hp(2.,at)
	unit.refresh()
	unit.dash(Vector2(16,0),1.)
	unit.reset_pose()
	unit._process(1.)
	check(not unit.has_pending_hp() and not unit._pose_tween and unit.actor.position==Vector2(0,ArenaUnit.ACTOR_TOP) and unit.trail_age==0.,"reset cancels motion and pending damage")
	unit.refresh()
	p.hp=1.
	unit.queue_hp(1.5,at)
	unit.queue_hp(1.,at+gap)
	unit.refresh()
	unit._process(1.)
	check(unit.shown_hp()==1. and not unit.has_pending_hp() and unit.trail_age==0.,"long frame consumes all due hits")
	p.hp=2.
	unit.refresh()
	SettingsManager.reduced_fx=true
	p.hp=1.
	unit.queue_hp(1.,at)
	unit.refresh()
	check(not unit.has_pending_hp() and unit.shown_hp()==1.,"reduced effects are immediate")
	SettingsManager.anim_speed=speed
	unit.set_process(true)

func _ready() -> void:
	var reduced:=SettingsManager.reduced_fx
	SettingsManager.reduced_fx=true
	surface.size=Vector2i(960,540)
	add_child(surface)
	ui=preload("res://scenes/game_ui.tscn").instantiate()
	surface.add_child(ui)
	var field:=ui.players_container
	var roster:=[]
	for id in IDS:
		roster.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true})
	for n in range(2,9):
		GameManager.setup_game({"players":roster.slice(0,n)})
		ui.setup_players(GameManager.get_alive_players())
		await settle()
		for id in field.seats:
			var p:=GameManager.get_player(id)
			if n==6 and id==1:
				# 尖塔首领的放大站位与上排徽章只相隔几像素。
				p.is_zeus_boss=true
				p.max_hp_bonus=50.-p.get_max_hp()
				p.hp=50.
			p.hp-=.25
			p.energy=[0,9,13,99,999][id%5]
			p.shield=32
			p.paralyze_turns=2
			p.ftg_marked_by.assign([0,1])
			p.jiedu_by.assign([1])
			var unit:ArenaUnit=field.cards[id]
			unit.refresh()
			unit.advancing=true
			unit.set_intent("就绪")
			var amount:=unit.hp.text.trim_prefix("HP ")
			var font:=Tags.Print.S.font(900)
			check(Tags.health_width(amount)>=font.get_string_size(amount,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,"HP fits "+amount)
			check(Tags.energy_width(p.energy)-18>=font.get_string_size(str(p.energy)+"气",HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,"energy fits")
			check(unit.badges.size()>=4 and "护盾 ×32" in unit.statuses() and unit.mark_labels(true).size()==2,"complete status details")
		field.arrange()
		for dim in [Vector2i(960,540),Vector2i(1189,540),Vector2i(1600,540),Vector2i(960,720)]:
			surface.size=dim
			await settle()
			inspect_layout(field,false)
			field.aim(GameManager._get_skill_by_name(GameManager.get_player(0),"飞雷神"),n-1)
			inspect_layout(field,true)
			field.aim(null)
	surface.size=Vector2i(960,540)
	await settle()
	SettingsManager.reduced_fx=false
	field.set_process(false)
	var moved:ArenaUnit=field.cards[1]
	var crossing:ArenaUnit=field.cards[6]
	GameManager._distance_system.swap_seats(1,6)
	field.exchange(1,6)
	field.sync_seats()
	field._shift(.5)
	await settle()
	inspect_layout(field,false)
	var between:=moved.get_rect().intersection(crossing.get_rect()).get_center()
	check(not moved._has_point(between-moved.position) and not crossing._has_point(between-crossing.position),"crossing actors are not guessed")
	var destination:=moved.hud_rect().position
	await tap(moved.position+moved.status_box.get_center())
	check(ui._tooltip_fixed and ui._skill_tooltip.find_children("*","Label",true,false)[0].text==moved.player.character.character_name,"tap follows the moving badge owner")
	ui._hide_skill_tooltip()
	field.aim(GameManager._get_skill_by_name(GameManager.get_player(0),"飞雷神"),1)
	check(moved.position==destination and field.travel==1.,"aim settles all seats before targeting")
	field.aim(null)
	await settle()
	check(moved.status_box.position.x>moved.size.x*.5,"badges follow an equal-size seat swap")
	inspect_layout(field,false)
	field._process(0.)
	GameManager._distance_system.swap_seats(1,6)
	field.sync_seats()
	field._shift(1.)
	GameManager.get_player(1).hp=0
	GameManager._check_elimination()
	field.sync_seats()
	for t in [.24,6./18.6,.5,.77,1.]:
		field._shift(t)
		await settle()
		inspect_layout(field,false)
		if t==.5:
			await tap(crossing.position+crossing.status_box.get_center())
			check(ui._tooltip_fixed and ui._skill_tooltip.find_children("*","Label",true,false)[0].text==crossing.player.character.character_name,"reflow badge opens correct owner")
			ui._hide_skill_tooltip()
	var owner:ArenaUnit=field.cards[7]
	check(owner.hp.text=="HP 15.75/16","quarter point and max HP intact")
	owner.player.hp=1.
	owner.refresh()
	check(owner.shown_hp()==15.75 and owner.trailing_hp()==15.75,"incoming hit keeps prior value")
	owner.trail_age=.15
	check(owner.shown_hp()==1. and owner.trailing_hp()>1.,"trailing white strip follows impact")
	owner.trail_age=0
	check(owner.trailing_hp()==1.,"residual strip clears")
	await check_hits(owner)
	SettingsManager.reduced_fx=reduced
	GameManager.end_session()
	surface.queue_free()
	await settle()
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(0 if failed==0 else 1)
