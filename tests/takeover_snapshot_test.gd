extends "res://tests/round_boundaries_test.gd"

const RASENGAN := preload("res://resources/characters/skills/螺旋丸.tres")

func possess() -> void:
	await start(["shisui","naruto","naruto_fy","shisui_new"])
	var owner := gm.get_player(0)
	var victim := gm.get_player(1)
	owner.energy = 6
	victim.hp = 5
	victim.energy = 3
	gm.get_player(2).energy = 4
	gm.get_player(3).energy = 2
	win(0)
	cast(0,"须佐能乎·斩",1)
	win(0)
	owner.delayed_damages.append({"trigger_in":2,"damage":1.0,"attacker_id":2})
	cast(0,"须佐能乎·螺旋",1)
	check(owner.koto_awaiting_confirm and owner.energy == 2,"两次出手先扣气，再等待夺舍")
	gm.kotoamatsukami_made.emit(0,true)
	check(owner.takeover_active and owner.kotoamatsukami_used and not owner.koto_awaiting_confirm,"确认后标记已用")
	check(owner.character == victim.character and owner.hp == 3 and owner.energy == 3,"夺舍体半血并继承气")
	check(not victim.is_alive and victim.hp == 0 and victim.energy == 3 and gm.get_distance(0,1) == 999,"受害者独立离场")
	check(owner.delayed_damages.is_empty() and owner.pre_takeover_snapshot.delayed_damages[0].trigger_in == 2,
		"夺舍期间冻结原身的灼烧")

func test_rewind_after_revert() -> void:
	await possess()
	var owner := gm.get_player(0)
	var caster := gm.get_player(3)
	var original := owner.pre_takeover_snapshot
	win(2)
	gm.set_control_mode(0,PlayerState.ControlMode.GESTURES)
	cast(2,"螺旋丸",0)
	check(owner.character == CharacterRegistry.get_character("shisui") and owner.hp == 6 and owner.energy == 2,"阵亡回到扣过气的原身")
	check(owner.pre_takeover_snapshot.is_empty() and owner.kotoamatsukami_used and not owner.takeover_active,"回退消费快照，夺舍仍已用")
	check(owner.control_mode == PlayerState.ControlMode.GESTURES,"回退不还原控制方式")
	check(owner.delayed_damages[0].trigger_in == 1,"原身的灼烧在回退当轮只推进一次")
	check(original.delayed_damages[0].trigger_in == 2,"已取出的原身快照不随当前队列改变")
	win(3)
	gm.submit_backtrack_decision(3,true)
	check(caster.energy == 1 and gm.get_player(2).energy == 4,"回溯还原攻击者的气并只向施法者扣一次气")
	check(owner.takeover_active and owner.hp == 3 and owner.character == gm.get_player(1).character,"回溯到夺舍体阵亡前")
	check(owner.pre_takeover_snapshot.get("hp") == 6 and owner.pre_takeover_snapshot.get("energy") == 2,"回溯一并恢复可用的原身快照")
	check(not gm.get_player(1).is_alive and owner.control_mode == PlayerState.ControlMode.GESTURES,"受害者仍离场，控制方式仍归本人")
	check(gm.submit_action(3,Action.CHARGE,-1,-1),"回溯者可结束本轮行动")
	win(2)
	cast(2,"螺旋丸",0)
	check(owner.is_alive and not owner.takeover_active and owner.hp == 6 and owner.energy == 2,"回溯后的夺舍体再次死亡仍能回退")
	check(owner.delayed_damages.size() == 1 and owner.delayed_damages[0].trigger_in == 1,"再次回退后原身灼烧时点相同")

func test_rewind_before_possession() -> void:
	await possess()
	var owner := gm.get_player(0)
	var victim := gm.get_player(1)
	win(3)
	gm.submit_backtrack_decision(3,true)
	check(not owner.takeover_active and not owner.kotoamatsukami_used and owner.energy == 4,"撤销夺舍和第二次出手的消耗")
	check(owner.pre_takeover_snapshot.is_empty(),"回溯至夺舍前不残留未来快照")
	check(victim.is_alive and victim.hp == 3 and victim.energy == 3 and gm.get_distance(0,1) == 1,"回溯受害者恢复生命和座位")

func test_fields() -> void:
	# 构造字段级样本，独立核对不一定会出现在同一局的技能与状态。
	var p := PlayerState.new(0,"owner",CharacterRegistry.get_character("shisui"),true)
	p.nine_tails_stage = 2
	p.nine_tails_release_round = 7
	p.nine_tails_invincible = true
	p.binding_field_targets.append(1)
	p.binding_field_skills.append(RASENGAN)
	p.projected_skill = RASENGAN
	p.delayed_damages.append({"trigger_in":3,"damage":2.0,"attacker_id":1})
	p.save_pre_takeover_snapshot()
	p.nine_tails_stage = 0
	p.nine_tails_release_round = -1
	p.nine_tails_invincible = false
	p.binding_field_targets.clear()
	p.binding_field_skills.clear()
	p.projected_skill = null
	p.delayed_damages[0].trigger_in = 1
	p.limited_skills_used.append("斩魂")
	p.is_ai_controlled = true
	p.restore_pre_takeover_snapshot()
	check(p.nine_tails_stage == 2 and p.nine_tails_release_round == 7 and p.nine_tails_invincible,"九尾阶段、发动轮次和无敌一起恢复")
	check(p.binding_field_targets == [1] and p.binding_field_skills == [RASENGAN] and p.projected_skill == RASENGAN,"结界列表独立，技能资源复用")
	check(p.delayed_damages[0].trigger_in == 3,"保存时隔离延迟字典")
	check(p.is_ai_controlled and p.limited_skills_used == ["斩魂"],"托管与限定技消耗跟随当前玩家")
	p.restore_pre_takeover_snapshot()
	check(p.nine_tails_release_round == 7 and p.is_ai_controlled,"重复回退空快照无副作用")

func _ready() -> void:
	add_child(gm)
	await test_rewind_after_revert()
	await test_rewind_before_possession()
	test_fields()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
