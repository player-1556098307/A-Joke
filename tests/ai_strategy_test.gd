extends "res://tests/round_boundaries_test.gd"

var seats := DistanceSystem.new()
var players: Array[PlayerState] = []

func make(ids: Array, energy := 0) -> PlayerState:
	players.clear()
	var order: Array[int] = []
	for id in ids:
		var p := PlayerState.new(players.size(),id,CharacterRegistry.get_character(id),false)
		order.append(p.player_id)
		players.append(p)
	players[0].energy = energy
	seats.setup(order)
	return players[0]

func choose(ai: AIController) -> Dictionary:
	var p := players[0]
	var move := ai.decide_action(p,players,seats)
	if move.action==Action.CHARGE:
		return {"name":"聚气","id":-1}
	var skill := ActionRules.effective(p,p.get_all_skills()[move.skill_index])
	var target := players[move.target_id] if move.target_id>=0 else null
	check(ActionRules.valid_choice(p,skill,target,players,seats) and move.hp_paid==ActionRules.hp_cost(p,skill),
		"非法出招 "+p.player_name+" "+skill.rule_name())
	return {"name":skill.rule_name(),"id":move.target_id}

func habits() -> void:
	for hard in [false,true]:
		var ai := AIController.new(hard)
		var p := make(["naruto","sasuke","emiya"])
		var counter := 0
		for i in 200:
			ai.hands.reveal({0:Gesture.SKIP,1:Gesture.ROCK,2:Gesture.PAPER})
			players[1].current_gesture = Gesture.SCISSORS
			var hand := ai.decide_gesture(p,[0,1])
			players[1].current_gesture = Gesture.PAPER
			check(ai.decide_gesture(p,[0,1])==hand,"同一窗口不重抽")
			counter += int(hand==Gesture.PAPER)
		check(counter>=(184 if hard else 130),"按实际对手历史克制固定出石头 "+str(counter))
		var sequence := [1,1,2,1,1,3]
		var successes := 0
		ai = AIController.new(hard)
		for i in 240:
			var hand := ai.decide_gesture(p,[0,1])
			var actual: int = sequence[i%6]
			if i>=30 and hand%3==actual-1:
				successes += 1
			ai.hands.reveal({0:hand,1:actual})
		print("AI_SIM pattern doomsday=",hard," ",successes,"/210")
		if hard:
			check(successes>180,"末日识别相同起手、不同后续的长序列")
	gm.setup_game({"players":[{"name":"p","character":players[0].character,"is_human":true}],
		"ai_difficulty":"doomsday","mirror_only":true})
	check(gm._ai_controller.advanced,"难度进入对局")
	var old := gm._ai_controller
	gm.setup_game({"players":[{"name":"p","character":players[0].character,"is_human":true}],
		"ai_difficulty":"normal","mirror_only":true})
	check(gm._ai_controller!=old and not gm._ai_controller.advanced,"新局重置记忆与难度")

