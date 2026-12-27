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

func check_meter_grid() -> void:
	for scale in [Vector2.ONE,Vector2(1280./1189.,581./540.),Vector2.ONE*4./3.,Vector2.ONE*2.]:
		for card in [152.,186.,364.]:
			var ticket:bool=card==364.
			for maximum in [8.,16.,50.,103.,999.]:
				var allotted:=64. if ticket else Tags.Ink.health_room(maximum)
				var right:float=326. if ticket else card-12.
				var room:=roundf(right*scale.x)-roundf((right-allotted)*scale.x)
				var x:=111. if ticket else 14.
				var width:float=145. if ticket else card-30.-allotted
				var pixel_width:=roundf((x+width)*scale.x)-roundf(x*scale.x)
				var bar:=Rect2(0,0,pixel_width,roundf((13. if ticket else 10.)*scale.y))
				for life in [0.,.25,1.,maximum-.5,maximum-.25,maximum]:
					var parts:=Tags.Print.hp_text(life,maximum).split("/")
					var sizes:=Tags.Ink.health_sizes(parts,room,ticket,scale.y)
					var used:=Tags.Ink.reading_width(parts,sizes,roundf(scale.y))
					check(used<=room,"actual HP font widths %s @ %s use %s/%s"%[parts,scale,used,room])
					var band:=Tags.Print.Bands.new()
					band.meter(bar,life,maximum,Tags.Ink.ALERT,maximum)
					var aligned:=true
					for i in range(0,band.points.size(),4):
						var a:=band.points[i]
						var c:=band.points[i+2]
						aligned=aligned and a==a.round() and c==c.round() and band.points[i+1]==Vector2(c.x,a.y) and band.points[i+3]==Vector2(a.x,c.y)
					check(aligned and band.points[0]==Vector2(-1,-1) and band.points[2]==bar.end+Vector2.ONE,"one-pixel border and level edges")
					if life>0. and life*bar.size.x/maximum<1.5:
						check(band.colors.has(Tags.Ink.ALERT) and not band.colors.has(Color(Tags.Print.PAPER,.75)),"one-pixel HP remains red")

func check_critical_tags(field:SkyArena) -> void:
	var original:={}
	var alerts:Array[Rect2]=[]
	var faces:Array[Rect2]=[]
	for id in field.seats:
		var u:ArenaUnit=field.cards[id]
		original[id]=u.player.hp
		u.player.hp=.25
		alerts.append(Rect2(u.position+u.plate_rect().position+Vector2(-11,21),Vector2(18,18)))
		faces.append(Rect2(u.position+Vector2(u.size.x*.28,42+u.size.x*.15),Vector2(u.size.x*.44,u.size.x*.28)))
	for id in field.seats:
		var u:ArenaUnit=field.cards[id]
		var tag:=Tags._intent_box(u,u.plate_rect().position,"7  已瞄准")
		tag.position+=u.position
		check(not alerts.any(func(icon:Rect2):return icon.intersects(tag.grow(3))),"danger separate from selected target %d / %s / %s"%[id,field.size,tag])
		check(not faces.any(func(face:Rect2):return face.intersects(tag)),"low-health tag clears neighboring faces")
		var choice:=Tags._intent_box(u,u.plate_rect().position,"7  可选")
		check(choice.size.x>=40 and choice.size.y==21 and absf(choice.get_center().x+u.position.x-tag.get_center().x)<.01,"narrow selectable tag keeps its center and hit area")
	for id in field.seats:field.cards[id].player.hp=original[id]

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
		var strip:=Rect2(card.position+status.position,status.size)
		check(strip.size.x<=108 and strip.size.y==24 and card.badge_canvas.position==status.position,"footprint drawing matches touch area")
		if field.travel>=1.:
			check(is_equal_approx(strip.get_center().x,card.position.x+roundf(card.size.x*.5)) and is_equal_approx(status.get_center().x,plate.get_center().x),"center on owner feet and nameplate")
			check(is_equal_approx(strip.position.y,card.get_rect().end.y+(5 if field.seats.size()<=5 else 2)),"anchor below feet")
			for control in [ui.action_panel,ui.target_panel,ui.gesture_panel,ui._odd_even_panel,ui.hud._face,ui.hud.mode,ui.hud._stock]:
				if control.visible:check(not strip.intersects(control.get_global_rect()),"footprint clear of "+control.name)
		for offset in [Vector2(1,1),strip.size-Vector2(1,1),strip.size*.5]:
			var point:Vector2=strip.position+offset
			for other_id in field.seats:
				if other_id==id:continue
				var other:ArenaUnit=field.cards[other_id]
				check(not other._has_point(point-other.position),"seat %d must yield to foot of %d at %s"%[other_id,id,point])
		if aiming and card.valid:check(tag.has_area(),"ordinal visible")
		for r in [plate,status,tag]:
			if not r.has_area():continue
			var rect:=Rect2(card.position+r.position,r.size)
			var name:="%d seats %s #%d %s"%[field.seats.size(),surface.size,id,rect]
			check(Rect2(Vector2.ZERO,field.size).encloses(rect) and rect.position.y>=60,name+" outside")
			check(not boxes.any(func(b:Rect2):return b.intersects(rect)),name+" overlap")
			if field.travel<1.:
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

