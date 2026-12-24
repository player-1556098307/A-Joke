## 在真实决策信号的调用栈内应答，另测提示返回后手动应答。所有提交共用 RoomTurns。
extends "res://tests/round_boundaries_test.gd"

const RASENGAN := preload("res://resources/characters/skills/螺旋丸.tres")
var turns := RoomTurns.new()
var prompts := []
var phases := []
var answers := {}
var old_dodge := -1
var shift_on_apply := false
var hp_paid := []

func begin(ids: Array, instant := {}) -> void:
	answers = instant
	shift_on_apply = false
	old_dodge = -1
	prompts.clear()
	hp_paid.clear()
	await start(ids)
	phases.clear()

func on_phase(phase: int) -> void:
	phases.append(phase)
	if shift_on_apply and phase == Phase.APPLYING:
		# 输入已获准，但阶段监听者在执行前移除了索引更小的技能。
		gm.get_player(0).lost_skills.append("普攻")

func answer(values: Array) -> void:
	var who := turns.owner_id
	var kind := turns.kind
	var stamp := turns.ticket
	check(turns.submit(who,stamp,kind,values),"接受当次响应 "+kind)
	check(not turns.submit(who,stamp,kind,values),"拒绝重复响应 "+kind)

func on_prompt() -> void:
	var label := turns.kind+str(turns.owner_id)
	prompts.append(label)
	if label == "dodge2":
		old_dodge = turns.ticket
	elif label == "dodge3":
		check(not turns.submit(3,old_dodge,"dodge",[true]),"上一位的同类票号不可用于下一位")
	if answers.has(label):
		answer(answers[label])

func play(skill: String, target: int, paid := 0) -> void:
	var actor := gm.get_player(0)
	var index := actor.get_all_skills().find(gm._get_skill_by_name(actor,skill))
	check(turns.submit(0,turns.ticket,"action",[Action.USE_SKILL,index,target,paid]),"出手 "+skill)

func once(label: String) -> void:
	var rows := []
	for p in gm._players:
		rows.append([p.hp,p.energy,p.phantom_count,p.bell_count,p.ftg_marks,p.pilgrimage_count,gm._match_record.player_stats[p.player_id].skill_use_count])
	print("CONTINUATION ",JSON.stringify([label,prompts,phases,gm._current_round_number,rows]))
	check(phases.count(Phase.APPLYING)==1 and phases.count(Phase.ELIMINATION)==1,"只执行及检查淘汰一次 "+label)
	check(phases.count(Phase.ROUND_END)==1 and gm._current_round_number==2 and turns.kind=="gesture","只推进一个回合 "+label)

func chain() -> void:
	await begin(["hashirama","minato","shisui_new","shisui_new"],{
		"ftg1":[BattleSession.FTGChoice.DODGE,-1],"counter1":[true],"dodge2":[false],"dodge3":[true],"bell0":[true]})
	var actor := gm.get_player(0)
	actor.energy = 4
	actor.ftg_marked_by.append(1)
	gm.get_player(1).energy = 2
	for i in [2,3]:
		gm.get_player(i).energy = 1
		gm.get_player(i).phantom_count = 1
	win(0)
	play("仙法·木龙覆花海",1)
	once("同步多重反应")
	check(prompts==["ftg1","counter1","dodge2","dodge3","bell0"],"按飞雷神、反击、两人幻影、招架顺序各开一次")
	check(actor.hp==7 and actor.energy==0 and actor.counter_stance and actor.bell_count==0,"原施法者被反击且只得钟、用钟一次")
	check(actor.ftg_marked_by.is_empty() and gm.get_player(1).energy==0 and gm.get_player(1).hp==8,"移除标记和反击耗气一次")
	check(gm.get_player(2).hp==4 and gm.get_player(2).phantom_count==1 and gm.get_player(3).hp==6 and gm.get_player(3).phantom_count==0,"两位响应互不覆盖")
	check(gm._match_record.player_stats[0].skill_use_count==1,"原行动只记录一次")