func tactics(hard: bool) -> void:
	var ai := AIController.new(hard)
	for entry in CharacterRegistry.list():
		var actor := make([entry.id,"naruto","sasuke"],6)
		actor.ftg_marks = 3
		actor.phantom_count = 3 if entry.id=="shisui_new" else 0
		var initial := actor.capture_backtrack_snapshot()
		var move := choose(ai)
		check(move.name!="聚气",entry.id+" 满足条件时主动出手")
		check(initial==actor.capture_backtrack_snapshot(),entry.id+" 决策不改变状态")
	var p := make(["sasuke","naruto","sakura"],2)
	players[2].energy = 4
	check(choose(ai)=={"name":"千鸟","id":2},"优先麻痹即将出重拳的对手")
	players[2].bati_active = true
	check(choose(ai).id==1,"不浪费控制在霸体上")
	players[2].hp = 1
	check(choose(ai)=={"name":"普攻","id":2},"用低耗普攻补刀")
	players[2].invincible_turns = 1
	check(choose(ai).id==1,"无敌时换目标")
	players[2].invincible_turns = 0
	players[2].delayed_damages.append({"trigger_in":1,"damage":2.0})
	check(choose(ai).id==1,"不抢回合末已确定的击杀")
	p.skill_disabled_turns = 1
	check(choose(ai).name=="普攻","封技只剩普攻")
	p.knockdown_turns = 1
	check(choose(ai).name=="聚气","击飞聚气")
	p = make(["xiye","naruto"],4)
	players[1].shield = -1
	players[1].invincible_turns = 1
	check(choose(ai).name=="原理血戒·断头台","穿透可越过圣盾和无敌")
	p = make(["mightgai","naruto"],5)
	p.gate_count = 8
	p.clone_count = 1
	p.unlocked_skills.append(preload("res://resources/characters/skills/夜凯.tres"))
	check(choose(ai).name=="双龙戏珠","分身衍生限定技")
	p = make(["edohashirama","naruto","sasuke"],4)
	players[1].team_id = 1
	p.team_id = 1
	players[1].hp = 1
	check(choose(ai).name not in ["仙法·真数千手","木龙之术","仙法·花树界降临"],"不波及濒死队友")
	p = make(["sasuke","naruto","herta","sakura"],2)
	p.team_id = 1
	players[2].team_id = 1
	ai.observe_action(players[2],players[2].get_all_skills()[0],players[3])
	check(choose(ai).id==3,"跟队友集火")
	p = make(["big_herta","naruto","naruto"],1)
	ai = AIController.new(hard)
	for i in 2:
		ai.observe_action(players[2],players[2].get_all_skills()[0],p)
	check(choose(ai).id==2,"连续被针对后还击")
	ai.observe_action(p,p.get_all_skills()[0],players[2])
	check(choose(ai).id==1,"一次警告后不死追")
	p = make(["naruto","minato"],1)
	p.ftg_marked_by.append(1)
	players[1].energy = 2
	check(choose(ai).name=="飞雷神拔除","拆掉能被反击的标记")
	p = make(["shisui_new","sasuke","naruto"],2)
	p.phantom_count = 3
	check(choose(ai).name=="聚气","保留三层幻影攒日影舞")
	players[1].hp = 2
	players[2].hp = 6
	check(ai.dance_targets(p,players)==[1,2,2,2],"四段斩分配给两个可击倒的目标")
	p = make(["sasuke2","naruto","sakura"],1)
	check(choose(ai).name=="聚气","多人混战先蓄力，不用普攻引战")
	p.energy = 3
	check(choose(ai).name=="火遁·豪龙火","豪龙火解锁麒麟")
	p.unlocked_skills.append(preload("res://resources/characters/skills/kirin.tres"))
	p.energy = 4
	check(choose(ai).name=="麒麟","已解锁的麒麟用于群控")
	p = make(["hashirama","naruto"],2)
	players[1].hp = 4
	players[1].paralyze_turns = 2
	check(choose(ai).name=="木龙之术·豪","禁锢后用增伤补刀")
	p = make(["caster","sasuke","naruto"],3)
	p.team_id = 1
	players[1].team_id = 1
	players[1].energy = 1
	check(ai.lake_target(p,players)==players[1],"补一气使队友能够施放千鸟")
	p = make(["caster","sasuke","naruto"],5)
	p.sword_forge_unlocked = true
	var cast := ai.forge(p,players[1],players[1].get_all_skills(),players,seats)
	check(cast.id==2,"混战锻造不能让对方打回自己")
	p = make(["naruto_fy","naruto","naruto"],2)
	players[1].counter_stance = true
	players[1].hp = 1
	players[2].hp = 1
	p.hp = 1
	check(choose(ai).id==2,"两个残血目标中避开致死反击")

func expect_move(ai: AIController, label: String, reason: String) -> void:
	var move := choose(ai)
	check(move.name==label,players[0].player_name+" "+reason+"，实际 "+move.name)

