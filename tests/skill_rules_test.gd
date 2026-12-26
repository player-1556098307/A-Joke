extends "res://tests/round_boundaries_test.gd"

const Effect = SkillEffect.EffectType
var turns := RoomTurns.new()

func test_counter() -> void:
	for control_first in [false,true]:
		await start(["sasuke","hashirama","naruto"])
		var attacker := gm.get_player(0)
		var defender := gm.get_player(1)
		var other := gm.get_player(2)
		defender.counter_stance = true
		var skill := SkillData.new()
		skill.max_range = 2
		var types := [Effect.DAMAGE,Effect.PARALYZE,Effect.DISABLE_SKILL,Effect.KNOCKDOWN,Effect.DAMAGE]
		if control_first:
			types.push_back(types.pop_front())
		for type in types:
			var effect := SkillEffect.new()
			effect.effect_type = type
			effect.value = 2 if type == Effect.DAMAGE else 1
			skill.effects.append(effect)
		RoundResolver.apply_effects(attacker,skill,[defender,other],gm._distance_system)
		check(defender.hp == 7 and defender.energy == 1 and attacker.hp == 5 and not defender.counter_stance,
			"多段技能仅首段减伤、回气和反击一次")
		check(defender.paralyze_turns == 0 and defender.skill_disabled_turns == 0 and defender.knockdown_turns == 0,
			"招架覆盖同次技能全部控制，控制在前=" + str(control_first))
		check(other.paralyze_turns == 1 and other.skill_disabled_turns == 1 and other.knockdown_turns == 1,
			"同次攻击中的其他目标不获免疫")
		RoundResolver.apply_effects(attacker,skill,[defender],gm._distance_system)
		check(defender.paralyze_turns == 1, "不保留到下一次攻击")
	await start(["sasuke2","naruto","hashirama"])
	gm.get_player(0).unlocked_skills.append(preload("res://resources/characters/skills/kirin.tres"))
	gm.get_player(0).energy = 4
	gm.get_player(2).counter_stance = true
	win(0)
	cast(0,"麒麟",1)
	check(gm.get_player(1).paralyze_turns == 1 and gm.get_player(2).paralyze_turns == 0 and
		gm.get_player(2).energy == 1, "麒麟主目标与溅射目标独立判定招架")
	await start(["shisui","hashirama"])
	var shisui := gm.get_player(0)
	var defender := gm.get_player(1)
	defender.counter_stance = true
	shisui.energy = 2
	shisui.unlocked_skills.append(preload("res://resources/characters/skills/须佐能乎·螺旋.tres"))
	var seals := []
	gm.skill_disabled.connect(func(pid,count): seals.append([pid,count]))
	win(0)
	cast(0,"须佐能乎·螺旋",1)
	check(seals.is_empty() and defender.energy == 1 and not defender.counter_stance, "螺旋的封技不能抢先阻止招架")

func test_glory() -> void:
	await start(["izuna","naruto","sasuke"])
	var actor := gm.get_player(0)
	for target in [1,2]:
		for i in 2:
			win(0)
			gm.submit_action(0,Action.CHARGE,-1,-1)
		check(actor.glory_unlocked == (target == 2), "累计聚气4点解锁，途中耗气不影响进度")
		win(0)
		cast(0,"火遁·豪火球",target)
	check(actor.energy == 0 and actor.glory_unlocked, "解锁后耗尽气仍保留荣耀")
	win(1)
	check(turns.submit(0,turns.ticket,"glory",[true]) and gm._sole_winner_id == 0 and actor.energy == 0,
		"零气也能发动荣耀夺权")
	for automated in [false,true]:
		await start(["sasuke","naruto","izuna"])
		var izuna := gm.get_player(2)
		for i in 4:
			win(2)
			gm.submit_action(2,Action.CHARGE,-1,-1)
		gm.get_player(0).energy = 2
		win(0)
		check(turns.submit(2,turns.ticket,"glory",[false]), "泉奈先保留荣耀")
		cast(0,"千鸟",2)
		izuna.is_ai_controlled = automated
		win(1)
		check(turns.kind == "action" and turns.owner_id == 1 and not turns.submit(2,turns.ticket,"glory",[true]),
			"麻痹期间不询问、不夺权，托管=" + str(automated))
		check(izuna.glory_unlocked and izuna.energy == 4 and gm.get_player(1).hp == 6, "保留荣耀和气，不造成伤害")
		if turns.kind != "action" or turns.owner_id != 1:
			continue
		gm.submit_action(1,Action.CHARGE,-1,-1)
		izuna.is_ai_controlled = false
		win(1)
		check(turns.submit(2,turns.ticket,"glory",[true]) and izuna.energy == 4 and gm._sole_winner_id == 2,
			"麻痹解除后可免费夺权")
		cast(2,"火遁·豪火球",1)
		check(izuna.energy == 2 and not izuna.glory_unlocked, "夺权后可用保留的气继续施放豪火球")