func projection(shift: bool) -> void:
	await begin(["emiya","minato"],{"project0":[1,RASENGAN.resource_path]})
	var actor := gm.get_player(0)
	actor.energy = 3
	actor.ftg_marked_by.append(1)
	win(0)
	check(actor.projected_skill==RASENGAN and actor.energy==2,"准备时复制只消耗一次投影费用")
	var index := actor.get_all_skills().find(RASENGAN)
	shift_on_apply = shift
	check(turns.submit(0,turns.ticket,"action",[Action.USE_SKILL,index,1,0]),"接受投影技能")
	check(turns.kind=="ftg" and actor.projected_skill==null and actor.energy==2,"先消耗投影，再等待拦截，技能气尚未扣")
	if turns.kind=="ftg":
		if not shift: actor.lost_skills.append("普攻")
		answer([BattleSession.FTGChoice.SKIP,-1])
	once("投影变序 "+str(shift))
	check(actor.energy==0 and gm.get_player(1).hp==5 and gm._match_record.player_stats[0].skill_use_count==1,"恢复原投影技能与目标，不重新查旧索引")

func tokens() -> void:
	for hero in ["hashirama","minato"]:
		await begin([hero,"minato"])
		var actor := gm.get_player(0)
		actor.ftg_marked_by.append(1)
		actor.bell_count = 1 if hero=="hashirama" else 0
		win(0)
		play("砸钟" if hero=="hashirama" else "飞雷神",1)
		check(turns.kind=="ftg" and actor.bell_count+actor.ftg_marks==(1 if hero=="hashirama" else 3),"拦截应答前保留钟或标记")
		check(not turns.submit(0,turns.ticket,"ftg",[BattleSession.FTGChoice.SKIP,-1]),"攻击者不能替防守者决定")
		answer([BattleSession.FTGChoice.SKIP,-1])
		once("特殊支付 "+hero)
		if hero=="hashirama":
			check(actor.bell_count==0 and gm.get_player(1).hp==7,"砸钟只消耗一个钟，命中不返还")
		else:
			check(actor.ftg_marks==2 and gm.get_player(1).ftg_marked_by==[0] and gm.get_player(1).hp==7.5,"飞雷神只消耗一个标记")

func marked_attacks() -> void:
	for move in [["naruto","螺旋丸",2],["xiye","原理血戒·断头台",4],["big_herta","魔法",3],
			["shisui","须佐能乎·斩",2],["shisui_new","日影舞",3],["minato","漂泊九尾",5]]:
		await begin([move[0],"minato","sakura"],{"hiroari0":[1,2,1,1]})
		var actor := gm.get_player(0)
		var defender := gm.get_player(1)
		var other := gm.get_player(2)
		var hp := other.hp
		actor.energy = move[2]
		actor.ftg_marked_by.append(1)
		if move[0]=="shisui_new": actor.phantom_count = 3
		if move[0]=="big_herta":
			defender.jiedu_by.append(0)
			other.jiedu_by.append(0)
		win(0)
		play(move[1],1)
		check(turns.kind=="ftg" and turns.owner_id==1 and turns.args==[0,[],true] and defender.hp==8,
			"技能生效前可免费闪避 "+move[1])
		if turns.kind!="ftg": continue
		answer([BattleSession.FTGChoice.DODGE,-1])
		check(defender.hp==8 and defender.delayed_damages.is_empty() and actor.ftg_marked_by.is_empty(),
			"闪避整个技能并移除标记 "+move[1])
		# 大黑塔对另一名已有【解】的目标造成伤害后回 1 气。
		check(actor.energy==(1 if move[0]=="big_herta" else 0) and prompts.count("ftg1")==1 and not "counter1" in prompts,"只付一次费用 "+move[1])
		if move[0]=="shisui": check(actor.susanoo_spiral_unlocked,"闪避不影响施法者解锁")
		if move[0] in ["big_herta","shisui_new","minato"]:
			check(other.hp==hp-(1.5 if move[0]=="minato" else 2.0),"保留其他目标的伤害 "+move[1])
		once(move[1])

