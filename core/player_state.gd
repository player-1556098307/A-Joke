## 玩家运行时状态 — 存储单个玩家在一局游戏中的完整状态
## 包含生命值、能量、手势、行动决策以及所有跨回合持续的 buff/debuff
class_name PlayerState
extends RefCounted

## 猜拳手势枚举
enum Gesture { NONE, ROCK, SCISSORS, PAPER, SKIP }
## 行动类型枚举
enum ActionType { NONE, CHARGE, USE_SKILL }
enum ControlMode { MANUAL, GESTURES, ASSIST, AUTO }

var control_mode: ControlMode = ControlMode.MANUAL

var player_id: int                    ## 玩家唯一ID
var player_name: String               ## 玩家名称
var character: CharacterData          ## 使用的角色数据
var hp: float                          ## 当前生命值
var energy: int                       ## 当前能量值
var shield: int = 0                   ## 护盾值：-1=一次性全挡, 0=无护盾, >0=数值护盾
var paralyze_turns: int = 0           ## 剩余麻痹回合数（自动跳过出拳）
## 剩余击飞回合数（可正常猜拳获得回合，但行动阶段强制只能聚气）
var knockdown_turns: int = 0
## 记录本回合是否因击飞而强制聚气，不影响回合末递减。
var knockdown_consumed_this_round: bool = false
## 本回合是否新施加了击飞（施加回合不递减，下回合结束才递减）
var knockdown_applied_this_round: bool = false
var is_alive: bool                    ## 是否存活
var is_human: bool                    ## 是否人类玩家

## 团队 ID：0 = FFA（无队伍），1/2 = 团队编号
var team_id: int = 0
## 是否当前由 AI 托管（断线替补）
var is_ai_controlled: bool = false
## ── 持续状态字段（跨回合保留）─────────────────────────────────────────────────
## 延迟伤害队列 [{damage, trigger_in(剩余回合), attacker_id}]
var delayed_damages: Array[Dictionary] = []
## 影分身数量（每个抵挡一次伤害，同时增加充能收益）
var clone_count: int = 0
## 运行时动态解锁的技能（如麒麟），跨回合持续
var unlocked_skills: Array[SkillData] = []
## ── 千手柱间专属字段 ───────────────────────────────────────────────
## 钟（专属可叠加标记），造成伤害的回合结束阶段+1
var bell_count: int = 0
## 防反状态，触发一次或自己下次行动开始时解除
var counter_stance: bool = false
## 失去技能剩余回合数（禁锢并失去技能时设置）
var skill_disabled_turns: int = 0
## 已使用的限定技技能名列表（一局游戏只能用一次）
var limited_skills_used: Array[String] = []
## 本回合是否造成过伤害（回合结束重置，用于钟获取判定）
var dealt_damage_this_round: bool = false

## ── 迈特凯专属字段 ───────────────────────────────────────────────
## 八门计数（0-8），聚气时自动+1，到8触发特效后失去八门遁甲
var gate_count: int = 0
## 无敌回合数（本回合+下回合无敌，无视所有伤害和控制效果）
var invincible_turns: int = 0
## 燃烧状态（每回合结束失去1血，HP>1保护）
var burning: bool = false
## 狂战士特性（受伤回合结束额外失去1血，可致死）
var berserker: bool = false
## 连续赢得猜拳次数（用于夕象增伤）
var consecutive_rounds: int = 0
## 已永久失去的技能名列表（八门遁甲用完后移除）
var lost_skills: Array[String] = []
## 血付待定：使用技能时用血代替气的数量（临时字段，行动提交时设置）
var pending_hp_payment: float = 0.0
## 本回合是否受到过伤害（回合结束重置，用于狂战士判定）
var took_damage_this_round: bool = false

