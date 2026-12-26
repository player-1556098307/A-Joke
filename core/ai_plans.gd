## 一个角色每次行动只建一次计划。偏好以约 1 点有效伤害为单位，不能覆盖合法性和必杀判断。
extends "res://core/ai_tactics.gd"

const KIRIN = preload("res://resources/characters/skills/kirin.tres")

var opening: bool
var endgame: bool
var tower: bool
var team: bool
var focus: PlayerState
var rival: String
var safe: bool
var guarded: bool
var charge := 0.0
var bias := {}
var own_due: float
var last_move: String

func prepare(turns: int, previous: String, in_tower: bool) -> void:
	tower = in_tower
	team = actor.team_id!=0
	last_move = previous
	own_due = due(actor)
	for t in enemies:
		_counter(t)
		if t.untargetable_turns or (due(t)>=t.hp and not t.immortal_medal and not t.niepan_active):
			continue
		if not focus or priority[t]>priority[focus]:
			focus = t
	if not focus:
		focus = enemies[0]
	rival = identity[focus]
	guarded = focus.shield!=0 or focus.clone_count>0 or focus.immune_next_attack
	endgame = enemies.size()==1 and (focus.hp<=3 or actor.hp<=3 or focus.hp<=focus.get_max_hp()*.3)
	opening = turns<2 and not endgame
	safe = (not lethal if advanced else risk<actor.hp or actor.shield==-1) and own_due<actor.hp
	if actor.skill_disabled_turns>0:
		return
	if melee and safe and actor.energy<2:
		charge = .85
	match hero:
		"naruto": _naruto()
		"naruto_fy": _naruto_fy()
		"sasuke": _sasuke()
		"sasuke2": _sasuke_fy()
		"sakura": _sakura()
		"sakura_fy": _sakura_fy()
		"hashirama": _hashirama()
		"edohashirama": _edo()
		"mightgai": _gai()
		"minato": _minato()
		"xiye": _xiye()
		"emiya": _emiya()
		"izuna": _izuna()
		"shisui": _susanoo()
		"shisui_new": _phantom()
		"herta": _herta()
		"big_herta": _big_herta()
		"oberon": _oberon()
		"caster": _caster()
	if actor.energy>=actor.max_energy or actor.burning or (actor.berserker and actor.took_damage_this_round):
		charge = 0.0
	elif advanced and not hero.is_empty() and not actor.night_curtain_active:
		_plan_charge()

# 末日比较下一次聚气后的确定伤害与当前行动，优先考虑能改变击杀回合的招式。
func _plan_charge() -> void:
	var energy := mini(actor.max_energy,actor.energy+1+actor.charge_bonus+actor.clone_count)
	if not safe or focus.untargetable_turns or focus.paralyze_turns>1 or own_due>=actor.hp:
		return
	if hero=="mightgai" and actor.gate_count<8:
		return
	for skill in skills:
		if skill.energy_cost<=actor.energy or skill.energy_cost>energy or skill.ftg_cost>actor.ftg_marks or skill.bell_cost>actor.bell_count or skill.phantom_cost>actor.phantom_count:
			continue
		if skill.min_range>reach[focus] or skill.max_range<reach[focus] or skill.effects.is_empty() or skill.effects[0].target!=T.ENEMY_SINGLE:
			continue
		if skill.rule_name()=="投影" or (team and skill.rule_name() in ["麒麟","螺旋手里剑"]):
			continue
		var hit := damage(skill,focus)
		if hit>=focus.hp and not focus.immortal_medal and not focus.niepan_active:
			charge = maxf(charge,4.4)
		elif not guarded and hit>=2.0 and (not team or focus.hp>3):
			charge = maxf(charge,2.25)