func marked_followups() -> void:
	await begin(["caster","naruto","minato"])
	gm.get_player(0).sword_forge_unlocked = true
	gm.get_player(1).ftg_marked_by.append(2)
	win(0)
	play("圣剑锻造",1)
	answer([turns.args[0].find("螺旋丸"),2])
	check(turns.kind=="ftg" and turns.owner_id==2,"锻造用实际施法者的标记判断")
	if turns.kind=="ftg": answer([BattleSession.FTGChoice.DODGE,-1])
	check(turns.kind=="lake" and gm.get_player(2).delayed_damages.is_empty(),"免费攻击闪避后继续湖之加护")
	if turns.kind=="lake": answer([0])
	once("锻造后闪避")

	await begin(["shisui_new","minato","sakura"])
	var actor := gm.get_player(0)
	actor.energy = 3
	actor.phantom_count = 3
	gm.get_player(2).ftg_marked_by.append(1)
	win(0)
	play("日影舞",1)
	answer([1,2,1,-1])
	answer([BattleSession.FTGChoice.SWAP,2])
	check(gm.get_player(2).hp==2 and gm.get_player(1).hp==8,"日影舞换位保留原有段数")
	once("日影舞换位")

	await begin(["shisui_new","minato","sakura"])
	actor = gm.get_player(0)
	actor.energy = 3
	actor.phantom_count = 3
	actor.ftg_marked_by.append(1)
	gm.get_player(2).hp = 1
	win(0)
	play("日影舞",1)
	answer([1,2,2,1])
	answer([BattleSession.FTGChoice.DODGE,-1])
	check(gm.get_player(1).hp==8,"日影舞击杀后不得顺延到已经闪避的水门")
	once("日影舞顺延")

	for stage in [1,2]:
		await begin(["minato","minato","sakura"])
		actor = gm.get_player(0)
		actor.nine_tails_stage = stage
		actor.ftg_marked_by.append(1)
		win(0)
		answer([Action.CHARGE,-1,-1,0])
		check(turns.kind=="ftg" and turns.owner_id==1,"九尾后续攻击询问闪避")
		if turns.kind=="ftg": answer([BattleSession.FTGChoice.DODGE,-1])
		check(gm.get_player(1).hp==8 and gm.get_player(2).hp==(6 if stage==1 else 4),"只闪避本次九尾攻击")
		once("九尾阶段 "+str(stage))

func blood_payment() -> void:
	await begin(["mightgai","minato"])
	var actor := gm.get_player(0)
	actor.unlocked_skills.append(preload("res://resources/characters/skills/夜凯.tres"))
	actor.clone_count = 1
	actor.energy = 4
	actor.ftg_marked_by.append(1)
	win(0)
	play("夜凯",1,1)
	check(turns.kind=="ftg" and hp_paid==[1.0] and actor.hp==15 and actor.energy==5 and actor.limited_skills_used.is_empty(),"先支付生命补气，拦截前不占限定次数")
	if turns.kind=="ftg": answer([BattleSession.FTGChoice.DODGE,-1])
	once("血付后闪避")
	check(actor.energy==0 and actor.hp==15 and hp_paid.size()==1 and gm.get_player(1).hp==8,"闪避不退费、不重复血付")
	check(actor.clone_count==0 and actor.limited_skills_used.has("夜凯") and actor.limited_skills_used.has("双龙戏珠"),"变招共享限定次数")

func forge() -> void:
	await begin(["caster","emiya","naruto"])
	var caster := gm.get_player(0)
	var user := gm.get_player(1)
	caster.sword_forge_unlocked = true
	user.projected_skill = RASENGAN
	win(0)
	play("圣剑锻造",1)
	check(turns.kind=="forge" and caster.energy==2 and user.energy==0,"锻造发起者先支付三气")
	var choice: int = turns.args[0].find("螺旋丸")
	user.lost_skills.append("普攻")
	answer([choice,2])
	check(turns.kind=="lake" and user.energy==0 and not user.projected_skill and gm.get_player(2).hp==3,"开窗后选项变序，仍免费施放原投影")
	answer([0])
	once("锻造")
	check(caster.energy==3 and gm._match_record.player_stats[0].skill_use_count==1 and gm._match_record.player_stats[1].skill_use_count==1,"加护与两次独立用技记账")

