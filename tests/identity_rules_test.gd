## 临时显示名不能改变角色来源、技能归属或已生效的角色规则。
extends "res://tests/round_boundaries_test.gd"

const SAGE := preload("res://resources/characters/tower/漩涡鸣人（仙人模式）.tres")
const MEDIC := preload("res://resources/characters/tower/医疗兵.tres")
const ZEUS := preload("res://resources/characters/tower/宙斯（幻象）.tres")
const ZEUS_2 := preload("res://resources/characters/tower/宙斯（幻象·二阶段）.tres")
const NIGHT := preload("res://resources/characters/skills/夜凯.tres")
const EVENING := preload("res://resources/characters/skills/夕象.tres")

func renamed(cd: CharacterData, signature := "") -> CharacterData:
	var copy := cd.duplicate(false) as CharacterData
	copy.template_path = cd.source_path()
	copy.character_name = "临时名"
	copy.skills = cd.skills.duplicate()
	for i in cd.skills.size():
		if cd.skills[i].skill_name == signature:
			copy.skills[i] = gm._copy_skill_with_bonus(cd.skills[i],0)
			copy.skills[i].skill_name = "临时技能名"
	return copy

func begin(cd: CharacterData, tower := false) -> void:
	gm.setup_game({"tower_mode":tower,"players":[
		{"name":"A","character":cd,"is_human":true},
		{"name":"B","character":CharacterRegistry.get_character("naruto"),"is_human":true}]})
	await get_tree().process_frame

func registry() -> void:
	var sources := {}
	for entry in CharacterRegistry.list():
		var cd := renamed(entry.resource)
		check(CharacterRegistry.id_for(cd) == entry.id,"角色副本保留注册 ID "+entry.id)
		var state := PlayerState.new(0,"test",cd,true)
		check(NetworkProtocol.serialize_player_state(state).char_id == entry.res_path,"网络角色仍用原始资源路径 "+entry.id)
		for skill in cd.skills:
			sources[skill.resource_path] = entry.id
			check(CharacterRegistry.skill_owner(entry.resource,skill) == entry.id,"初始技能归属 "+entry.id+"/"+skill.skill_name)
	check(CharacterRegistry.list().size()==19 and sources.size()==80,"19 名角色的 80 个初始条目有独立来源")
	var emiya := CharacterRegistry.get_character("emiya")
	for id in ["naruto","naruto_fy","minato","hashirama","edohashirama"]:
		var cd := CharacterRegistry.get_character(id)
		for s in cd.skills:
			if s.skill_name not in ["普攻","螺旋丸","明神门"]: continue
			var free := gm._copy_skill_zero_cost(s)
			free.skill_name = "临时名称"
			check(CharacterRegistry.skill_owner(emiya,free)==id,"同名技的免费副本仍保留来源 "+id+"/"+s.skill_name)
	var projection := gm._copy_skill_with_bonus(preload("res://resources/characters/skills/投影.tres"),0)
	projection.skill_name = "临时投影"
	check(not projection.can_be_copied(),"改名的投影仍不能被复制")
	var actor := PlayerState.new(0,"A",emiya,true)
	actor.energy = 2
	check(not ActionRules.cost_issue(actor,projection).is_empty(),"投影只在准备阶段可用")

func replacements() -> void:
	var actor := PlayerState.new(0,"A",CharacterRegistry.get_character("emiya"),true)
	var variants := [
		[NIGHT,preload("res://resources/characters/skills/双龙戏珠.tres"),"mightgai"],
		[preload("res://resources/characters/skills/树界降诞.tres"),preload("res://resources/characters/skills/花树界降临.tres"),"edohashirama"],
		[preload("res://resources/characters/skills/木人之术.tres"),preload("res://resources/characters/skills/木龙之术.tres"),"edohashirama"]]
	for pair in variants:
		var copy := gm._copy_skill_with_float_bonus(pair[0],0.0)
		copy.skill_name = "投影副本"
		actor.energy = 3
		actor.clone_count = 0
		check(ActionRules.effective(actor,copy)==copy,"变招前保留副本 "+pair[0].skill_name)
		actor.energy = 4
		actor.clone_count = 1
		check(ActionRules.effective(actor,copy)==pair[1],"改名后仍按条件变招 "+pair[0].skill_name)
		check(CharacterRegistry.skill_owner(actor.character,copy)==pair[2],"复制者不覆盖技能来源 "+pair[0].skill_name)

