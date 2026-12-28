## 只读已结算的战斗事件。同一帧里同一人的招名、命中、追击只选一句。
extends RefCounted

signal requested(player_id: int, actor: String, cue: String)

const OPENERS := {
	"naruto": {"cue":"vs_sasuke","ally":false,"others":["sasuke"]},
	"sasuke": {"cue":"vs_naruto","ally":false,"others":["naruto"]},
	"naruto_fy": {"cue":"ally_sasuke","ally":true,"others":["sasuke2"]},
	"sasuke2": {"cue":"vs_naruto","ally":false,"others":["naruto_fy"]},
	"sakura": {"cue":"ally_naruto","ally":true,"others":["naruto"]},
	"sakura_fy": {"cue":"ally_naruto","ally":true,"others":["naruto_fy"]},
	"minato": {"cue":"son","ally":true,"others":["naruto","naruto_fy"]},
}
const MOVES := {
	"naruto": {"螺旋丸":"rasengan","影分身":"shadow_clone"},
	"naruto_fy": {"螺旋手里剑":"rasenshuriken","螺旋丸":"rasengan","影分身":"shadow_clone"},
	"sasuke": {"千鸟":"chidori","豪火球之术":"fireball"},
	"sasuke2": {"麒麟":"kirin","千鸟锐枪":"chidori_spear","火遁·豪龙火":"dragon_fire"},
	"sakura": {"铁锤":"hammer"},
	"sakura_fy": {"怪力":"power_punch"},
	"hashirama": {"明神门":"gate","砸钟":"bell","仙法·木龙覆花海":"bloom"},
	"edohashirama": {"仙法·真数千手":"thousand","木龙之术":"dragon_sweep","仙法·花树界降临":"flowers",
			"木人之术":"golem","仙法·树界降诞":"forest"},
	"mightgai": {"夜凯":"night","双龙戏珠":"twin","昼虎":"tiger","夕象":"elephant"},
	"minato": {"螺旋丸":"sphere"},
	"izuna": {"火遁·豪火球":"fire"},
	"shisui": {"须佐能乎·斩":"slash","须佐能乎·螺旋":"spiral","须佐能乎·九十九":"volley",
			"日晕舞":"halo","宇智波流·日晕舞":"halo"},
	"emiya": {"伪·螺旋剑":"spiral"},
	"xiye": {"原理血戒·断头台":"guillotine","第七圣典·断罪死":"seventh"},
	"oberon": {"于彼方点缀的梦之童话":"tale"},
	"zeus": {"神罚":"cast"},
}

var _game: BattleSession
var _pending := {}
var _used := {}
var _bricks := {}

func reset() -> void:
	_pending.clear()
	_used.clear()
	_bricks.clear()

func bind(game: BattleSession) -> void:
	_game = game
	game.skill_applied.connect(hits)
	game.energy_gathered.connect(_gather)
	game.clone_destroyed.connect(offer.bind("naruto","decoy",3,true))
	game.counter_stance_triggered.connect(offer.bind("hashirama","parry").unbind(1))
	game.eighth_gate_opened.connect(offer.bind("mightgai","last_gate",5))
	game.ftg_swap_triggered.connect(offer.bind("minato","swap",4).unbind(2))
	game.ftg_dodge_triggered.connect(_dodge)
	game.ftg_mark_applied.connect(_mark)
	game.nine_tails_attack.connect(_fox)
	game.glory_takeover.connect(_glory)
	game.glory_unlocked_changed.connect(func(pid: int, unlocked: bool):
		if unlocked: offer(pid,"izuna","ready",3,true))
	game.uchiha_counter_triggered.connect(offer.bind("izuna","riposte").unbind(1))
	game.kotoamatsukami_takeover.connect(offer.bind("shisui","takeover",7).unbind(1))
	game.takeover_reverted.connect(offer.bind("shisui","return",7))
	game.backtrack_performed.connect(offer.bind("shisui_new","rewind",6).unbind(1))
	game.phantom_dodge_triggered.connect(offer.bind("shisui_new","dodge",4).unbind(1))
	game.phantom_changed.connect(func(pid: int, count: int):
		if count == 3: offer(pid,"shisui_new","shadows",3,true))
	game.hiroari_used.connect(func(pid: int, targets: Array):
		if not targets.is_empty(): offer(pid,"shisui_new","dance"))
	game.projected_skill_gained.connect(offer.bind("emiya","project",4,true).unbind(1))
	game.projected_skill_lost.connect(offer.bind("emiya","borrowed",5).unbind(1))
	game.binding_field_started.connect(offer.bind("emiya","blade_field",5).unbind(2))
	game.dream_end_used.connect(_dream)
	game.night_curtain_activated.connect(offer.bind("oberon","curtain"))
	game.immune_next_attack_triggered.connect(offer.bind("oberon","false_target"))
	game.sword_forge_unlocked_signal.connect(offer.bind("caster","forge_ready",6))
	game.sword_forge_used.connect(offer.bind("caster","forge",5).unbind(2))
	game.sword_forge_fallback.connect(offer.bind("caster","forge_gift",5).unbind(1))
	game.caliburn_used.connect(offer.bind("caster","caliburn",4).unbind(1))
	game.pilgrimage_shield_gained.connect(offer.bind("caster","pilgrim",2,true))
	game.lake_blessing_used.connect(func(pid: int, target: int):
		if pid != target: offer(pid,"caster","lake",2,true))
	game.herta_diamond_triggered.connect(_diamond)
	game.zeus_summon_destroyed.connect(func(_summon: int, damage: int, boss: int):
		if damage == 3: offer(boss,"zeus","backlash",4,true))