func end_choice(hero: String, instant: bool) -> void:
	var kind := "dream" if hero=="oberon" else "lake"
	await begin([hero,"naruto"],{kind+"0":[0],"curtain0":[true]} if instant else {"curtain0":[true]})
	var target := gm.get_player(1)
	target.delayed_damages.append({"trigger_in":2,"damage":1.0,"attacker_id":1})
	win(0)
	check(turns.submit(0,turns.ticket,"action",[Action.CHARGE,-1,-1,0]),"主动聚气")
	if not instant: answer([0])
	once(kind+" 同步="+str(instant))
	check(target.hp==6 and target.delayed_damages.size()==1 and target.delayed_damages[0].trigger_in==1,"结束阶段只推进一次延迟倒计时 "+kind)
	check(gm.get_player(0).damage_double_next if hero=="oberon" else gm.get_player(0).energy==7,"结束效果一次 "+kind)

func dances() -> void:
	await begin(["shisui_new","hashirama"])
	var actor := gm.get_player(0)
	actor.energy = 3
	actor.phantom_count = 3
	win(0)
	play("日影舞",1)
	check(turns.kind=="hiroari" and actor.energy==0 and actor.phantom_count==3,"日影舞先付气，目标确认后才付幻影")
	answer([1,1,1,1])
	once("日影舞")
	check(actor.phantom_count==0 and gm.get_player(1).hp==2,"四段伤害只消耗三幻影")
	await begin(["shisui","hashirama"])
	actor = gm.get_player(0)
	actor.energy = 4
	win(0)
	play("宇智波流·日晕舞",1)
	check(turns.kind=="hiano" and actor.energy==2,"日晕舞先扣两气")
	answer([1])
	once("日晕舞衔接")
	check(actor.energy==0 and gm.get_player(1).hp==5,"中断后衔接九十九再扣两气")

func nested() -> void:
	await begin(["hashirama","naruto"])
	var actor := gm.get_player(0)
	actor.bell_count = 2
	win(0)
	turns.submit(0,turns.ticket,"action",[Action.CHARGE,-1,-1,0])
	var stamp := turns.ticket
	var duplicate := []
	gm.counter_stance_entered.connect(func(_pid):
		if duplicate.is_empty():
			duplicate.append(null)
			duplicate[0]=turns.submit(0,stamp,"bell",[true]),CONNECT_ONE_SHOT)
	answer([true])
	once("同步重复招架")
	print("DUPLICATE BELL ",duplicate," remaining=",actor.bell_count)
	check(duplicate==[false] and actor.bell_count==1,"招架已生效，重复响应不再消耗钟")

	await begin(["caster","naruto_fy","hashirama"])
	gm.get_player(0).sword_forge_unlocked = true
	win(0)
	play("圣剑锻造",1)
	var forge_stamp := turns.ticket
	var choice: int = turns.args[0].find("螺旋丸")
	duplicate.clear()
	gm.sword_forge_used.connect(func(_caster,_user,_skill):
		if duplicate.is_empty():
			duplicate.append(null)
			duplicate[0]=turns.submit(0,forge_stamp,"forge",[choice,2]),CONNECT_ONE_SHOT)
	answer([choice,2])
	print("DUPLICATE FORGE ",duplicate," hp=",gm.get_player(2).hp," uses=",gm._match_record.player_stats[1].skill_use_count)
	check(duplicate==[false] and gm.get_player(2).hp==7 and gm._match_record.player_stats[1].skill_use_count==1,"已施放的免费技能不能同步再提交")
	if turns.kind=="lake": answer([0])
	once("同步重复锻造")

func _ready() -> void:
	add_child(gm)
	add_child(turns)
	turns.bind_session(gm)
	turns.prompt_changed.connect(on_prompt)
	gm.phase_changed.connect(on_phase)
	gm.hp_payment_made.connect(func(_pid,cost): hp_paid.append(cost))
	await nested()
	await chain()
	await projection(false)
	await projection(true)
	await tokens()
	await marked_attacks()
	await marked_followups()
	await blood_payment()
	await forge()
	await dances()
	for hero in ["caster","oberon"]:
		for instant in [false,true]: await end_choice(hero,instant)
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