# 场上身份取自当前模板，夺舍、尖塔强化和临时改名后仍有效。
func _counter(t: PlayerState) -> void:
	# 单挑时没有选敌收益，威胁再高也不能让一记普攻压过蓄力或自保。
	if advanced and enemies.size()==1:
		priority[t] = .15 if t!=lethal else .8
		return
	var value := 0.0
	if t.invincible_turns or t.nine_tails_invincible:
		value -= 2.0
	if t.force_win_next_round:
		value += 1.5
	if not t.paralyze_turns and not t.knockdown_turns:
		match identity[t]:
			"xiye":
				if t.hp>=t.get_max_hp(): value += 1.4 # 先打掉满血翻倍
			"mightgai":
				if t.gate_count>=6 and not t.burning: value += 1.6
			"izuna":
				if t.glory_charge>=PlayerState.GLORY_REQUIRED-1: value += 1.2
			"minato":
				if t.energy>=4 or t.player_id in actor.ftg_marked_by: value += 1.2
			"emiya":
				if t.binding_field_turns or t.energy>=2: value += 1.0
			"shisui_new":
				if t.phantom_count>=2: value += 1.1
			"shisui":
				if t.has_kotoamatsukami_skill or t.energy>=3: value += 1.0
			"edohashirama":
				if t.stomp_active and t.hp>2: value -= 1.6
			"hashirama":
				if t.bell_count and not t.counter_stance: value += .6
			"herta","big_herta":
				if t.player_id in actor.jiedu_by or t.energy>=3: value += .8
			"caster":
				if team and t.energy>=2: value += 1.5
			"oberon":
				if t.damage_double_next or t.energy>=4: value += 1.2
			"sasuke","sasuke2","naruto_fy":
				if t.energy>=2 and not actor.bati_active: value += .6
			"sakura","sakura_fy","naruto":
				if t.energy>=2 and t.hp<=3: value += .6
	if tower:
		match CharacterRegistry.tower_id(t.character):
			"医疗兵","术师": value += 1.75
			"克罗狄亚","异种": value += 1.0 if t.hp<=3 else -.4
			"司马懿（狂）": value += t.fury_marks*.4
			"宙斯（幻象）","宙斯（幻象·二阶段）": value += 1.5 if t.hp<=25 else .4
	if advanced:
		if t==lethal: value += 3.5
		if t.stomp_active or t.counter_stance or t.uchiha_stance:
			value -= 1.0
		if t.immortal_medal or t.niepan_active or t.takeover_active:
			value -= .6
	priority[t] += value

# 只为有用的后续动作攒气。保命、击杀和打断仍可超过该分值。
func _save(cost: int, value: float) -> void:
	if actor.energy<cost and cost<=actor.max_energy and safe:
		charge = maxf(charge,value)

# 敌方威胁会提高攻击评分，但不能因此每次都把连招费用花在普攻上。
# 只限制缺气时的普攻，保留直接击倒、拆一次性防御和其他合法出招。
func reserve_basic(target: PlayerState, damage: float) -> bool:
	if damage>=target.hp or damage<=0 or actor.skill_disabled_turns or actor.burning or own_due>=actor.hp:
		return false
	if actor.energy>=actor.max_energy:
		return false
	if team and enemies.size()==1 and living.size()>2 and hero not in ["shisui","shisui_new"]:
		return false
	var next: String
	match hero:
		"shisui": next = "宇智波流·日晕舞"
		"shisui_new":
			# 第一层靠普攻获得；已有幻影时，攻击后留一气可闪避。
			if actor.phantom_count<3:
				return actor.phantom_count>0 and actor.energy==1
			next = "日影舞"
		"naruto","naruto_fy","minato": next = "螺旋丸"
		"sasuke": next = "千鸟"
		"sasuke2": next = "千鸟锐枪"
		"sakura": next = "铁锤"
		"sakura_fy": next = "怪力"
		"emiya": next = "伪·螺旋剑"
		"izuna": next = "火遁·豪火球"
		"mightgai":
			if actor.gate_count>=8: return false
			next = "昼虎" if actor.clone_count else "分身"
		"big_herta":
			# 已有解时普攻可以回气，多人局仍可先铺标记。
			if actor.energy==1 and (team or melee or actor.player_id in target.jiedu_by):
				return false
			next = "魔法"
		_: return false
	for s in skills:
		if s.energy_cost>actor.energy and s.energy_cost<=actor.max_energy and s.rule_name()==next:
			return s.min_range<=reach[target] and reach[target]<=s.max_range
	return false