## ── 波风水门专属字段 ───────────────────────────────────────────────
## 飞雷神标记数量（自身拥有的标记资源，开局获得3个）
var ftg_marks: int = 0
## 被哪些玩家标记了飞雷神（player_id列表）
var ftg_marked_by: Array[int] = []
## 漂泊九尾阶段（0=未释放, 1=咆哮已释放, 2=大爪已释放, 3=尾兽玉已释放）
var nine_tails_stage: int = 0
var nine_tails_release_round := -1
## 九尾无敌状态（持续到尾兽玉释放后解除）
var nine_tails_invincible: bool = false

## ── 希耶尔专属字段 ───────────────────────────────────────────────
## 可暴击状态：触发相位滑剑"伤害致濒死"后置位，下一次造成伤害时50%概率暴击(x2)
var can_crit_next: bool = false
## 本回合是否触发过暴击猜拳（用于防重复，回合结束重置）
var crit_checked_this_round: bool = false

## ── 秽土柱间专属字段 ───────────────────────────────────────────────
## 气上限（仙人之力：6，其他角色默认999）
var max_energy: int = 999
## 跺脚激活回合数（普攻后设为2，每回合结束-1，>0时受击触发得气+判胜）
var stomp_active: int = 0
## 下回合强制判胜（跺脚受击触发，下回合猜拳直接判为唯一赢家）
var force_win_next_round: bool = false

## ── 卫宫（射手）专属字段 ─────────────────────────────────────────────
## 投影获得的技能副本（用一次后消失，null=无投影技能）
var projected_skill: SkillData = null
## 投影获得的技能是否已在本回合使用过（准备阶段每技能每回合一次）
var projected_used_this_round: bool = false
## 无限剑制结界剩余全局回合数（0=无结界）
var binding_field_turns: int = 0
## 结界锁定的玩家ID列表（释放瞬间距离1以内的敌人，动态范围不追踪）
var binding_field_targets: Array[int] = []
## 无限剑制的下次必赢是否还未消耗（同步给客户端）
var binding_field_force_win: bool = false
## 结界内敌人的主动技能（原耗气，可重复使用）
var binding_field_skills: Array[SkillData] = []

## ── 宇智波泉奈专属字段 ─────────────────────────────────────────────
## 荣耀已解锁标记（聚4个气自动解锁，使用后清空需重新聚气解锁）
var glory_unlocked: bool = false
## 无法选择剩余回合数（>0时其他玩家任何技能无法指定该玩家为目标）
var untargetable_turns: int = 0
## 荣耀是否已在本回合使用过（每回合至多一次，准备阶段结算）
var glory_used_this_round: bool = false
## 宇智波流招架状态（泉奈专属）：受击时伤害减半+进入无法选择+反击封技
var uchiha_stance: bool = false

## ── 宇智波止水专属字段 ─────────────────────────────────────────────
## 须佐能乎·螺旋是否已解锁（斩→螺旋→九十九技能链，永久解锁）
var susanoo_spiral_unlocked: bool = false
## 须佐能乎·九十九是否已解锁/获得过（别天神触发条件：获得过九十九即可）
var has_kotoamatsukami_skill: bool = false
## 别天神是否已使用（被动限定技，一局只能用一次）
var kotoamatsukami_used: bool = false
## 别天神夺舍前快照（用于夺舍体死亡后回退到夺舍前止水状态）
var pre_takeover_snapshot: Dictionary = {}
## 是否处于夺舍状态（true=当前是夺舍体）
var takeover_active: bool = false
## 别天神弹窗等待中标记（防止重复弹窗）
var koto_awaiting_confirm: bool = false
## 最近一次实际扣血的伤害来源玩家ID（-1=无，用于别天神击杀判定）
var last_hit_by_id: int = -1
## 回合末多种伤害依次结算，保留首次使生命归零的原因。
var fatal_damage_source := ""