# 每个模板至少一个有竞争选项的局面，防止仅检查“放过技能”漏掉错误决策。
func hero_plans(hard: bool) -> void:
	var ai := AIController.new(hard)
	var p := make(["naruto","sakura"],1)
	expect_move(ai,"影分身","首手分身换充能")
	ai.observe_action(p,p.get_all_skills()[2],p)
	ai.observe_action(p,null,null)
	p.energy = 2
	expect_move(ai,"螺旋丸","补气后进攻，不重复补分身")
	p = make(["naruto_fy","sasuke","herta"],3)
	players[1].energy = 2
	expect_move(ai,"螺旋手里剑","打断对面两人的出招")
	p = make(["sasuke","naruto","naruto_fy","herta"],3)
	players[1].untargetable_turns = 1
	players[3].untargetable_turns = 1
	expect_move(ai,"豪火球之术","远位改用延伤")
	p = make(["sasuke2","naruto"],2)
	expect_move(ai,"千鸟锐枪","单挑先控")
	p = make(["sakura","naruto"],2)
	p.hp = 2
	p.delayed_damages.append({"trigger_in":1,"damage":2.0})
	expect_move(ai,"治疗","救回回合末致死血量")
	p = make(["sakura_fy","naruto"],3)
	players[1].hp = 3
	expect_move(ai,"聚气","留气怪力斩杀")
	p.energy = 4
	expect_move(ai,"怪力","兑现斩杀")
	p = make(["hashirama","naruto"],0)
	p.limited_skills_used.append("明神门")
	p.bell_count = 1
	expect_move(ai,"砸钟","用钟换控制")
	p = make(["edohashirama","naruto","sakura"],4)
	p.limited_skills_used.append("明神门")
	expect_move(ai,"仙法·真数千手","无友伤时群攻")
	p = make(["mightgai","naruto"],3)
	p.gate_count = 7
	p.clone_count = 1
	expect_move(ai,"聚气","保留分身开八门")
	p = make(["minato","naruto","sasuke"],0)
	p.ftg_marks = 3
	players[1].ftg_marked_by.append(0)
	check(choose(ai)=={"name":"飞雷神","id":2},"水门换目标挂标记")
	p = make(["xiye","naruto"],4)
	players[1].shield = -1
	expect_move(ai,"原理血戒·断头台","穿盾斩杀")
	p = make(["emiya","naruto"],5)
	expect_move(ai,"无限剑制","留足强制胜出后的攻击费用")
	p.binding_field_turns = 3
	expect_move(ai,"伪·螺旋剑","结界内不重复开场")
	p = make(["izuna","naruto"],2)
	p.hp = 2
	expect_move(ai,"宇智波流","低血量防反")
	p = make(["shisui","naruto"],4)
	expect_move(ai,"宇智波流·日晕舞","四气衔接九十九")
	p = make(["shisui_new","naruto"],3)
	p.phantom_count = 3
	expect_move(ai,"日影舞","三幻影收割")
	p = make(["herta","sasuke","naruto"],1)
	players[1].hp = 2
	players[2].hp = 3
	check(choose(ai).id==2,"黑塔攻击从恰好半血跨到半血以下的目标")
	p = make(["big_herta","naruto","naruto"],3)
	players[2].jiedu_by.append(0)
	players[2].hp = 5
	check(choose(ai)=={"name":"魔法","id":2},"集中魔法主伤与解的加伤")
	p = make(["oberon","naruto"],5)
	p.damage_double_next = true
	check(not ai.wants_curtain(p,players,seats),"奥伯龙保留双倍伤害")
	expect_move(ai,"于彼方点缀的梦之童话","翻倍斩杀")
	p.night_curtain_active = true
	p.energy = 1
	p.shield = 1
	players[1].shield = 3
	expect_move(ai,"聚气","夜幕下零伤普攻不能破盾")
	p = make(["caster","sasuke","naruto"],3)
	p.team_id = 1
	players[1].team_id = 1
	players[1].energy = 4
	check(choose(ai)=={"name":"Around Caliburn","id":1},"卡斯特给已就绪队友双倍伤害")
	p.sword_forge_unlocked = true
	expect_move(ai,"圣剑锻造","解锁后让队友免费施法")