func _naruto() -> void:
	# 分身加速聚气，螺旋丸延迟命中。能破分身或多段攻击的对手面前少铺防御。
	var multi := rival in ["shisui","shisui_new","big_herta"] or (rival=="xiye" and focus.energy>=4)
	if opening and not multi and not actor.clone_count:
		bias["影分身"] = 1.6 if team or melee else 1.0
	if multi or (advanced and actor.energy>=2 and own_due==0):
		bias["影分身"] = -2.0
	if last_move=="影分身" and own_due==0:
		bias["影分身"] = -5.0
	if guarded or not focus.delayed_damages.is_empty():
		bias["普攻"] = 1.0
	elif actor.clone_count or endgame or advanced:
		_save(2,2.4)
	if focus.invincible_turns==1 or (endgame and focus.hp<=3):
		bias["螺旋丸"] = 2.0

func _naruto_fy() -> void:
	if opening and melee and not actor.clone_count:
		bias["影分身"] = 1.5
	if last_move=="影分身" or rival=="shisui" or (endgame and safe):
		bias["影分身"] = -1.5
	if advanced and opening and not team and actor.energy==1 and not actor.clone_count and not guarded and rival not in ["shisui","shisui_new","xiye"]:
		bias["影分身"] = 2.5
	if not opening and own_due==0 and (last_move=="影分身" or rival in ["naruto","naruto_fy","caster"]):
		bias["影分身"] = -5.0
	if not guarded:
		_save(2,2.2)
	if (melee or team) and not endgame and enemies.size()>1 and risk>=2:
		_save(3,3.8)
	if focus.bati_active or focus.knockdown_turns or endgame:
		bias["螺旋丸"] = .8
	elif focus.force_win_next_round or rival in ["emiya","izuna"]:
		bias["螺旋手里剑"] = 1.4

func _sasuke() -> void:
	# 近身用千鸟抢节奏；远位、霸体、招架时用火球的延伤。
	if not (team and enemies.size()==1 and not guarded):
		_save(2,2.1 if opening or advanced else 1.8)
	if reach[focus]==2 or focus.bati_active or focus.counter_stance:
		_save(3,2.3)
		bias["豪火球之术"] = 1.0
	if not focus.paralyze_turns and (endgame or focus.energy>=2 or team):
		bias["千鸟"] = .6

func _sasuke_fy() -> void:
	var unlocked := KIRIN in actor.unlocked_skills
	_save(2,2.2)
	if melee and not endgame:
		_save(4 if unlocked else 3,5.0 if risk<3 else 3.0)
		if not unlocked: bias["火遁·豪龙火"] = 1.5
	if team or endgame or rival=="izuna" or (opening and not melee):
		bias["千鸟锐枪"] = .8
	if unlocked and not team and enemies.size()>1:
		bias["麒麟"] = 1.1

func _sakura() -> void:
	# 治疗只回一点，保留能熬过本轮延伤的那一次，避免连续空耗。
	if focus.shield<=1 and focus.shield!=-1 and not focus.clone_count:
		_save(3,2.4 if opening or guarded or tower else 1.85)
	if own_due>=actor.hp and own_due<actor.hp+1:
		bias["治疗"] = 6.0
	elif last_move=="治疗" or (safe and (endgame or team or advanced)) or (advanced and risk>actor.hp+1):
		bias["治疗"] = -5.0
	if (guarded and focus.shield<=0) or (rival=="xiye" and focus.hp>=focus.get_max_hp()):
		charge = 0
		bias["普攻"] = 1.1

func _sakura_fy() -> void:
	# 两伤足以清残血或拆一次性盾；对高血量和数值盾保留怪力。
	if focus.hp>2 and focus.shield in [0,1,2] and not focus.clone_count and not focus.immune_next_attack:
		_save(4,3.1 if opening or tower or focus.hp<=3 else 2.5)
	if last_move=="恢复" or (endgame and safe) or (team and focus.hp<=3) or (advanced and not own_due and risk>=actor.hp+2):
		bias["恢复"] = -5.0
	elif own_due>=actor.hp or (not safe and risk<actor.hp+2):
		bias["恢复"] = 3.0
	if (rival=="xiye" and focus.hp>=focus.get_max_hp()) or focus.shield==-1:
		charge = 0

