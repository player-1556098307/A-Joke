class_name NetworkProtocol
extends RefCounted

const PROTOCOL_VERSION := 2
const PORT := 7778
const SEAT_BUSY := "座位仍在连接中，请稍后重试。"
const RESUME_TIMEOUT := "服务器未能及时恢复对局，请稍后重试。"
const CHEERS := ["精彩！","加油！","好险！","漂亮的反击！"]

# ── 服务器 → 客户端 OpCode ────────────────────────────────────
enum SrvOp {
	PHASE_ENTER          = 10,  # 进入新阶段，附带阶段数据
	GESTURES_REVEALED    = 11,  # 所有手势揭示（RESOLVING阶段）
	ACTION_RESULT        = 12,  # 技能/充能结果
	FULL_STATE_SYNC      = 13,  # 完整状态快照（断线重连用）
	DECISION = 15,
	CONTROL = 16,
	ODD_EVEN = 17,
	GESTURE_DECIDED      = 14,  # 某玩家已决定手势
	PLAYER_DISCONNECTED  = 21,  # 某玩家断线，AI接管
	PLAYER_RECONNECTED   = 22,  # 某玩家重连
	HIGH_LATENCY         = 23,  # 某玩家高延迟警告
	PONG                 = 30,  # 响应Ping
	GAME_OVER_RESULT     = 40,
	CHAT_MESSAGE         = 41,
	STATE_HASH           = 50,  # 回合结束状态哈希，用于去同步检测
	END_PHASE_BELL       = 51,  # END_PHASE钟决策请求
	END_PHASE_RESULT     = 52,  # END_PHASE钟决策结果
	FTG_INTERCEPT        = 53,  # 飞雷神拦截决策请求
	FTG_COUNTER_CONFIRM  = 54,  # 闪避后螺旋丸反击二次确认请求
	PROJECT_SKILL_REQUIRED = 55,  # 投影决策请求（准备阶段，人类玩家弹窗）
	PHANTOM_DODGE_REQUIRED = 56,  # 幻影闪避决策请求（新止水受击弹窗）
	BACKTRACK_REQUIRED   = 57,  # 别天神回溯决策请求（新止水准备阶段弹窗）
	HIROARI_REQUIRED     = 58,  # 日影舞目标选择请求（新止水行动阶段弹窗）
	DREAM_END_REQUIRED   = 59,  # 梦之终结目标选择请求（奥伯龙结束阶段弹窗）
	LAKE_BLESSING_REQUIRED = 60,  # 湖之加护目标选择请求（卡斯特结束阶段弹窗）
	SWORD_FORGE_REQUIRED = 61,  # 圣剑锻造技能+目标选择请求（卡斯特弹窗）
	TOWER_FLOOR_START    = 62,  # 塔模式：开始新楼层 {floor, enemy_name, seed, enemy_buffs}
	TOWER_FLOOR_CLEARED  = 66,  # 塔模式：层胜利（触发客户端退场对话）{floor}
	TOWER_REWARD_OFFER   = 63,  # 塔模式：向指定真人发祝福三选一 {player_index, char_name, choices}
	TOWER_REWARD_PICKED  = 64,  # 塔模式：某成员祝福已定（含AI自动选）{player_index, buff}
	TOWER_RUN_ENDED      = 65,  # 塔模式：整局结束 {victory, floor}
	TOWER_RUN_SYNC       = 67,  # 塔模式：断线重连的塔元状态快照 {floor, seed, enemy_name, buffs_per_player}
}

# ── 客户端 → 服务器 OpCode ────────────────────────────────────
enum CliOp {
	SUBMIT_GESTURE  = 1,   # {gesture: int}
	SUBMIT_ACTION   = 2,   # {action: int, skill_index: int, target_id: int}
	RECONNECT_REQ   = 3,   # {room_id: String, token: String}
	PING            = 10,  # {ts: float}
	SPECTATE_JOIN   = 20,  # {}
	BELL_DECISION   = 30,  # {player_id: int, use_bell: bool}
	REWARD_PICK     = 40,  # {player_index: int, buff: Dictionary} 塔模式祝福选择
}

# 序列化：Dictionary → PackedByteArray（JSON）
static func encode(op: int, payload: Dictionary) -> PackedByteArray:
	var msg = {"v": PROTOCOL_VERSION, "op": op, "d": payload}
	return JSON.stringify(msg).to_utf8_buffer()

# 反序列化：PackedByteArray → {op, payload}
static func decode(data: PackedByteArray) -> Dictionary:
	var text = data.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	if not parsed is Dictionary or not parsed.has("op"):
		return {}
	var v: int = parsed.get("v", 0)
	if v != PROTOCOL_VERSION:
		return {}
	return {"op": int(parsed["op"]), "d": parsed.get("d", {})}