func reserve_skills(hard: bool) -> void:
	var ai := AIController.new(hard)
	# 复现原交叉赛：残血时也需要保留下一击的费用。
	var p := make(["shisui","sakura"],1)
	p.hp = 2
	players[1].energy = 3
	players[1].hp = 3
	expect_move(ai,"聚气","一气非致命普攻不能打断须佐蓄力")
	p.energy = 2
	expect_move(ai,"宇智波流·日晕舞","二气连击击倒三血目标")
	players[1].hp = 6
	for energy in [2,3]:
		p.energy = energy
		expect_move(ai,"聚气","单挑保留四气日晕舞接九十九")
	p.energy = 4
	expect_move(ai,"宇智波流·日晕舞","四气打完六段")
	p.energy = 1
	players[1].hp = 1
	expect_move(ai,"普攻","须佐一气补刀")
	p = make(["shisui","sakura","sakura_fy"],2)
	expect_move(ai,"须佐能乎·斩","混战仍由斩解锁螺旋")
	p.susanoo_spiral_unlocked = true
	p.unlocked_skills.append(preload("res://resources/characters/skills/须佐能乎·螺旋.tres"))
	expect_move(ai,"须佐能乎·螺旋","混战继续解锁九十九")
	p = make(["shisui_new","naruto_fy"],1)
	p.hp = 3
	p.phantom_count = 3
	players[1].hp = 3.5
	for energy in [1,2]:
		p.energy = energy
		expect_move(ai,"聚气","天劫三幻影残局蓄力")
	p.energy = 3
	expect_move(ai,"日影舞","达到三气后兑现四段攻击")
	p.energy = 1
	players[1].hp = 2.5
	expect_move(ai,"普攻","三幻影普攻可以直接击倒")
	p.phantom_count = 2
	players[1].hp = 6
	expect_move(ai,"聚气","已有幻影时为闪避留一气")
	p.energy = 2
	expect_move(ai,"普攻","仍需普攻积攒第三个幻影")
	for id in ["sasuke","sasuke2","emiya","izuna","minato"]:
		p = make([id,"emiya"],1)
		p.hp = 2
		players[1].energy = 2
		expect_move(ai,"聚气","威胁高时不提前耗掉最后一气")
		players[1].hp = 1
		expect_move(ai,"普攻","能补刀就不等下一轮")
		players[1].hp = 6
		p.skill_disabled_turns = 1
		expect_move(ai,"普攻","封技时不等待被禁用的技能")
		p.skill_disabled_turns = 0
		players[1].shield = -1
		expect_move(ai,"普攻","低费消耗一次性圣盾")
	p = make(["big_herta","naruto"],2)
	players[1].jiedu_by.append(0)
	expect_move(ai,"聚气","已挂解时攒最后一气放魔法")
	for id in ["naruto","naruto_fy","mightgai","sakura","sakura_fy"]:
		var cost := 3 if id=="sakura_fy" else 2 if id=="sakura" else 1
		p = make([id,"emiya"],cost)
		if id.begins_with("naruto"):
			p.clone_count = 1
		players[1].energy = 2
		expect_move(ai,"聚气","差一气时不提前消耗普攻费用")
		players[1].hp = 1
		expect_move(ai,"普攻","保留补刀")
	p = make(["shisui","naruto"],1)
	p.max_energy = 1
	expect_move(ai,"普攻","不能为超过气上限的技能等待")
	p = make(["herta","naruto"],1)
	expect_move(ai,"普攻","黑塔只有普攻与被动")
	p = make(["xiye","naruto"],1)
	expect_move(ai,"普攻","满血希耶尔利用普攻翻倍和回气")

func mode_and_reply() -> void:
	var p := make(["big_herta","naruto","naruto"],1)
	p.team_id = 1
	players[1].team_id = 2
	players[2] = PlayerState.new(2,"医疗兵",preload("res://resources/characters/tower/医疗兵.tres"),false)
	players[2].team_id = 2
	check(choose(AIController.new(false,true)).id==2,"尖塔优先阻止治疗")
	p = make(["sasuke","naruto","emiya"],2)
	p.hp = 4
	players[2].energy = 2
	players[1].hp = 3
	check(choose(AIController.new(true))=={"name":"千鸟","id":2},"末日打断足以致死的螺旋剑")
	p = make(["sasuke","naruto"],4)
	p.damage_double_next = true
	players[1].shield = -1
	var turn := AIController.Turn.new(p,players,seats,true,[],p.get_all_skills())
	var chidori := turn.skills[2]
	turn.damage(chidori,players[1],false,true)
	check(not turn.after_double and turn.after_shield==0,"第一击耗掉翻倍与圣盾")
	turn.continuation(chidori,players[1],0)
	check(turn.damage(chidori,players[1],false,false,true)==2,"第二击不复用双倍或护盾")
	check(p.damage_double_next and players[1].shield==-1 and p.energy==4,"推演不污染对局")

func network_difficulty() -> void:
	var room := {"mode":"ffa","max_players":2,"limits":{},"ai_difficulty":"doomsday","slots":[]}
	for id in ["naruto","sasuke"]:
		room.slots.append({"character":id,"player_name":id,"is_ai":true,"peer_id":-1})
	var host := NetworkGameHost.new()
	add_child(host)
	host.initialize_from_config(RoomManager._build_server_config(room))
	check(host._game_manager._ai_controller.advanced,"房主难度进入权威战斗")
	host._game_manager.end_session()
	host.queue_free()