func _hashirama() -> void:
	if opening or team or focus.force_win_next_round:
		bias["明神门"] = 2.0
	if focus.paralyze_turns:
		bias["木龙之术·豪"] = 2.0
		bias["砸钟"] = -2.0
		if advanced and actor.energy<2:
			_save(2,3.0)
	elif actor.bell_count and not focus.bati_active:
		bias["砸钟"] = 1.3 if endgame or advanced else .5
	if not actor.bell_count or focus.paralyze_turns:
		_save(2,2.0)
	if melee and risk<3 and not focus.paralyze_turns:
		_save(4,4.7)

func _edo() -> void:
	if not focus.paralyze_turns and not focus.bati_active:
		bias["明神门"] = 2.0
		if team or rival in ["shisui_new","minato"]: bias["仙法·树界降诞"] = 1.2
	if opening or not actor.stomp_active:
		bias["普攻"] = .35
	if focus.paralyze_turns:
		bias["木人之术"] = 1.7
		bias["木龙之术"] = 1.7
	if advanced and enemies.size()==1 and not focus.paralyze_turns and not focus.bati_active:
		bias["仙法·树界降诞"] = 2.5
	if melee and risk<3 and not endgame:
		_save(4,4.8)
	elif not actor.stomp_active and not guarded:
		_save(2,1.9)

func _gai() -> void:
	if actor.gate_count>=8 or actor.burning or actor.unlocked_skills.any(func(s): return s.rule_name()=="夕象"):
		bias["夕象"] = 2.0 + .25*actor.consecutive_rounds
		if not actor.clone_count and "夜凯" not in actor.limited_skills_used and focus.hp>5:
			bias["分身"] = 2.8
		return
	if actor.gate_count>=6 or not safe or (advanced and not endgame and actor.clone_count):
		charge = 6.0
	else:
		charge = 2.2
	if not actor.clone_count and (opening or melee or tower):
		bias["分身"] = 1.0
	if advanced and actor.gate_count==7 and not actor.clone_count and safe:
		bias["分身"] = 4.0
	if rival=="xiye" or endgame:
		bias["昼虎"] = 2.0

func _minato() -> void:
	if opening and actor.ftg_marks:
		bias["飞雷神"] = .6
	if actor.ftg_marks==0 and melee and "漂泊九尾" not in actor.limited_skills_used:
		_save(5,4.5)
	elif actor.player_id in focus.ftg_marked_by or endgame or advanced:
		_save(2,2.4)
	if advanced and not team and not endgame and actor.energy>0 and "漂泊九尾" not in actor.limited_skills_used:
		if actor.player_id in focus.ftg_marked_by or (actor.hp>=5 and rival not in ["hashirama","edohashirama","xiye","emiya"]):
			_save(5,4.6)
	if rival=="minato" and focus.player_id in actor.ftg_marked_by:
		charge = 0
		bias["飞雷神拔除"] = 4.0
	if team and not guarded:
		bias["螺旋丸"] = .75

func _xiye() -> void:
	var fresh := actor.hp>=actor.get_max_hp()
	if guarded or focus.invincible_turns or reach[focus]>1 or (not fresh and not advanced) or melee:
		_save(4,2.8)
	if advanced and (focus.counter_stance or focus.uchiha_stance or rival=="mightgai"):
		_save(4,4.0)
	if fresh and opening and not guarded and reach[focus]==1:
		bias["普攻"] = 1.4
	if focus.hp>=12 and (tower or not fresh):
		_save(6,6.0)
	if endgame or guarded or focus.counter_stance:
		bias["原理血戒·断头台"] = 1.6

func _emiya() -> void:
	_save(2,2.4)
	if opening and (melee or team) and risk<2:
		_save(3,4.4)
	if actor.binding_field_turns==0 and (actor.energy>=5 or not safe or melee):
		bias["无限剑制"] = 1.6
	if endgame or (rival=="xiye" and not guarded):
		bias["伪·螺旋剑"] = 1.5
	if actor.projected_skill:
		bias[actor.projected_skill.rule_name()] = .55

