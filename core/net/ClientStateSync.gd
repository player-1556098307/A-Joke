## 原生和网页共用公开快照还原。增量事件仅应用到原生 GameManager。
## 主机端状态由 RoundResolver 直接修改，不走此处
class_name ClientStateSync
extends RefCounted

## 先绑定状态更新，再绑定展示监听者。网页会话不调用此入口。
static func bind_native(client: NetworkGameClient) -> void:
	GameManager.end_session()
	GameManager._players.clear()
	client.full_state_received.connect(_restore_frame.bind(client))
	client.action_result.connect(apply_action_result)
	client.control_received.connect(_apply_control)
	client.phase_changed.connect(_apply_phase)

static func _restore_frame(players: Array, phase: int, round_no: int, client: NetworkGameClient) -> void:
	restore_native(players,client.frame,phase,round_no)

static func _apply_control(pid: int, mode: int, delegated: bool) -> void:
	var p := GameManager.get_player(pid)
	if p:
		p.control_mode = mode
		p.is_ai_controlled = delegated

static func _apply_phase(phase: int, data: Dictionary) -> void:
	if not data.has("players"):
		GameManager._current_phase = phase
		GameManager._current_round_number = data.get("round",GameManager._current_round_number)
	# ROUND_END 的完整帧先于本轮延迟扣血，先按服务器的顺序推进倒计时。
	if phase == BattleSession.GamePhase.ROUND_END:
		tick_delayed_damages()

## 将 ACTION_RESULT 数据包写入 GameManager 玩家状态
static func apply_action_result(data: Dictionary) -> void:
	match data.get("type", ""):
		"skill":
			_apply_skill_logs(data.get("logs", []))
		"eliminated":
			var p := GameManager.get_player(data.player_id)
			if p:
				p.is_alive = false
				GameManager._distance_system.remove_player(p.player_id)
		"tower_blessing_triggered":
			var p := GameManager.get_player(data.player_id)
			if p:
				if data.blessing_name == "免死金牌": p.immortal_medal = false
				if data.blessing_name == "涅槃": p.niepan_active = false
				GameManager.tower_blessing_triggered.emit(p.player_id,data.blessing_name)
		"charge":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.energy = data.get("energy", p.energy)
		"paralyze":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.paralyze_turns = data.get("turns", p.paralyze_turns)
		"knockdown":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.knockdown_turns = data.get("turns", p.knockdown_turns)
		"shield":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.shield = data.get("value", p.shield)
		"clone_destroyed":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p and p.clone_count > 0:
				p.clone_count -= 1
		"delayed_damage":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.hp = data.get("hp", p.hp)
				# 移除已触发的延迟伤害条目（trigger_in 经 tick 后 <= 0）
				var dmg: float = data.get("damage", 0.0)
				for i in range(p.delayed_damages.size()):
					var entry: Dictionary = p.delayed_damages[i]
					if entry.get("trigger_in", 1) <= 0 and entry.get("damage", 0) == dmg:
						p.delayed_damages.remove_at(i)
						break
		"bell_gained":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.bell_count = data.get("bell_count", p.bell_count)
		"counter_stance":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.counter_stance = true
		"counter_ended":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.counter_stance = false
		"counter_triggered":
			var target := GameManager.get_player(data.get("target_id", -1))
			if target:
				target.add_energy(1)
			var attacker := GameManager.get_player(data.get("attacker_id", -1))
			if attacker:
				attacker.hp = data.get("attacker_hp",maxf(0.0, attacker.hp - 1.0))
		"skill_disabled":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.skill_disabled_turns = data.get("turns", p.skill_disabled_turns)
		"invincible":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.invincible_turns = data.get("turns", p.invincible_turns)
		"burning":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.burning = true
		"berserker":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.berserker = true
		"gate_changed":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.gate_count = data.get("gate_count", p.gate_count)
		"eighth_gate":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.hp = min(p.character.max_hp, p.hp + 10.0)
				p.burning = true
				p.berserker = true
				if "八门遁甲" not in p.lost_skills:
					p.lost_skills.append("八门遁甲")
		"projected_skill_lost":
			var p := GameManager.get_player(data.player_id)
			if p:
				p.projected_skill = null
				p.projected_used_this_round = false
		"skill_lost":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				var sname: String = data.get("skill_name", "")
				if sname != "" and not p.lost_skills.has(sname):
					p.lost_skills.append(sname)
		"burn_damage":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.hp = data.get("hp", p.hp)
		"hp_payment":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.hp = data.get("hp", p.hp)
				p.energy = data.get("energy", p.energy)
		"ftg_marks_changed":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.ftg_marks = data.get("marks", p.ftg_marks)
		"ftg_mark_applied", "jiedu_applied":
			var target := GameManager.get_player(data.get("target_id", -1))
			if target:
				var aid: int = data.get("attacker_id", -1)
				var owners := target.jiedu_by if data.type == "jiedu_applied" else target.ftg_marked_by
				if aid >= 0 and not owners.has(aid):
					owners.append(aid)
		"ftg_swap":
			GameManager._distance_system.swap_seats(data.swapper_id,data.swapped_id)
			var swapped := GameManager.get_player(data.swapped_id)
			if swapped:
				swapped.ftg_marked_by.erase(data.swapper_id)
		"ftg_dodge":
			var attacker := GameManager.get_player(data.attacker_id)
			if attacker:
				attacker.ftg_marked_by.erase(data.player_id)
		"ftg_mark_removed":
			pass # 通知只含目标 ID。换位和闪避移除单个来源，主动拔除由 FTG_REMOVE 清空。
		"nine_tails_stage", "nine_tails_stage_changed":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.nine_tails_stage = data.get("stage", p.nine_tails_stage)
		"nine_tails_invincible_started":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.nine_tails_invincible = true
		"nine_tails_invincible_ended":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.nine_tails_invincible = false
		"nine_tails_attack":
			var hp_updates: Dictionary = data.get("hp_updates", {})
			for tid_str in hp_updates:
				var tid: int = int(tid_str)
				var tp := GameManager.get_player(tid)
				if tp:
					tp.hp = hp_updates[tid_str]
		"phantom_changed":
			var p := GameManager.get_player(data.get("player_id", -1))
			if p:
				p.phantom_count = data.get("count", p.phantom_count)
		"hiroari_used":
			pass  # UI-only signal, no state change needed
		"curtain":
			var p := GameManager.get_player(data.player_id)
			if p: p.night_curtain_active = true
		"dream_end_used":
			var caster := GameManager.get_player(data.caster_id)
			var target := GameManager.get_player(data.target_id)
			if caster: caster.night_curtain_active = false
			if target: target.damage_double_next = true
		"backtrack_performed":
			pass  # 回溯状态恢复由 FULL_STATE_SYNC 处理