func test_copy() -> void:
	await start(["emiya","caster","oberon"])
	var emiya := gm.get_player(0)
	var caster := gm.get_player(1)
	var passive := gm._get_skill_by_name(caster,"巡礼")
	var active := gm._get_skill_by_name(caster,"Around Caliburn")
	emiya.energy = 4
	win(0)
	# 即便来源的旧结界保存了被动，选项、AI 与房间提交也不能接受。
	caster.binding_field_skills.append(passive)
	check(not caster.get_all_skills().has(passive) and not gm.projection_candidate(caster,passive.resource_path),
		"被动不能从结界流入投影候选")
	check(not ActionRules.projection_issue(emiya,passive).is_empty(), "拒绝被动投影")
	check(gm._pick_ai_projected_skill(caster,emiya) == active.resource_path, "AI 也只能复制可选的主动技能")
	check(not turns.submit(0,turns.ticket,"project",[1,passive.resource_path]) and emiya.energy == 4 and
		emiya.projected_skill == null and turns.kind == "project", "联机拒绝被动不扣费、不关闭选择")
	check(turns.submit(0,turns.ticket,"project",[1,active.resource_path]) and emiya.projected_skill == active,
		"可以改选主动技能")
	caster.unlocked_skills.append(preload("res://resources/characters/skills/幻影瞬身.tres"))
	gm._start_binding_field(emiya)
	check(emiya.binding_field_skills.has(active) and not emiya.binding_field_skills.any(func(s): return s.is_passive),
		"无限剑制只收集主动技能，排除固有和解锁被动")
	check(not emiya.binding_field_skills.has(gm._get_skill_by_name(gm.get_player(2),"梦之终结")), "排除结束阶段专用技能")
	var frame := NetworkProtocol.serialize_player_state(emiya)
	check(active.resource_path in frame.binding_field_skills_path and passive.resource_path not in frame.binding_field_skills_path,
		"重连技能列表不含被动")

func test_knockdown_and_clones() -> void:
	await start(["naruto_fy","sasuke"])
	gm.get_player(0).energy = 3
	gm.get_player(1).energy = 2
	win(0)
	cast(0,"螺旋手里剑",1)
	win(0)
	gm.submit_action(0,Action.CHARGE,-1,-1)
	check(gm.get_player(1).knockdown_turns == 0, "被击飞者输拳也会在该轮结束时解除")
	win(1)
	cast(1,"千鸟",0)
	check(gm.get_player(0).paralyze_turns == 1, "下次获胜可以正常用技能")
	for id in ["naruto","naruto_fy"]:
		await start([id,"sakura"])
		var actor := gm.get_player(0)
		actor.energy = 2
		for i in 2:
			win(0)
			cast(0,"影分身",-1)
		win(0)
		gm.submit_action(0,Action.CHARGE,-1,-1)
		check(actor.clone_count == 2 and actor.energy == 3, "两个影分身聚气得三气且保留分身 " + id)
		TowerMatchHost.TowerBuffs.apply_buff(actor,{"id":"clone"})
		TowerMatchHost.TowerBuffs.apply_buff(actor,{"id":"charge_bonus"})
		win(0)
		gm.submit_action(0,Action.CHARGE,-1,-1)
		check(actor.clone_count == 3 and actor.energy == 8, "分身和蓄锐祝福按原规则叠加 " + id)
	await start(["mightgai","sakura"])
	var gai := gm.get_player(0)
	gai.energy = 4
	gai.clone_count = 1
	check(not ActionRules.cost_issue(gai,gm._get_skill_by_name(gai,"分身")).is_empty(), "凯仍不能重复释放分身")

func _ready() -> void:
	add_child(gm)
	add_child(turns)
	turns.bind_session(gm)
	await test_counter()
	await test_glory()
	await test_copy()
	await test_knockdown_and_clones()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