func _izuna() -> void:
	_save(2,2.2)
	if safe and not actor.glory_unlocked and not endgame and not (team and enemies.size()==1):
		var next_charge := actor.glory_charge+1+actor.clone_count+actor.charge_bonus
		if next_charge>=PlayerState.GLORY_REQUIRED or ((not advanced or melee) and actor.energy<2):
			charge = maxf(charge,4.0)
	if actor.hp<=actor.get_max_hp()*.5 or (advanced and lethal) or tower:
		bias["宇智波流"] = 2.4
	elif opening or focus.counter_stance or rival=="shisui_new" or advanced:
		bias["火遁·豪火球"] = .8

func _susanoo() -> void:
	_save(2,2.3)
	if not actor.susanoo_spiral_unlocked and opening and not guarded:
		bias["须佐能乎·斩"] = 1.0
	if actor.susanoo_spiral_unlocked and not actor.has_kotoamatsukami_skill and (melee or tower):
		bias["须佐能乎·螺旋"] = 1.5
	if guarded or rival=="shisui_new" or endgame:
		bias["宇智波流·日晕舞"] = .65
	# 单挑三段打不完时，攒四气中断接九十九。直接击倒、即将结算的致死延伤优先。
	if living.size()==2 and actor.energy in [2,3] and actor.max_energy>=4 and focus.hp>3 and own_due<actor.hp \
			and not actor.ftg_marked_by and skills.any(func(s): return s.rule_name()=="宇智波流·日晕舞"):
		charge = 9.0
	elif advanced and not endgame and focus.hp>3 and focus.hp<=6 and not guarded:
		_save(4,5.0)

func _phantom() -> void:
	if actor.phantom_count<3:
		bias["普攻"] = .8
	else:
		charge = 6.0 if actor.energy<3 and not endgame else 0.0
		bias["日影舞"] = 1.5 if guarded or team else .75
	for t in enemies:
		if t.clone_count or t.shield or t.immune_next_attack:
			priority[t] -= .55 if actor.phantom_count<3 else 0.0

func _herta() -> void:
	# 伤前至少半血，伤后严格低于半血才触发。幻术先缩短距离，随后判定砖石范围。
	var wave := 0.0
	for p in living:
		if p==actor or p.invincible_turns or p.nine_tails_invincible or seats.get_distance(actor.player_id,p.player_id)>1:
			continue
		if friendly(p):
			wave -= 5.0 if p.hp<=1 and not p.shield and not p.clone_count else 1.0
		else:
			wave += 1.4 if p.hp<=1 or p.hp==p.get_max_hp()*.5 else .8
	for t in enemies:
		var half := t.get_max_hp()*.5
		if t.hp>=half and t.hp-half<(1+actor.damage_bonus_basic)*(2 if actor.damage_double_next else 1):
			priority[t] += wave + (1.0 if reach[t]==2 else 0.0)
		elif opening and reach[t]==2 and not melee:
			priority[t] += .35
		if t.hp<=1 and (team or endgame):
			priority[t] += 1.0

func _big_herta() -> void:
	var marks := 0
	for t in enemies:
		if actor.player_id in t.jiedu_by:
			marks += 1
		elif opening or team:
			priority[t] += .5
	if marks and not endgame and (not advanced or enemies.size()>1 or guarded):
		_save(3,3.1 if melee or tower else 2.65)
	if actor.energy>=3 and (marks>=2 or guarded):
		bias["魔法"] = 1.0

func _oberon() -> void:
	if actor.night_curtain_active:
		if not actor.shield and (not safe or own_due>0 or (team and actor.hp<=4)):
			bias["仲夏夜之梦"] = 2.0
		return
	if actor.damage_double_next and (melee or tower or advanced) and not endgame and not guarded:
		if "于彼方点缀的梦之童话" not in actor.limited_skills_used:
			_save(5,3.0)
	if opening or focus.force_win_next_round or not safe:
		bias["于彼方点缀的梦之童话"] = 1.2

func _caster() -> void:
	if actor.sword_forge_unlocked and (team or melee):
		_save(3,2.35)
		bias["圣剑锻造"] = 1.0
	elif not actor.sword_forge_unlocked and actor.pilgrimage_count>=2:
		bias["普攻"] = .8
	if (opening and team) or tower:
		bias["Around Caliburn"] = .9
	if endgame and actor.damage_double_next:
		bias["普攻"] = 1.2