static func _native_roster() -> Dictionary:
	var roster := {}
	for p in GameManager._players:
		roster[p.player_id] = p
	return roster

static func restore_native(players: Array, frame: Dictionary, phase: int, round_no: int) -> void:
	if GameManager._players.is_empty() or GameManager._distance_system == null:
		GameManager._distance_system = DistanceSystem.new()
	var roster := restore_roster(players,frame,_native_roster(),GameManager._distance_system)
	GameManager._players.assign(roster.values())
	GameManager._current_round_number = round_no
	GameManager._current_phase = phase

## 只在本会话内按 ID 和角色来源复用对象。名单按帧顺序重建，座次另行恢复。
static func restore_roster(players: Array, frame: Dictionary, previous: Dictionary, distances: DistanceSystem) -> Dictionary:
	var roster := {}
	for entry in players:
		var p: PlayerState = previous.get(entry.id)
		if p == null or p.character.source_path() != entry.char_id:
			p = PlayerState.new(entry.id,entry.name,load(entry.char_id) as CharacterData,entry.is_human)
		else:
			p.player_name = entry.name
			p.is_human = entry.is_human
		p.team_id = entry.team
		roster[entry.id] = p
	apply_full_sync(players,roster)
	var order: Array[int] = []
	if frame.has("seats"):
		order.assign(frame.seats)
	else:
		for p: PlayerState in roster.values():
			if p.is_alive:
				order.append(p.player_id)
	distances.setup(order)
	if frame.has("offsets"):
		distances._distance_offsets = frame.offsets.duplicate()
	var differences := frame_differences(players,frame,roster,distances)
	if not differences.is_empty():
		push_warning("[ClientStateSync] 完整帧恢复差异 " + ", ".join(differences))
	return roster