func character_rules() -> void:
	await begin(renamed(CharacterRegistry.get_character("shisui"),"须佐能乎·斩"))
	gm.get_player(0).energy = 1
	gm.get_player(0).has_kotoamatsukami_skill = true
	gm.get_player(1).hp = 1
	win(0)
	cast(0,"普攻",1)
	check(gm.get_player(0).koto_awaiting_confirm,"须佐止水仍可夺舍")
	await begin(renamed(CharacterRegistry.get_character("shisui_new"),"日影舞"))
	gm.get_player(0).energy = 1
	win(0)
	cast(0,"普攻",1)
	check(gm.get_player(0).phantom_count == 1,"天劫止水普攻获得幻影")
	await begin(renamed(CharacterRegistry.get_character("mightgai"),"八门遁甲"))
	win(0)
	gm.submit_action(0,Action.CHARGE,-1,-1)
	check(gm.get_player(0).gate_count==1,"迈特凯聚气开门")
	await begin(renamed(CharacterRegistry.get_character("hashirama")))
	gm.get_player(0).energy = 1
	win(0)
	cast(0,"普攻",1)
	check(gm.get_player(0).bell_count==1 and gm.get_player(0).stomp_active==0,"侠影柱间得钟，不触发跺脚")
	var edo := renamed(CharacterRegistry.get_character("edohashirama"),"仙法·树界降诞")
	await begin(edo)
	win(0)
	cast(0,"普攻",1)
	check(gm.get_player(0).max_energy==6 and gm.get_player(0).stomp_active==1,"秽土柱间气上限和跺脚")
	await begin(renamed(SAGE,"蛙组手"),true)
	var sage := gm.get_player(0)
	var before := sage.energy
	win(0)
	gm.submit_action(0,Action.CHARGE,-1,-1)
	check(sage.max_energy==999 and sage.energy==before+2,"仙人鸣人同名被动不同效果")
	for cd in [ZEUS,ZEUS_2]:
		await begin(renamed(cd),true)
		win(0)
		var p := gm.get_player(0)
		check(p.is_zeus_boss and p.action_points==(2 if cd==ZEUS else 3),"宙斯形态依据模板 "+cd.character_name)

func decisions() -> void:
	seed(103)
	var ai := AIController.new()
	for rename in [false,true]:
		await begin(renamed(MEDIC) if rename else MEDIC,true)
		var medic := gm.get_player(0)
		medic.team_id = 2
		var ally := gm.get_player(1)
		ally.team_id = 2
		ally.hp = 1
		var enemy := PlayerState.new(2,"C",CharacterRegistry.get_character("sasuke"),true)
		enemy.team_id = 1
		gm._players.append(enemy)
		gm._distance_system.setup([0,1,2])
		var move := ai.decide_action(medic,gm.get_alive_players(),gm._distance_system)
		check(move.action==Action.USE_SKILL and move.target_id==1 and medic.get_all_skills()[move.skill_index].skill_name=="治疗","医疗兵识别与治疗优先级 "+str(rename))
		ally.untargetable_turns = 1
		move = ai.decide_action(medic,gm.get_alive_players(),gm._distance_system)
		check(move.target_id!=1,"医疗兵不提交无法选择的伤员 "+str(rename))

	# 用费用调整过的临时副本覆盖非零支付意图，不改正式夕象的消耗或 AI 选招优先级。
	await begin(CharacterRegistry.get_character("mightgai"))
	var gai := gm.get_player(0)
	var paid := gm._copy_skill_with_bonus(EVENING,0)
	paid.energy_cost = 3
	gai.unlocked_skills.append(paid)
	gai.energy = 1
	win(0)
	var move := ai.decide_action(gai,gm.get_alive_players(),gm._distance_system)
	check(move.action == Action.USE_SKILL and gai.get_all_skills()[move.skill_index] == paid,"保留夕象偏好和原索引")
	check(gai.pending_hp_payment==0 and move.get("hp_paid",0)==2,"决策携带血付意图且不修改玩家")
	check(not gm.submit_action(0,move.action,move.skill_index,move.target_id,1) and gai.hp==16 and gai.energy==1,"拒绝错误费用且不扣费")
	check(gm.submit_action(0,move.action,move.skill_index,move.target_id,move.get("hp_paid",0)) and gai.hp==14,"接受准确支付意图")

func _ready() -> void:
	add_child(gm)
	registry()
	replacements()
	await character_rules()
	await decisions()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