func _id(p: PlayerState) -> String:
	if not p: return ""
	if p.is_zeus_boss or p.is_zeus_phase2: return "zeus"
	return CharacterRegistry.id_for(p.character)

func offer(pid: int, actor: String, cue: String, rank := 3, once := false, suffix := "") -> void:
	if not _game.is_inside_tree() or requested.get_connections().is_empty(): return
	var p := _game.get_player(pid)
	if not p or (cue != "takeover" and _id(p) != actor): return
	var token := "%d/%s/%s/%s" % [pid,actor,cue,suffix]
	if once and _used.has(token): return
	if _pending.has(pid) and _pending[pid].rank >= rank: return
	# 等本帧的连击和退场都完成。延迟调用会早于 queue_free，可能送到已关闭的房间。
	var frame := _game.get_tree().process_frame
	if _pending.is_empty() and not frame.is_connected(_flush):
		frame.connect(_flush, CONNECT_ONE_SHOT)
	_pending[pid] = {"actor":actor,"cue":cue,"rank":rank,"token":token,"phase2":p.is_zeus_phase2}

func _flush() -> void:
	var batch := _pending
	_pending = {}
	_bricks.clear()
	if not is_instance_valid(_game) or not _game.is_inside_tree() or _game._current_phase == BattleSession.GamePhase.GAME_OVER: return
	for pid in batch:
		var row: Dictionary = batch[pid]
		var p := _game.get_player(pid)
		if not p or not p.is_alive or p.hp <= 0 or row.phase2 != p.is_zeus_phase2: continue
		_used[row.token] = true
		requested.emit(pid,row.actor,row.cue)

func _gather(pid: int, amount: int) -> void:
	var p := _game.get_player(pid)
	if p and p.clone_count > 0 and amount > 1 + p.charge_bonus:
		offer(pid,"naruto","clone_charge",2,true)

func _dodge(pid: int, _attacker: int) -> void:
	var p := _game.get_player(pid)
	if p and p.energy < 2: offer(pid,"minato","evade")

func _mark(target: int, pid: int) -> void:
	offer(pid,"minato","mark",3,true,str(target))

func _fox(pid: int, stage: int, _damage: float, targets: Array) -> void:
	if stage == 1: offer(pid,"minato","fox",4,true)
	if stage == 3 and not targets.is_empty(): offer(pid,"minato","fox_end",4)

func _glory(pid: int, target: int, _damage: float, _absorbed: float, _clone: bool) -> void:
	var victim := _game.get_player(target)
	var p := _game.get_player(pid)
	if p and _id(victim) in ["hashirama","edohashirama"] and (not p.team_id or p.team_id != victim.team_id):
		offer(pid,"izuna","senju",5,true)
	offer(pid,"izuna","seize")

func _dream(pid: int, target: int) -> void:
	var p := _game.get_player(pid)
	var friend := _game.get_player(target)
	if p and _id(friend) == "caster" and p.team_id and p.team_id == friend.team_id:
		offer(pid,"oberon","dream_caster",5,true)
	offer(pid,"oberon","wake")

func _diamond(pid: int, targets: Array) -> void:
	if targets.is_empty(): return
	_bricks[pid] = _bricks.get(pid,0) + 1
	if _bricks[pid] > 1: offer(pid,"herta","chain",6)
	else:
		offer(pid,"herta","brick",5,true)
		offer(pid,"herta","cast",4)