## 在回合末倒计时递减之前，按收到的公开字段核对。旧客户端和精简帧继续沿用协议 2。
static func frame_differences(players: Array, frame: Dictionary, roster: Dictionary, distances: DistanceSystem) -> PackedStringArray:
	var differences := PackedStringArray()
	if frame.has("seats") and frame.seats != distances._seat_order:
		differences.append("seats")
	if frame.has("offsets") and frame.offsets != distances._distance_offsets:
		differences.append("offsets")
	if players.size() != roster.size():
		differences.append("players")
	for entry in players:
		if not roster.has(entry.id):
			differences.append("player[%d]" % entry.id)
			continue
		var actual := NetworkProtocol.serialize_player_state(roster[entry.id])
		for key in actual:
			if entry.has(key) and entry[key] != actual[key]:
				differences.append("player[%d].%s" % [entry.id,key])
	return differences

## 只更新集合中已存在的成员。显式传入空字典代表一个空会话。
static func apply_full_sync(players: Array, session_players: Dictionary = _native_roster()) -> void:
	for ps_data in players:
		var gm: PlayerState = session_players.get(ps_data["id"])
		if gm == null:
			continue
		for key in NetworkProtocol.TRAITS:
			gm.set(key,ps_data.get(key,NetworkProtocol.TRAITS[key]))
		gm.control_mode = ps_data.get("control", 0)
		gm.is_ai_controlled = ps_data.get("delegated", false)
		gm.damage_double_next = ps_data.get("double", false)
		gm.sword_forge_unlocked = ps_data.get("forge_unlocked", false)
		gm.pilgrimage_count = ps_data.get("pilgrimage", 0)
		gm.glory_charge = ps_data.get("glory_charge", PlayerState.GLORY_REQUIRED if ps_data.get("glory_unlocked",false) else 0)
		gm.night_curtain_active = ps_data.get("night", false)
		gm.untargetable_turns = ps_data.get("untargetable", 0)
		gm.max_hp_bonus = ps_data.get("max_hp", gm.character.max_hp) - gm.character.max_hp
		gm.hp              = ps_data["hp"]
		gm.energy          = ps_data["energy"]
		gm.shield          = ps_data["shield"]
		gm.paralyze_turns  = ps_data["paralyze"]
		gm.knockdown_turns = ps_data.get("knockdown", 0)
		gm.clone_count     = ps_data["clone"]
		gm.is_alive        = ps_data["alive"]
		# 倒计时会原地修改条目，不能与接收帧共享嵌套字典。
		gm.delayed_damages.assign(ps_data.get("delayed_dmg", []).duplicate(true))
		gm.bell_count      = ps_data.get("bell_count", 0)
		gm.counter_stance  = ps_data.get("counter_stance", false)
		gm.skill_disabled_turns = ps_data.get("skill_disabled", 0)
		gm.limited_skills_used.assign(ps_data.get("limited_used", []))
		gm.gate_count = ps_data.get("gate_count", 0)
		gm.invincible_turns = ps_data.get("invincible_turns", 0)
		gm.burning = ps_data.get("burning", false)
		gm.berserker = ps_data.get("berserker", false)
		gm.consecutive_rounds = ps_data.get("consecutive_rounds", 0)
		gm.lost_skills.assign(ps_data.get("lost_skills", []))
		gm.ftg_marks = ps_data.get("ftg_marks", 0)
		gm.ftg_marked_by.assign(ps_data.get("ftg_marked_by", []))
		gm.jiedu_by.assign(ps_data.get("jiedu_by", []))
		gm.nine_tails_stage = ps_data.get("nine_tails_stage", 0)
		gm.nine_tails_invincible = ps_data.get("nine_tails_invincible", false)
		gm.max_energy = ps_data.get("max_energy", 999)
		gm.stomp_active = ps_data.get("stomp_active", 0)
		gm.force_win_next_round = ps_data.get("force_win_next_round", 0) > 0
		gm.phantom_count = ps_data.get("phantom_count", 0)
		# 卫宫：投影/结界字段
		var proj_path: String = ps_data.get("projected_skill_path", "")
		gm.projected_skill = load(proj_path) as SkillData if proj_path != "" else null
		gm.projected_used_this_round = ps_data.get("projected_used_this_round", 0) > 0
		gm.binding_field_turns = ps_data.get("binding_field_turns", 0)
		gm.binding_field_targets.assign(ps_data.get("binding_field_targets", []))
		gm.binding_field_force_win = ps_data.get("binding_field_force_win", 0) > 0
		gm.binding_field_skills.clear()
		for bf_path in ps_data.get("binding_field_skills_path", []):
			var bf_res := load(bf_path) as SkillData
			if bf_res:
				gm.binding_field_skills.append(bf_res)
		gm.unlocked_skills.clear()
		for path in ps_data.get("unlocked_skills", []):
			var skill_res := load(path) as SkillData
			if skill_res and not gm.unlocked_skills.has(skill_res):
				gm.unlocked_skills.append(skill_res)