func check_foot_taps(field:SkyArena) -> void:
	for id in field.seats:
		var unit:ArenaUnit=field.cards[id]
		var box:=unit.status_box
		var x:=0.
		for i in unit.badge_widths.size():
			var width:=unit.badge_widths[i]
			for pos in [Vector2(x+1,1),Vector2(x+width-1,box.size.y-1)]:
				await tap(unit.position+box.position+pos)
				var panel:=ui._skill_tooltip as GameUI.StatusPanel
				check(panel and panel.unit==unit and unit.inspected_badge==unit.badge_order[i],"real tap seat %d slot %d at %s"%[id,i,pos])
				if panel:ui._hide_skill_tooltip()
			x+=width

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
	check_meter_grid()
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
			var parts:=amount.split("/")
			var room:=Tags.Ink.health_room(p.get_max_hp())
			var sizes:=Tags.Ink.health_sizes(parts,room)
			check(Tags.Ink.reading_width(parts,sizes,1.)<=room,"HP fits "+amount)
			var energy:=Tags.Ink.energy_width(p.energy)
			check(energy>=Tags.Ink.number_width(str(p.energy),15) and energy+13+2+4+36+55<=unit.plate_rect().size.x+8-12,"three digits fit beside five characters")
			check(unit.badges.size()>=4 and "护盾 ×32" in unit.statuses() and unit.mark_labels(true).size()==2,"complete status details")
		field.arrange()
		for dim in [Vector2i(960,540),Vector2i(1189,540),Vector2i(1600,540),Vector2i(960,720)]:
			surface.size=dim
			await settle()
			inspect_layout(field,false)
			if dim==Vector2i(960,540) and n>=6:await check_foot_taps(field)
			field.aim(GameManager._get_skill_by_name(GameManager.get_player(0),"飞雷神"),n-1)
			inspect_layout(field,true)
			check_critical_tags(field)
			field.aim(null)
	surface.size=Vector2i(960,540)
	await settle()
	SettingsManager.reduced_fx=false
	field.set_process(false)
	var moved:ArenaUnit=field.cards[1]
	var crossing:ArenaUnit=field.cards[6]
	var old_box:=moved.status_box
	moved.hide()
	check(not moved.status_box.has_area() and not moved.badge_canvas.visible and not moved._has_point(old_box.get_center()),"hidden seat releases footprint and touch region")
	moved.show()
	check(moved.badge_canvas.visible and moved.status_box==old_box and moved._has_point(old_box.get_center()),"returning seat restores footprint and owner")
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
	check(moved.status_box.get_center().x==moved.size.x*.5 and moved.status_box.position.y==moved.size.y+2,"feet follow an equal-size seat swap")
	inspect_layout(field,false)
	field._process(0.)
	GameManager._distance_system.swap_seats(1,6)
	field.sync_seats()
	field._shift(1.)
	GameManager.get_player(1).hp=0
	GameManager._check_elimination()
	field.sync_seats()
	check(not moved.badge_canvas.visible and not moved.status_box.has_area(),"falling unit clears badges and their input area with its nameplate")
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