# 协议 2 的回合结束摘要。仅排序临时字符串，不改变玩家或座位顺序。
static func compute_state_hash(players: Array[PlayerState]) -> int:
	var parts: Array[String] = []
	for p in players:
		parts.append("%d:%.1f:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%s:%d:%d:%d:%d" % [
			p.player_id, p.hp, p.energy, p.shield,
			p.clone_count, p.paralyze_turns, p.knockdown_turns, p.bell_count,
			1 if p.counter_stance else 0, p.skill_disabled_turns,
			p.gate_count, p.invincible_turns,
			1 if p.burning else 0, 1 if p.berserker else 0,
			p.ftg_marks, p.nine_tails_stage,
			p.max_energy, p.stomp_active,
			p.projected_skill.resource_path if p.projected_skill != null else "",
			1 if p.projected_used_this_round else 0,
			p.binding_field_turns,
			p.binding_field_targets.size() + p.binding_field_skills.size(),
			p.phantom_count,
		])
	parts.sort()
	return hash(",".join(PackedStringArray(parts)))

# 快照与接收端共用公开特性表，精简帧缺失的特性恢复为新玩家的初值。
const TRAITS := {
	"uchiha_stance":false, "glory_used_this_round":false,
	"takeover_active":false, "kotoamatsukami_used":false, "has_kotoamatsukami_skill":false,
	"susanoo_spiral_unlocked":false, "can_crit_next":false, "crit_checked_this_round":false,
	"dealt_damage_this_round":false, "took_damage_this_round":false,
	"immune_next_attack":false, "blade_stage":0, "fury_marks":0, "action_points":0,
	"is_zeus":false, "is_zeus_phase2":false, "is_zeus_boss":false, "zeus_judgement_used":false,
	"damage_bonus_basic":0.0, "charge_bonus":0, "damage_reduction":0.0, "regen_per_round":0.0,
	"lifesteal_per_hit":0.0, "immortal_medal":false, "pojun_active":false, "bati_active":false, "niepan_active":false
}

# 将 PlayerState 序列化为可网络传输的 Dictionary
static func serialize_player_state(p: PlayerState) -> Dictionary:
	var payload := {
		"id":             p.player_id,
		"name":           p.player_name,
		"team":           p.team_id,
		"hp":             p.hp,
		"energy":         p.energy,
		"shield":         p.shield,
		"paralyze":       p.paralyze_turns,
		"knockdown":      p.knockdown_turns,
		"clone":          p.clone_count,
		"alive":          p.is_alive,
		"char_id":        p.character.source_path(),
		"delayed_dmg":    p.delayed_damages,
		"is_human":       p.is_human,
		"control": p.control_mode,
		"delegated": p.is_ai_controlled,
		"untargetable": p.untargetable_turns,
		"double": p.damage_double_next,
		"pilgrimage": p.pilgrimage_count,
		"forge_unlocked": p.sword_forge_unlocked,
		"glory_charge": p.glory_charge,
		"glory_unlocked": p.glory_unlocked,
		"night": p.night_curtain_active,
		"max_hp": p.get_max_hp(),
		"unlocked_skills": p.unlocked_skills.map(func(s: SkillData): return s.resource_path),
		"bell_count":      p.bell_count,
		"counter_stance":  p.counter_stance,
		"skill_disabled":  p.skill_disabled_turns,
		"limited_used":    p.limited_skills_used,
		"gate_count":      p.gate_count,
		"invincible_turns": p.invincible_turns,
		"burning":         p.burning,
		"berserker":       p.berserker,
		"consecutive_rounds": p.consecutive_rounds,
		"lost_skills":     p.lost_skills,
		"ftg_marks":      p.ftg_marks,
		"ftg_marked_by":   p.ftg_marked_by,
		"jiedu_by":        p.jiedu_by,
		"nine_tails_stage": p.nine_tails_stage,
		"nine_tails_invincible": p.nine_tails_invincible,
		"max_energy":       p.max_energy,
		"stomp_active":     p.stomp_active,
		"phantom_count":    p.phantom_count,
		"force_win_next_round": 1 if p.force_win_next_round else 0,
		"projected_skill_path": p.projected_skill.resource_path if p.projected_skill != null else "",
		"projected_used_this_round": 1 if p.projected_used_this_round else 0,
		"binding_field_turns": p.binding_field_turns,
		"binding_field_targets": p.binding_field_targets,
		"binding_field_force_win": 1 if p.binding_field_force_win else 0,
		"binding_field_skills_path": p.binding_field_skills.map(func(s: SkillData): return s.resource_path),
	}
	for key in TRAITS:
		payload[key] = p.get(key)
	return payload
