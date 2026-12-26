## 玩家状态快照 — 用于战斗回放，记录某一时刻玩家的关键状态
class_name PlayerStateSnapshot
extends RefCounted

var player_id: int            ## 玩家ID
var hp: float                   ## 当前生命值
var energy: int               ## 当前能量
var has_shield: bool          ## 是否有护盾
var paralyze_turns: int       ## 剩余麻痹回合数
var knockdown_turns: int = 0  ## 剩余击飞回合数
var is_alive: bool            ## 是否存活
var bell_count: int = 0       ## 钟数量
var counter_stance: bool = false  ## 防反状态
var skill_disabled_turns: int = 0 ## 失去技能回合数
## ── 迈特凯专属快照字段 ──
var gate_count: int = 0           ## 八门计数
var invincible_turns: int = 0    ## 无敌回合数
var burning: bool = false         ## 燃烧状态
var berserker: bool = false       ## 狂战士状态
var consecutive_rounds: int = 0   ## 连续回合数
var lost_skills: Array[String] = [] ## 已失去技能列表
## ── 波风水门专属快照字段 ──
var ftg_marks: int = 0              ## 飞雷神标记数量
var ftg_marked_by: Array[int] = [] ## 被哪些玩家标记
var nine_tails_stage: int = 0      ## 九尾阶段
var nine_tails_invincible: bool = false ## 九尾无敌
## ── 秽土柱间专属快照字段 ──
var max_energy: int = 999          ## 气上限
var stomp_active: int = 0          ## 跺脚激活回合数
var force_win_next_round: bool = false ## 下回合强制判胜
## ── 泉奈专属快照字段 ──
var glory_charge: int = 0
var glory_unlocked: bool:
	get: return glory_charge >= PlayerState.GLORY_REQUIRED
var untargetable_turns: int = 0    ## 无法选择剩余回合数

static func from_player(player: PlayerState) -> PlayerStateSnapshot:
	var ss := PlayerStateSnapshot.new()
	ss.player_id = player.player_id
	ss.hp = player.hp
	ss.energy = player.energy
	ss.has_shield = (player.shield != 0)
	ss.paralyze_turns = player.paralyze_turns
	ss.knockdown_turns = player.knockdown_turns
	ss.is_alive = player.is_alive
	ss.bell_count = player.bell_count
	ss.counter_stance = player.counter_stance
	ss.skill_disabled_turns = player.skill_disabled_turns
	ss.gate_count = player.gate_count
	ss.invincible_turns = player.invincible_turns
	ss.burning = player.burning
	ss.berserker = player.berserker
	ss.consecutive_rounds = player.consecutive_rounds
	ss.lost_skills = player.lost_skills.duplicate()
	ss.ftg_marks = player.ftg_marks
	ss.ftg_marked_by = player.ftg_marked_by.duplicate()
	ss.nine_tails_stage = player.nine_tails_stage
	ss.nine_tails_invincible = player.nine_tails_invincible
	ss.max_energy = player.max_energy
	ss.stomp_active = player.stomp_active
	ss.force_win_next_round = player.force_win_next_round
	ss.glory_charge = player.glory_charge
	ss.untargetable_turns = player.untargetable_turns
	return ss

static func from_dict(sd: Dictionary) -> PlayerStateSnapshot:
	var ss := PlayerStateSnapshot.new()
	ss.player_id = sd.get("player_id", 0)
	ss.hp = sd.get("hp", 0.0)
	ss.energy = sd.get("energy", 0)
	ss.has_shield = sd.get("has_shield", false)
	ss.paralyze_turns = sd.get("paralyze_turns", 0)
	ss.knockdown_turns = sd.get("knockdown_turns", 0)
	ss.is_alive = sd.get("is_alive", false)
	ss.bell_count = sd.get("bell_count", 0)
	ss.counter_stance = sd.get("counter_stance", false)
	ss.skill_disabled_turns = sd.get("skill_disabled_turns", 0)
	ss.gate_count = sd.get("gate_count", 0)
	ss.invincible_turns = sd.get("invincible_turns", 0)
	ss.burning = sd.get("burning", false)
	ss.berserker = sd.get("berserker", false)
	ss.consecutive_rounds = sd.get("consecutive_rounds", 0)
	ss.lost_skills.assign(sd.get("lost_skills", []))
	ss.ftg_marks = sd.get("ftg_marks", 0)
	ss.ftg_marked_by.assign(sd.get("ftg_marked_by", []))
	ss.nine_tails_stage = sd.get("nine_tails_stage", 0)
	ss.nine_tails_invincible = sd.get("nine_tails_invincible", false)
	ss.max_energy = sd.get("max_energy",999)
	ss.stomp_active = sd.get("stomp_active",0)
	ss.force_win_next_round = bool(sd.get("force_win_next_round",false))
	ss.glory_charge = sd.get("glory_charge", PlayerState.GLORY_REQUIRED if sd.get("glory_unlocked",false) else 0)
	ss.untargetable_turns = sd.get("untargetable_turns",0)
	return ss

## 序列化为字典（网络传输用）
func to_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"hp": hp,
		"energy": energy,
		"has_shield": has_shield,
		"paralyze_turns": paralyze_turns,
		"knockdown_turns": knockdown_turns,
		"is_alive": is_alive,
		"bell_count": bell_count,
		"counter_stance": counter_stance,
		"skill_disabled_turns": skill_disabled_turns,
		"gate_count": gate_count,
		"invincible_turns": invincible_turns,
		"burning": burning,
		"berserker": berserker,
		"consecutive_rounds": consecutive_rounds,
		"lost_skills": lost_skills,
		"ftg_marks": ftg_marks,
		"ftg_marked_by": ftg_marked_by,
		"nine_tails_stage": nine_tails_stage,
		"nine_tails_invincible": nine_tails_invincible,
		"max_energy": max_energy,
		"stomp_active": stomp_active,
		"force_win_next_round": 1 if force_win_next_round else 0,
		"glory_charge": glory_charge,
		"glory_unlocked": 1 if glory_unlocked else 0,
		"untargetable_turns": untargetable_turns,
	}