## ── 新止水（宇智波止水·天劫）专属字段 ─────────────────────────────
## 幻影数量（0-3）：普攻命中后+1；每个幻影使普攻伤害+0.5；被攻击时可消耗1气+1幻影闪避
var phantom_count: int = 0
## 回溯快照（全体玩家）：在上一行动玩家回合开始前拍摄，别天神回溯时恢复
## 存储格式：{ "round": int, "winner_id": int, "states": {player_id: Dictionary} }
var backtrack_snapshot: Dictionary = {}

## ── 大黑塔专属字段 ───────────────────────────────────────────────
## 【解】标记：被大黑塔伤害过的玩家获得；效果=与标记者距离-1、受标记者伤害+1
## 按施法者区分：jiedu_by 记录标记来源大黑塔的player_id列表（类似飞雷神 ftg_marked_by）
## 同一玩家可被多个大黑塔分别标记，各自独立生效、互不通用；永久存在（无自然消失机制）
var jiedu_by: Array[int] = []

## ── 阿尔托莉雅·卡斯特专属字段 ─────────────────────────────────────
## 巡礼（被动）：累计消耗气的次数（消耗任意来源的气时+1，至多4次）
## 达到4次后获得【圣剑锻造】技能（升级），不再继续累积
var pilgrimage_count: int = 0
## 圣剑锻造是否已解锁（累计消耗4次气后为true，永久）
var sword_forge_unlocked: bool = false

## ── 奥伯龙专属字段 ───────────────────────────────────────────────
## 夜幕降临状态：持续到主动用梦之终结取消；效果=每次准备阶段+1气 + 本回合无法造成伤害
var night_curtain_active: bool = false
## 下次伤害x2标记（梦之终结施加）：选择任意玩家（含自己），其下次造成的伤害x2
## 所有伤害类型均生效（普攻/技能/燃烧/狂战士/延迟伤害等），触发后清除标记
var damage_double_next: bool = false
## 免疫下次攻击标记（终极技能赋予）：下次受到攻击时免疫该次伤害，触发后清除标记
var immune_next_attack: bool = false

## ── 慈悲尖塔敌人专属字段 ─────────────────────────────────────────
## 破败王者之刃阶段计数（0=第1次普攻，1=第2次，2=第3次；3+=技能耗尽等待悲痛刷新）
var blade_stage: int = 0
## 反馈怒标记数（司马懿，0-4）
var fury_marks: int = 0

## ── 宙斯Boss专属字段 ─────────────────────────────────────────
## 当前回合剩余行动权（神权：一阶段2点/二阶段3点）
var action_points: int = 0
## 神怒获气标记：宙斯专属被动，无法自己聚气，其他玩家聚气或造成伤害时宙斯+1气
var is_zeus: bool = false
## 宙斯二阶段标记（true=当前为二阶段宙斯）
var is_zeus_phase2: bool = false
## 宙斯Boss标记（true=一阶段或二阶段宙斯，用于阶段切换判定）
var is_zeus_boss: bool = false
## 神大罚是否已使用（限定技，一局一次）
var zeus_judgement_used: bool = false

## ── 慈悲尖塔玩家 buff 字段（层间奖励，每层注入）──────────────────
## 普通伤害固定增伤（锋刃之力 +1、锋芒 +2，含飞雷神）
var damage_bonus_basic: float = 0.0
## 每回合额外聚气（蓄锐：+1）
var charge_bonus: int = 0
## 固定减伤（坚壁：-0.5）
var damage_reduction: float = 0.0
## 每回合回血（回生：自己回合开始时+1）
var regen_per_round: float = 0.0
## 生命上限加成（生机/龙血：+N，注入时加到 max_hp 并同步补血）
var max_hp_bonus: float = 0.0
## 开局额外气量（起势/疾风：+N，注入时加到 energy）
var start_energy_bonus: int = 0
## 吸血（嗜血祝福：造成伤害时恢复 N 点生命值，不超过上限）
var lifesteal_per_hit: float = 0.0
## 免死金牌（一次性被动：免疫一次致命伤害，触发后标记消费）
var immortal_medal: bool = false
## 破军（普攻可暴击，50%概率双倍伤害）
var pojun_active: bool = false
## 霸体（免疫一切控制效果：麻痹/击飞/封技/无法选择）
var bati_active: bool = false
## 涅槃（一次性被动：死亡时以半血重生，触发后标记消费）
var niepan_active: bool = false