## 每个 ROUND_END 阶段递减所有存活玩家的延迟伤害倒计时
## 使客户端徽章显示的剩余回合数与服务器保持同步
static func tick_delayed_damages() -> void:
	for player in GameManager._players:
		if not player.is_alive:
			continue
		for entry in player.delayed_damages:
			entry["trigger_in"] -= 1

## 将技能日志数组逐条写入 GameManager 玩家状态
static func _apply_skill_logs(logs: Array) -> void:
	for entry in logs:
		var target := GameManager.get_player(entry["target_id"])
		if target == null:
			continue
		var res: Dictionary = entry.get("result", {})
		match entry.get("effect_type", -1):
			SkillEffect.EffectType.DAMAGE, SkillEffect.EffectType.FTG_MARK:
				if entry["effect_type"] == SkillEffect.EffectType.FTG_MARK:
					var aid: int = entry.get("attacker_id", -1)
					if aid >= 0 and not target.ftg_marked_by.has(aid):
						target.ftg_marked_by.append(aid)
				if res.get("clone_destroyed", false) and target.clone_count > 0:
					target.clone_count -= 1
				# 防反的气和反击伤害已由主机单独广播 counter_triggered。
				target.shield = res.get("remaining_shield", target.shield)
				target.hp = res.get("remaining_hp", target.hp)
				if res.get("damage_dealt", 0) > 0:
					target.took_damage_this_round = true
			SkillEffect.EffectType.TRUE_DAMAGE, SkillEffect.EffectType.PIERCE_DAMAGE, SkillEffect.EffectType.PERCENT_DAMAGE, SkillEffect.EffectType.DEATH_SENTENCE:
				target.shield = res.get("remaining_shield", target.shield)
				if res.get("clone_destroyed",false) and target.clone_count > 0:
					target.clone_count -= 1
				target.hp = res.get("remaining_hp", target.hp)
				if res.get("damage_dealt", 0) > 0:
					target.took_damage_this_round = true
			SkillEffect.EffectType.SHIELD:
				if res.has("total_shield"):
					target.shield = res.total_shield
				elif res.has("shield_value"):
					target.shield = res.shield_value
				else:
					target.shield += int(res.get("shield_gained",0))
				if res.get("damage_double_next",false):
					target.damage_double_next = true
			SkillEffect.EffectType.CLONE_SHIELD:
				target.clone_count = res.get("clone_count", target.clone_count + 1)
			SkillEffect.EffectType.PARALYZE:
				target.paralyze_turns = res.get("turns", target.paralyze_turns)
			SkillEffect.EffectType.KNOCKDOWN:
				target.knockdown_turns = res.get("knockdown_turns", target.knockdown_turns)
			SkillEffect.EffectType.HEAL:
				target.hp = res.get("remaining_hp", target.hp)
			SkillEffect.EffectType.DELAYED_DAMAGE:
				target.delayed_damages.append({
					"damage":      res.get("damage", 0),
					"trigger_in":  res.get("delay", 1),
					"attacker_id": entry.get("attacker_id", -1)
				})
			SkillEffect.EffectType.CHANGE_DISTANCE:
				if GameManager._distance_system:
					GameManager._distance_system.modify_distance(
						entry.get("attacker_id", -1),
						entry["target_id"],
						res.get("delta", 0)
					)
			SkillEffect.EffectType.UNLOCK_SKILL:
				var actor := GameManager.get_player(entry["target_id"])
				if actor:
					var path: String = res.get("skill_path", "")
					if path != "":
						var skill_res := load(path) as SkillData
						if skill_res and not actor.unlocked_skills.has(skill_res):
							actor.unlocked_skills.append(skill_res)
			SkillEffect.EffectType.DISABLE_SKILL:
				target.skill_disabled_turns = res.get("disabled_turns", target.skill_disabled_turns)
			SkillEffect.EffectType.COUNTER_STANCE:
				target.counter_stance = true
			SkillEffect.EffectType.LOSE_SKILL:
				var lname: String = res.get("lost_skill", "")
				if lname != "" and not target.lost_skills.has(lname):
					target.lost_skills.append(lname)
			SkillEffect.EffectType.FTG_CHARGE:
				pass  # ftg_marks updated via separate signal
			SkillEffect.EffectType.FTG_REMOVE:
				target.ftg_marked_by.clear()
			SkillEffect.EffectType.NINE_TAILS:
				pass  # handled via nine_tails signals