func hits(logs: Array) -> void:
	if logs.is_empty() or requested.get_connections().is_empty(): return
	var first: Dictionary = logs[0]
	var pid := int(first.get("attacker_id",-1))
	var p := _game.get_player(pid)
	var actor := _id(p)
	var skill: String = first.get("skill_name","")
	var launched := {}
	var has_extra_hit := false
	for hit in logs:
		var target := _game.get_player(hit.get("target_id",-1))
		var r: Dictionary = hit.get("result",{})
		if not target: continue
		if r.get("immune_next_attack",false) and r.get("damage_dealt",0) == 0:
			offer(target.player_id,"oberon","false_target")
		if actor.is_empty(): continue
		match actor:
			"naruto_fy":
				if skill == "螺旋手里剑" and target.hp > 0 and r.get("knockdown_turns",0) > 0 and not r.get("counter_immune",false) and (not p.team_id or p.team_id != target.team_id):
					launched[target.player_id] = true
			"sasuke":
				if skill == "千鸟" and target.hp > 0 and r.get("turns",0) > 0 and not r.get("counter_immune",false):
					offer(pid,actor,"paralyze",4,true)
			"sasuke2":
				if skill == "火遁·豪龙火" and r.get("skill_name") == "麒麟":
					offer(pid,actor,"kirin_ready",4,true)
			"sakura","sakura_fy":
				var healed := float(r.get("heal_amount",0))
				if target == p and healed > 0 and skill in ["治疗","恢复"]:
					if actor == "sakura" and p.hp-healed <= p.get_max_hp()*.25:
						offer(pid,actor,"heal_low",4,true)
					offer(pid,actor,"heal" if actor == "sakura" else "restore")
			"hashirama":
				if skill == "木龙之术·豪" and r.get("paralyze_bonus",0) > 0: offer(pid,actor,"dragon")
			"mightgai":
				if skill == "分身" and r.get("clone_count",0) == 1: offer(pid,actor,"double",3,true)
			"xiye":
				if r.get("instant_kill",false): offer(pid,actor,"sentence",4)
				if skill == "普攻" and r.get("damage_dealt",0) > 0:
					if r.get("crit",false) and not p.pojun_active: offer(pid,actor,"phase_crit",4,true)
					if _id(target) == "edohashirama" and RoundResolver.agent_bonus(p,target)>0:
						offer(pid,actor,"edo_agent",3,true)
			"oberon":
				if skill == "仲夏夜之梦" and r.get("shield_gained",0)>0: offer(pid,actor,"midsummer")
			"herta":
				if skill == "普攻" and r.get("damage_dealt",0)>0:
					if _id(target) == "big_herta" and (not p.team_id or p.team_id != target.team_id):
						offer(pid,actor,"big_target",3,true)
					if target.hp>0 and _game.get_distance(pid,target.player_id)==2:
						offer(pid,actor,"closer",2,true)
			"big_herta":
				if skill == "魔法" and r.get("damage_dealt",0)>0 and target.player_id != first.target_id:
					has_extra_hit = true
				if skill == "普攻" and r.get("damage_dealt",0)>0 and target.hp>0 and not target.jiedu_by.has(pid):
					if _id(target) == "herta" and (not p.team_id or p.team_id != target.team_id):
						offer(pid,actor,"little_target",4,true)
					offer(pid,actor,"read",3,true)
			"zeus":
				if r.get("hp_set_to",0)==1: offer(pid,actor,"judgement",5)
				if r.has("summon_id"): offer(pid,actor,"clodia" if p.is_zeus_phase2 else "mutant",4,true)
				if target == p and r.get("shield_gained",0)==1: offer(pid,actor,"aegis",2,true,str(p.is_zeus_phase2))
	if actor.is_empty() or skill in ["","普攻"]: return
	if launched.size()>=2: offer(pid,actor,"group_launch",4,true)
	if actor=="big_herta" and skill=="魔法":
		if has_extra_hit: offer(pid,actor,"all_answers",5)
		offer(pid,actor,"magic",4,true)
		offer(pid,actor,"cast",2)
		return
	var cue: String = MOVES.get(actor,{}).get(skill,"")
	if not cue.is_empty():
		offer(pid,actor,cue,4 if cue=="volley" else 2, cue=="gate" or (actor=="naruto_fy" and cue=="shadow_clone"))
	if actor != "zeus": offer(pid,actor,"cast",0)