# 对局中由行动方驱动状态机，受击闪避按防守方的难度决定。
class DuelBot extends AIController:
	var defender: AIController
	func wants_dodge(player: PlayerState, attacker: PlayerState, skill: SkillData, distances: DistanceSystem) -> bool:
		return defender.wants_dodge(player,attacker,skill,distances)

# 可选同角色双向对战，跳过显示等待，按实际赢家分派行动。双方只收到揭晓后的相同数据。
class Duel extends BattleSession:
	var bots: Array[AIController]
	func _process_ai_gestures() -> void:
		pass
	func _prepare_winner(pid: int, tiebreak := false) -> void:
		_ai_controller = bots[pid]
		super._prepare_winner(pid,tiebreak)
	func _start_action_input() -> void:
		_ai_controller = bots[_sole_winner_id]
		super._start_action_input()
	func play(cd: CharacterData, doom: int, opponent: CharacterData = null, schedule := 0) -> int:
		setup_game({"players":[{"name":"A","character":cd,"is_human":false},
			{"name":"B","character":opponent if opponent else cd,"is_human":false}],"mirror_only":true})
		bots.clear()
		for i in 2:
			var bot := DuelBot.new(doom==i)
			bot.defender = AIController.new(doom!=i)
			bots.append(bot)
		var rng := RandomNumberGenerator.new()
		rng.seed = schedule
		var first := 0
		_enter_phase(GamePhase.GESTURE_INPUT)
		for step in 600:
			if _current_phase==GamePhase.GAME_OVER:
				return _match_record.winner_id
			if _current_phase!=GamePhase.GESTURE_INPUT:
				break
			if opponent:
				# 每两轮各一次基础先手。控制、强制判胜和夺权仍由真实结算器处理。
				if step%2==0:
					first = rng.randi_range(0,1)
				for id in _rps_participants:
					get_player(id).current_gesture = PlayerState.Gesture.ROCK if id==(first+step)%2 else PlayerState.Gesture.SCISSORS
			else:
				for id in _rps_participants:
					get_player(id).current_gesture = bots[id].decide_gesture(get_player(id),_rps_participants)
			_ai_controller = bots[0]
			if not opponent:
				bots[1].hands.reveal({0:get_player(0).current_gesture,1:get_player(1).current_gesture})
			_resolve_round()
		return -2

func duels() -> void:
	var duel := Duel.new()
	add_child(duel)
	var wins := 0
	var draws := 0
	var total := 0
	for entry in CharacterRegistry.list():
		var won := 0
		for i in 20:
			seed(7654+total)
			var result := duel.play(entry.resource,i%2)
			won += int(result==i%2)
			draws += int(result==-1)
			total += 1
			check(result!=-2,"对局未结束 "+entry.id)
			duel.end_session()
		wins += won
		print("AI_SIM ",entry.id," ",won,"/20")
	print("AI_SIM doomsday wins=",wins," draws=",draws," total=",total)

func fixed_turns(first_seed: int) -> void:
	var duel := Duel.new()
	add_child(duel)
	var roster := CharacterRegistry.list()
	var wins := 0
	var draws := 0
	var stalls := 0
	var sweep := [0,0]
	for a in roster.size():
		var won := 0
		for b in roster.size():
			var schedule := first_seed+a*roster.size()+b
			var pair := 0
			for side in 2:
				seed(schedule)
				var result := duel.play(roster[a].resource,side,roster[b].resource,schedule)
				won += int(result==side)
				pair += 1 if result==side else (-1 if result==1-side else 0)
				draws += int(result==-1)
				if result==-2:
					stalls += 1
					print("AI_STALL ",roster[a].id," ",roster[b].id," ",side)
				duel.end_session()
			if absi(pair)==2:
				sweep[int(pair>0)] += 1
		wins += won
		print("AI_PAIR ",roster[a].id," ",won)
	print("AI_FIXED seed=",first_seed," wins=",wins," draws=",draws," stalls=",stalls," total=",2*roster.size()*roster.size()," sweeps (normal/doom)=",sweep)
	check(stalls==0,"固定出手测试无僵局")

func _ready() -> void:
	add_child(gm)
	seed(1234)
	habits()
	tactics(false)
	tactics(true)
	hero_plans(false)
	hero_plans(true)
	reserve_skills(false)
	reserve_skills(true)
	mode_and_reply()
	network_difficulty()
	if "--duels" in OS.get_cmdline_user_args():
		duels()
	if "--tactics" in OS.get_cmdline_user_args():
		fixed_turns(11073)
		fixed_turns(57289)
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(int(failed>0))