## 有效最大生命值 = 角色基础 + 慈悲尖塔 buff 加成（不污染共享 CharacterData 资源）
func get_max_hp() -> float:
	return character.max_hp + max_hp_bonus

## ── 回合临时数据（每回合开始时重置）───────────────────────────────────────────
var current_gesture: Gesture           ## 本回合出的手势
var pending_action: ActionType         ## 待执行的行动类型
var skill_target_id: int               ## 技能目标ID
var pending_skill_index: int           ## 待使用技能在技能列表中的索引

func _init(id: int, p_name: String, char_data: CharacterData, human: bool) -> void:
	player_id           = id
	player_name         = p_name
	character           = char_data
	hp                  = char_data.max_hp
	energy              = 0
	shield              = 0
	paralyze_turns      = 0
	knockdown_turns     = 0
	clone_count         = 0
	delayed_damages     = []
	unlocked_skills     = []
	is_alive            = true
	is_human            = human
	current_gesture     = Gesture.NONE
	pending_action      = ActionType.NONE
	pending_hp_payment = 0
	skill_target_id     = -1
	pending_skill_index = -1
	# 慈悲尖塔 buff 字段默认值（每层注入前为 0）
	damage_bonus_basic  = 0.0
	charge_bonus        = 0
	damage_reduction    = 0.0
	regen_per_round     = 0.0
	max_hp_bonus        = 0.0
	start_energy_bonus  = 0
	lifesteal_per_hit   = 0.0
	immortal_medal      = false
	pojun_active        = false
	bati_active         = false
	niepan_active       = false
	pending_skill_index = -1
	# 奥伯龙专属字段默认值
	night_curtain_active  = false
	damage_double_next    = false
	immune_next_attack    = false
	# 阿尔托莉雅·卡斯特专属字段默认值
	pilgrimage_count      = 0
	sword_forge_unlocked  = false
	if CharacterRegistry.id_for(char_data) == "edohashirama":
		max_energy = 6

## 原身只保存夺舍前的角色与战斗状态。当前控制权、限定技用量、夺舍已用标记不回退。
const TAKEOVER_FIELDS := [
	"character", "hp", "energy", "shield", "paralyze_turns", "knockdown_turns", "clone_count",
	"invincible_turns", "skill_disabled_turns", "counter_stance", "uchiha_stance",
	"untargetable_turns", "ftg_marks", "bell_count", "unlocked_skills", "lost_skills",
	"delayed_damages", "binding_field_turns", "binding_field_targets", "binding_field_skills",
	"projected_skill", "projected_used_this_round", "nine_tails_stage", "nine_tails_release_round",
	"nine_tails_invincible", "gate_count", "burning", "berserker", "consecutive_rounds",
	"stomp_active", "force_win_next_round", "max_energy", "can_crit_next", "glory_unlocked",
	"susanoo_spiral_unlocked", "has_kotoamatsukami_skill", "night_curtain_active",
	"damage_double_next", "immune_next_attack", "pilgrimage_count", "sword_forge_unlocked",
	"ftg_marked_by", "last_hit_by_id", "phantom_count", "binding_field_force_win", "glory_used_this_round",
	"blade_stage", "fury_marks", "action_points", "is_zeus", "is_zeus_phase2", "is_zeus_boss", "zeus_judgement_used",
]

