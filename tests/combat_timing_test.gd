## 按舞台时钟核对正式出招、接触和联机快照，兼容不同渲染帧率。
extends Node

const Op:=NetworkProtocol.SrvOp
var battle:Node
var ui:GameUI
var field:SkyArena
var source:ArenaUnit
var target:ArenaUnit
var start:=0.
var passed:=0
var failed:=0

func check(ok:bool,label:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL ",label)

func frames(n:int) -> void:
	for i in n:await get_tree().process_frame

func begin(id:String,speed:=1.,tower:=false,third:="sakura") -> void:
	GameManager.end_session()
	if battle:
		battle.queue_free()
		await frames(2)
	SettingsManager.anim_speed=speed
	SettingsManager.reduced_fx=false
	var players:=[]
	for key in [id,"hashirama",third]:
		var cd:=load(CharacterRegistry.TOWER_DIR+"术师.tres") if key=="sorcerer" else CharacterRegistry.get_character(key)
		players.append({"character":cd,"name":key,"is_human":true})
	SceneManager.last_game_config={"players":players,"allow_watch":true,"tower_mode":tower}
	battle=preload("res://scenes/main.tscn").instantiate()
	add_child(battle)
	ui=battle.get_node("GameUI")
	field=ui.players_container
	source=field.cards[0]
	target=field.cards[1]
	await frames(4)

func cast(key:String,to:=1,round_seed:=0) -> void:
	var p:=source.player
	if key=="夜凯":
		p.gate_count=7
		GameManager._process_gate_open(p)
	if key=="日影舞":
		p.phantom_count=3
		GameManager.hiroari_targets_required.disconnect(ui._on_hiroari_targets_required)
	var skill:=GameManager._get_skill_by_name(p,key)
	p.energy=skill.energy_cost+(2 if key=="宇智波流·日晕舞" else 0)
	ui._refresh_all_cards()
	for voter in GameManager._players:
		GameManager.submit_gesture(voter.player_id,1 if voter==p else 2)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	start=field.stage.clock
	if round_seed:seed(round_seed)
	check(GameManager.submit_action(0,PlayerState.ActionType.USE_SKILL,p.get_all_skills().find(skill),to),"cast "+key)
	if key=="日影舞":GameManager.submit_hiroari_targets(0,[1,2,1,1])
	if key=="宇智波流·日晕舞":ui._submit_hiano_interrupt(0,2)
	# 本组希耶尔的相位滑剑和大黑塔的格局打开各返还一气。
	check(p.energy==(1 if key in ["第七圣典·断罪死","魔法"] else 0),"cost paid at settlement "+key)

func labels(text:String) -> int:
	var count:=0
	for node in field.get_children():
		if node is Label and node.visible and node.text==text:count+=1
	return count

func until(at:float) -> void:
	while field.stage.clock-start+.00001<at:await get_tree().process_frame

func attack(id:String,key:String,rank:int,speed:float) -> void:
	await begin(id,speed)
	var before:=target.player.hp
	cast(key)
	var after:=target.player.hp
	var text:="−"+str(before-after).trim_suffix(".0")
	var lag:=ArenaFX.contact(key,rank)
	check(after<before and target.shown_hp()==before,"settle before contact "+key)
	check(field.stage.fx.shots.size()==1 and is_equal_approx(field.stage.fx.shots[0].end,lag),"tier "+key)
	if key=="千鸟":
		await until(.12)
		SettingsManager.anim_speed=2.
		await frames(1)
		check(is_equal_approx(source.actor._elapsed,(field.stage.clock-start)*1000.),"mid-cast rate applies on the same frame")
	var early:=false
	while field.stage.clock-start+.00001<lag:
		if target.shown_hp()!=before or labels(text)>0 or field.stage.fx.pulses:early=true
		await frames(1)
	check(not early,"no early contact "+key)
	check(target.shown_hp()==after and labels(text)==1 and field.stage.fx.pulses.size()==1,"life/effect/number "+key)
	check(source.actor.frame==5 and target.actor._move=="hit","poses at contact "+key)
	if key=="夜凯":
		check(source.has_pending_hp() and labels("燃烧 −1")==0,"burn follows the kick")
		await until(lag+.135)
		check(source.shown_hp()==source.player.hp and labels("燃烧 −1")==1,"burn contact")
		check(source.actor._move=="ultimate_rush","burn does not cancel follow-through")

func status() -> void:
	for mode in ["wait","skip","reduced"]:
		await begin("sorcerer",1.5,true)
		SettingsManager.reduced_fx=mode=="reduced"
		cast("麻痹术")
		var marked:=func():return target.badges.any(func(b):return b[5]=="paralyze_turns")
		check(target.player.paralyze_turns>0,"control settles immediately")
		if mode!="reduced":
			target.refresh()
			check(not marked.call() and not target.status_box.has_area(),"status stamp waits for lightning")
			if mode=="skip":field.settle_actions()
			else:await until(ArenaFX.contact("麻痹术",2))
		check(marked.call() and target.visible_badges>0,"status at contact or skip "+mode)
	await begin("sakura",2.)
	source.reset_pose()
	source.player.hp=4.
	cast("治疗",0)
	check(source.shown_hp()==4. and source.player.hp==5. and source.actor._move=="pose","healing windup")
	await until(ArenaFX.contact("治疗",2))
	check(source.shown_hp()==5. and labels("+1")==1,"healing confirmation")
	for immune in [false,true]:
		await begin("sasuke",2.)
		if immune:target.player.invincible_turns=2
		else:target.player.shield=3.
		cast("千鸟")
		await until(ArenaFX.contact("千鸟",3))
		check(target.shown_hp()==10. and labels("无敌" if immune else "护盾")==1,"defense result")
		check(target.actor._move==("" if immune else "block") and field.stage.framing.strength==0.,"no damage response")

func chain() -> void:
	await begin("shisui_new",1.5)
	cast("日影舞")
	check(target.player.hp==4. and field.cards[2].player.hp==6.,"authoritative four-hit total")
	for n in 4:
		await until(ArenaFX.segment(ArenaFX.contact("日影舞",3),n,4))
		check(target.shown_hp()==[8.,8.,6.,4.][n] and field.cards[2].shown_hp()==(8. if n==0 else 6.),"cross-target order "+str(n))
		check(labels("−2")==n+1 and field.stage.fx.pulses.size()==n+1,"one popup per segment "+str(n))
	check(source.actor.frame==5 and field.stage.fx.pulses.back().power>0,"hold and accent the final strike")

func verdict() -> void:
	for roll in [1,6034]:
		await begin("xiye",2.)
		source.reset_pose()
		source.player.hp=3.
		var key:="第七圣典·断罪死"
		cast(key,1,roll)
		check(source.shown_hp()==3. and target.shown_hp()==10.,"hold both bars before the verdict")
		await until(ArenaFX.contact(key,4))
		var loss:=10.-target.player.hp
		var gain:=source.player.hp-3.
		var result:="即死" if roll==6034 else "−"+target._number(loss)
		check(source.shown_hp()==source.player.hp and target.shown_hp()==target.player.hp,"simultaneous drain and healing")
		check(labels(result)==1 and labels("+"+source._number(gain))==1,"verdict and healing "+str(roll))

func follow_ups() -> void:
	await begin("shisui")
	target.player.counter_stance=true
	cast("宇智波流·日晕舞")
	check(source.player.hp==5. and target.player.hp==4. and target.shown_hp()==10.,"two slashes and four follow-up hits settle once")
	for n in 6:
		await until(ArenaFX.segment(ArenaFX.contact("日晕舞",3),n,6))
		check(target.shown_hp()==9.-n and source.actor._move=="cast","counter preserves the chain "+str(n))
		if n==1:check(source.shown_hp()==5. and labels("反击 −1")==1,"counter between slashes")
	await begin("herta")
	target.reset_pose()
	target.player.hp=5.
	cast("普攻")
	var last:=target.health_delay()
	check(target.player.hp==3. and target.shown_hp()==5.,"diamond keeps initial HP")
	await until(ArenaFX.contact("普攻",1))
	check(target.shown_hp()==4. and field.cards[2].shown_hp()==8. and labels("−1")==1,"basic hit before diamond")
	await until(last)
	check(target.shown_hp()==3. and field.cards[2].shown_hp()==7. and labels("−1")==3,"diamond hits both neighbors once")

func tower_hits() -> void:
	await begin("shisui",1.,true)
	source.reset_pose()
	source.player.hp=2.
	source.player.lifesteal_per_hit=1.
	cast("须佐能乎·斩")
	var last:=target.health_delay()
	check(source.actor._move=="rush" and source.actor._specific and target.player.hp==8.,"delayed slash has a launch")
	await until(ArenaFX.contact("须佐能乎·斩",3))
	check(target.shown_hp()==10. and source.shown_hp()==2. and labels("延迟 −2")==0,"slash arms damage without early loss or drain")
	await until(last)
	check(target.shown_hp()==8. and source.shown_hp()==3. and labels("延迟 −2")==1 and labels("+1")==1,"late loss and drain together")
	await begin("big_herta",1.,true)
	source.reset_pose()
	source.player.hp=2.
	source.player.lifesteal_per_hit=1.
	cast("魔法")
	check(source.shown_hp()==2. and source.player.hp==4.,"charge refresh does not reveal drain")
	for n in 2:
		await until(ArenaFX.segment(ArenaFX.contact("魔法",3),n,2))
		check(source.shown_hp()==3.+n and target.shown_hp()==8.-2*n,"per-hit drain "+str(n))
	# 大黑塔在首段致死后仍有追击日志，保命与淘汰均只能确认一次。
	for protection in ["","免死金牌","涅槃"]:
		await begin("big_herta",1.,true)
		target.reset_pose()
		var initial:=2. if protection=="免死金牌" else 1.
		target.player.hp=initial
		target.player.immortal_medal=protection=="免死金牌"
		target.player.niepan_active=protection=="涅槃"
		cast("魔法")
		var label:String=protection+" 生效"
		check(target.shown_hp()==initial and labels(label)==0 and labels("−2")==0,"hold lethal result "+protection)
		await until(ArenaFX.contact("魔法",3))
		check(labels("−2")==1 and target.shown_hp()==target.player.hp,"one confirmed lethal contact "+protection)
		check(target.player.is_alive==(protection!="") and labels(label)==int(protection!=""),"survival cue "+protection)
		await until(ArenaFX.segment(ArenaFX.contact("魔法",3),1,2))
		check(labels("−2")==1 and not target.has_pending_hp(),"no second lethal popup "+protection)

func tails() -> void:
	await begin("minato")
	target.player.invincible_turns=2
	field.cards[2].player.shield=8.
	cast("漂泊九尾",0)
	await until(ArenaFX.contact("漂泊九尾",4))
	check(target.actor._move=="" and labels("无敌")==1 and field.cards[2].actor._move=="block" and labels("抵挡")==1,"roar separates immunity from block")
	await begin("sasuke2",1.,false,"minato")
	source.player.unlocked_skills.append(preload("res://resources/characters/skills/kirin.tres"))
	var minato:PlayerState=field.cards[2].player
	minato.nine_tails_stage=1
	minato.nine_tails_invincible=true
	minato.nine_tails_release_round=0
	target.player.delayed_damages.append({"attacker_id":2,"damage":1.,"trigger_in":1})
	cast("麒麟")
	var first:=ArenaFX.contact("麒麟",4)
	var last:=target.health_delay()
	check(target.player.hp==4. and target.shown_hp()==10. and last>first,"tail stage queues behind the current attack")
	await until(first)
	check(target.shown_hp()==7. and labels("−2")==0,"lightning lands before the claw")
	await until(first+.14)
	check(target.shown_hp()==6. and labels("延迟 −1")==1,"delayed hit before the claw")
	await until(last)
	check(target.shown_hp()==4. and labels("−2")>0,"claw completes the sequence")

func overlap() -> void:
	await begin("mightgai")
	cast("夜凯")
	await until(.15)
	cast("普攻")
	check(target.player.hp==4. and target.shown_hp()==5.,"shorter second cast starts from prior settled health")
	await until(ArenaFX.contact("普攻",1))
	check(target.shown_hp()==4. and labels("−1")==1,"short contact is not blocked by an old hit")
	await until(1.15)
	check(target.shown_hp()==4. and labels("−5")==0,"superseded hit never reappears")

func interrupt() -> void:
	for mode in ["skip","lite","flat"]:
		await begin("mightgai")
		cast("夜凯")
		await until(.21)
		var settled:=GameManager._players.map(NetworkProtocol.serialize_player_state).duplicate(true)
		match mode:
			"skip":field.skip_shot()
			"lite":SettingsManager.reduced_fx=true
			"flat":field.stage.enabled=false
		await frames(2)
		check(field.stage.active==(mode=="skip") and not field.stage.framing.isolated and not field.portrait_visible,"restore framing "+mode)
		check(field._pending_hits.is_empty() and not field.stage.fx.shots and not field.stage.rush,"clear delayed effects "+mode)
		check(target.shown_hp()==target.player.hp and not target.has_pending_hp() and source.actor._move.is_empty(),"settle poses "+mode)
		SettingsManager.reduced_fx=false
		field.stage.enabled=true
		await frames(2)
		check(field.stage.active and GameManager._players.map(NetworkProtocol.serialize_player_state)==settled,"no replay after "+mode)

func mirror() -> void:
	await begin("sasuke")
	var client:=NetworkGameClient.new()
	client.my_player_id=0
	var packet:={"phase":BattleSession.GamePhase.APPLYING,"ticket":25,"kind":"","round":3,
		"players":GameManager._players.map(NetworkProtocol.serialize_player_state),"seats":[0,1,2]}
	ui.bind_client(client)
	client.server_broadcast(Op.FULL_STATE_SYNC,packet)
	await frames(3)
	start=field.stage.clock
	client.server_broadcast(Op.ACTION_RESULT,{"type":"skill","logs":[{"attacker_id":0,"target_id":1,
		"skill_name":"千鸟","effect_type":SkillEffect.EffectType.DAMAGE,"result":{"damage_dealt":2.,"remaining_hp":8.}}]})
	packet.players[1].hp=8.
	client.server_broadcast(Op.FULL_STATE_SYNC,packet)
	check(target.player.hp==8. and target.shown_hp()==10. and field.stage.fx.shots.size()==1,"matching snapshot retains presentation")
	packet.players[1].hp=7.
	client.server_broadcast(Op.FULL_STATE_SYNC,packet)
	await until(.54)
	check(target.shown_hp()==7. and not target.has_pending_hp() and labels("−2")==0,"correction supersedes old hit")
	check(not field.stage.fx.pulses and target.actor._move.is_empty() and client.ticket==25,"no stale reaction or input change")
	# 这两种增量包只报告回血量或设血值，随后阶段帧才给出完整生命。
	for judge in [false,true]:
		client.resume_started.emit()
		var cd:=preload("res://resources/characters/tower/宙斯（幻象）.tres") if judge else CharacterRegistry.get_character("xiye")
		var p:=PlayerState.new(0,"caster",cd,true)
		p.hp=3.
		packet.players[0]=NetworkProtocol.serialize_player_state(p)
		packet.players[1].hp=10.
		client.server_broadcast(Op.FULL_STATE_SYNC,packet.duplicate(true))
		var row:={"attacker_id":0,"target_id":1,"effect_type":SkillEffect.EffectType.ZEUS_JUDGEMENT,"result":{"hp_set_to":1,"paralyzed":3}}
		if not judge:
			row.skill_name="第七圣典·断罪死"
			row.effect_type=SkillEffect.EffectType.DEATH_SENTENCE
			row.result={"damage_dealt":6.,"remaining_hp":4.,"total_heal":3.,"win_count":3}
		start=field.stage.clock
		client.server_broadcast(Op.ACTION_RESULT,{"type":"skill","logs":[row]})
		var next:=packet.duplicate(true)
		next.phase=BattleSession.GamePhase.ROUND_END
		next.players[0].hp=3. if judge else 6.
		next.players[1].hp=1. if judge else 4.
		client.server_broadcast(Op.PHASE_ENTER,next)
		await until(.48)
		check(source.shown_hp()==3. and target.shown_hp()==10.,"matching phase waits for actual contact")
		await until(ArenaFX.contact("神大罚" if judge else row.skill_name,4))
		check(target.shown_hp()==next.players[1].hp and source.shown_hp()==next.players[0].hp,"phase HP at contact")
		check(labels("生命降至 1")==1 if judge else labels("−6")==1 and labels("+3")==1,"mirrored set HP or healing popup")
	client.resume_started.emit()
	start=field.stage.clock
	client.server_broadcast(Op.ACTION_RESULT,{"type":"skill","logs":[{"attacker_id":0,"target_id":0,
		"effect_type":SkillEffect.EffectType.SHIELD,"result":{"shield_value":1,"total_shield":1}}]})
	await until(ArenaFX.contact("普攻",1))
	check(source.player.shield==1 and labels("护盾")==0,"legacy shield waits past basic contact")
	await until(ArenaFX.contact("神盾",2))
	check(labels("护盾")==1,"legacy shield confirmation")
	client.free()

func _ready() -> void:
	var scale_before:=Engine.time_scale
	SettingsManager.gesture_timeout=120
	SFXManager.set_enabled(false)
	await attack("sakura","普攻",1,1.)
	await attack("sasuke","豪火球之术",2,1.5)
	await attack("sasuke","千鸟",3,1.)
	await attack("mightgai","夜凯",4,2.)
	await status()
	await chain()
	await follow_ups()
	await tower_hits()
	await tails()
	await verdict()
	await overlap()
	await interrupt()
	await mirror()
	check(Engine.time_scale==scale_before,"global clock unchanged")
	GameManager.end_session()
	battle.queue_free()
	Soundscape.stop_audio()
	SFXManager.stop_audio()
	await frames(3)
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