## 回溯还原整回合的战斗字段。当前输入、网络控制权、阵营和票号不在其中。
const BACKTRACK_FIELDS := TAKEOVER_FIELDS + [
	"knockdown_consumed_this_round", "knockdown_applied_this_round", "is_alive", "limited_skills_used",
	"dealt_damage_this_round", "pending_hp_payment", "took_damage_this_round",
	"crit_checked_this_round", "kotoamatsukami_used",
	"takeover_active", "koto_awaiting_confirm", "jiedu_by",
	"damage_bonus_basic", "charge_bonus", "damage_reduction", "regen_per_round", "max_hp_bonus",
	"start_energy_bonus", "lifesteal_per_hit", "immortal_medal", "pojun_active", "bati_active",
	"niepan_active", "pre_takeover_snapshot", "fatal_damage_source",
]

func _capture_fields(fields: Array) -> Dictionary:
	var snapshot := {}
	for field in fields:
		snapshot[field] = get(field)
	# 嵌套容器与运行态隔离，角色和技能仍引用原资源。
	return snapshot.duplicate(true)

func _restore_fields(fields: Array, saved: Dictionary) -> void:
	var snapshot := saved.duplicate(true)
	for field in fields:
		if snapshot.has(field):
			set(field,snapshot[field])
			continue
		# 旧快照缺失的字段沿用当前值，以下字段有独立的空值约定。
		match field:
			"nine_tails_release_round": nine_tails_release_round = -1
			"unlocked_skills": unlocked_skills = []
			"limited_skills_used": limited_skills_used = []
			"delayed_damages": delayed_damages = []
			"binding_field_targets": binding_field_targets = []
			"binding_field_skills": binding_field_skills = []
			"ftg_marked_by": ftg_marked_by = []
			"jiedu_by": jiedu_by = []
			"pre_takeover_snapshot": pre_takeover_snapshot = {}
			"fatal_damage_source": fatal_damage_source = ""

func save_pre_takeover_snapshot() -> void:
	pre_takeover_snapshot = _capture_fields(TAKEOVER_FIELDS)

## 夺舍体只替换与原身快照对称的字段，控制方式、祝福和本局限定消耗继续归原席位。
func enter_takeover(victim: PlayerState) -> void:
	save_pre_takeover_snapshot()
	var body := PlayerState.new(player_id, player_name, victim.character, is_human)
	for skill in unlocked_skills:
		if skill.rule_name() in ["斩魂","回春"]:
			body.unlocked_skills.append(skill)
	_restore_fields(TAKEOVER_FIELDS, body._capture_fields(TAKEOVER_FIELDS))
	hp = maxf(1.0, ceilf(victim.get_max_hp() * 0.5))
	set_energy(victim.energy)
	kotoamatsukami_used = true
	takeover_active = true
	koto_awaiting_confirm = false
	reset_round_data()

func restore_pre_takeover_snapshot() -> void:
	if pre_takeover_snapshot.is_empty():
		return
	_restore_fields(TAKEOVER_FIELDS,pre_takeover_snapshot)
	takeover_active = false
	koto_awaiting_confirm = false
	pre_takeover_snapshot = {}

func capture_backtrack_snapshot() -> Dictionary:
	return _capture_fields(BACKTRACK_FIELDS)

func restore_from_backtrack_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	# 夺舍前的旧包缺少失去技能列表时保留现值，回溯则按空列表恢复。
	if not snap.has("lost_skills"):
		lost_skills = []
	_restore_fields(BACKTRACK_FIELDS,snap)

## 重置回合临时数据（每回合开始时调用），持续状态字段不在此重置
## 防反（counter_stance）为持续状态：进入后持续到自己的下个回合行动开始（_start_action_input）时清除
func chooses_actions() -> bool:
	return is_human and not is_ai_controlled and control_mode != ControlMode.AUTO

func reset_round_data() -> void:
	fatal_damage_source = ""
	current_gesture     = Gesture.NONE
	pending_action      = ActionType.NONE
	pending_hp_payment = 0
	skill_target_id     = -1
	pending_skill_index = -1
	dealt_damage_this_round = false
	took_damage_this_round = false
	# 暴击猜拳标记每回合重置（可暴击状态 can_crit_next 持续保留直到触发）
	crit_checked_this_round = false
	# 卫宫投影：每回合重置"投影技能已使用"标记（投影技能本身跨回合保留至用掉为止）
	projected_used_this_round = false
	# 泉奈荣耀：每回合重置"本回合已使用"标记
	glory_used_this_round = false
	# 击飞递减标记每回合重置
	knockdown_consumed_this_round = false
	knockdown_applied_this_round = false
	# 无法选择回合递减（与麻痹/无敌等状态一致，回合结束时递减）
	if untargetable_turns > 0:
		untargetable_turns -= 1

## 返回角色固有技能 + 运行时解锁技能的合并列表
## 过滤掉：1.被禁用的技能 2.已使用的限定技 3.招架（END_PHASE主动技能）4.被动技 5.已失去的技能
func get_all_skills() -> Array[SkillData]:
	var all: Array[SkillData] = []
	for skill in character.skills:
		if skill_disabled_turns > 0 and skill.rule_name() != "普攻":
			continue  # 失去技能时仅保留普攻
		if skill.is_limited and skill.skill_name in limited_skills_used:
			continue  # 限定技已使用过
		if skill.is_end_phase_only():
			continue  # 招架仅END_PHASE阶段触发
		if skill.is_passive:
			continue  # 被动技/锁定技不在操作阶段显示
		if skill.skill_name in lost_skills:
			continue  # 已永久失去的技能
		if skill.rule_name() == "宇智波的荣耀":
			continue  # 荣耀：仅准备阶段触发，不进入常规技能列表
		# 圣剑锻造：巡礼升级后才可用，未解锁时不显示
		if skill.rule_name() == "圣剑锻造" and not sword_forge_unlocked:
			continue
		all.append(skill)
	for skill in unlocked_skills:
		if skill_disabled_turns > 0:
			continue  # 失去技能时解锁技能也被禁用
		if skill.is_limited and skill.skill_name in limited_skills_used:
			continue
		if skill.is_end_phase_only():
			continue
		if skill.is_passive:
			continue
		if skill.skill_name in lost_skills:
			continue
		if skill.rule_name() == "宇智波的荣耀":
			continue  # 荣耀：仅准备阶段触发，不进入常规技能列表
		all.append(skill)
	# 飞雷神拔除：任何被飞雷神标记的玩家都可消耗行动权拔除标记
	# 波风水门自身不会标记自己，且水门的技能列表已含该技能（UI 过滤逻辑会跳过重复）
	if ftg_marked_by.size() > 0 and not _has_skill(all, "飞雷神拔除"):
		var ftg_remove: SkillData = load("res://resources/characters/skills/飞雷神拔除.tres")
		if ftg_remove != null:
			all.append(ftg_remove)
	# 卫宫·投影技能：投影获得的技能副本（用一次后消失），追加到技能列表末尾
	if projected_skill != null and projected_skill.can_be_copied() and not _has_skill(all, projected_skill.skill_name):
		all.append(projected_skill)
	# 旧快照中的被动和结束阶段技能也不能进入行动列表。
	for bs in binding_field_skills:
		if bs.can_be_copied() and not _has_skill(all, bs.skill_name):
			all.append(bs)
	return all

## 判断技能列表中是否已包含指定技能名（用于动态追加去重）
func _has_skill(skills: Array[SkillData], skill_name: String) -> bool:
	for s in skills:
		if s.skill_name == skill_name:
			return true
	return false

## 加气（自动clamp到max_energy上限）
func add_energy(amount: int) -> void:
	energy += amount
	energy = min(energy, max_energy)

## 设置气（自动clamp到max_energy上限）
func set_energy(value: int) -> void:
	energy = min(value, max_energy)
