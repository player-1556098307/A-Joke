## 一场对局的状态、阶段和信号。单机用 GameManager，联机每个房间拥有独立实例。
class_name BattleSession
extends Node

## 游戏阶段枚举：驱动整个游戏主循环的状态机
enum GamePhase {
	SETUP,               ## 初始化
	ODD_EVEN_INPUT,      ## 黑白配（手心手背）— 玩家选择
	ODD_EVEN_RESOLVING,  ## 黑白配结算
	GESTURE_INPUT,       ## 等待玩家出拳
	RESOLVING,           ## 结算手势胜负
	TIEBREAK_INPUT,      ## 加赛出拳
	TIEBREAK_RESOLVING,  ## 加赛结算
	PREPARATION,         ## 准备阶段（猜拳赢家回合开始）
	ACTION_INPUT,        ## 等待胜者选择行动
	APPLYING,            ## 执行行动效果
	ELIMINATION,         ## 淘汰检测
	END_PHASE,           ## 回合结束前（钟结算+招架决策）
	ROUND_END,           ## 回合结束（触发延迟伤害）
	GAME_OVER            ## 游戏结束
}

## 阶段变化时发射
signal phase_changed(new_phase: GamePhase)
## 玩家提交手势后发射
signal gesture_submitted(player_id: int, gesture: PlayerState.Gesture)
signal odd_even_submitted(player_id: int)
## 回合结算完成时发射，包含胜负结果
signal round_resolved(result: Dictionary)
## 胜者需要进行行动选择时发射
signal action_required(player_id: int)
## 技能效果全部应用后发射，传递效果日志数组
signal skill_applied(logs: Array[Dictionary])
## 玩家充能后发射
signal player_charged(player_id: int, new_energy: int)
signal energy_gathered(player_id: int, amount: int)
## 玩家被淘汰时发射
signal player_eliminated(player_id: int)
## 游戏结束时发射，传递胜者ID和对局记录
signal game_over(winner_id: int, record: MatchRecord)
## 加赛开始时发射，传递候选玩家ID列表
signal tiebreak_started(candidate_ids: Array[int])
## 加赛结束后发射，传递胜出者ID
signal tiebreak_resolved(winner_id: int)
## 黑白配（手心手背）阶段开始：传递所有参配玩家ID
signal odd_even_started(participant_ids: Array[int])
## 黑白配一轮结算：choices={pid:bool}, winners=Array[int], is_tie=bool
signal odd_even_resolved(choices: Dictionary, winners: Array[int], is_tie: bool)
## 黑白配结束，传递晋级者ID。只有一人时无需猜拳。
signal odd_even_finished(rps_participants: Array[int])
## 玩家获得护盾时发射
signal player_shielded(player_id: int, shield_value: float)
## 玩家被麻痹时发射
signal player_paralyzed(player_id: int, turns: int)
## 玩家被击飞时发射
signal player_knocked_down(player_id: int, turns: int)
## 距离变化时发射
signal distance_changed(from_id: int, to_id: int, new_distance: int)
## 玩家因麻痹跳过出拳时发射
signal player_skipped(player_id: int)
## 延迟伤害触发时发射
signal delayed_damage_triggered(player_id: int, damage: float, remaining_hp: float)
## 影分身被破坏时发射
signal clone_destroyed(player_id: int)
## 技能解锁时发射
signal skill_unlocked(player_id: int, skill_name: String)
## 玩家获得钟时发射
signal bell_gained(player_id: int, bell_count: int)
## 玩家进入防反状态时发射
signal counter_stance_entered(player_id: int)
## 防反触发时发射
signal counter_stance_triggered(target_id: int, attacker_id: int)
## 防反状态结束时发射（自己下回合行动开始时）
signal counter_stance_ended(player_id: int)
## 玩家失去技能时发射
signal skill_disabled(player_id: int, turns: int)
## END_PHASE招架选择请求（UI弹确认框）
signal end_phase_bell_decision_required(player_id: int, bell_count: int)
## END_PHASE招架选择完成（UI/网络回传）
signal end_phase_bell_decision_made(player_id: int, use_bell: bool)

## ── 迈特凯专属信号 ───────────────────────────────────────────
## 玩家进入无敌状态
signal player_invincible(player_id: int, turns: int)
## 玩家进入燃烧状态
signal player_burning(player_id: int)
## 玩家进入狂战士状态
signal player_berserker(player_id: int)
## 八门计数变化
signal gate_changed(player_id: int, gate_count: int)
## 八门全开（第八门特效触发）
signal eighth_gate_opened(player_id: int)
## 玩家失去技能（永久移除）
signal skill_lost(player_id: int, skill_name: String)
## 血付决策完成（UI/网络回传）
signal hp_payment_made(player_id: int, hp_paid: float)
## 燃烧/狂战士扣血
signal burn_damage_triggered(player_id: int, damage: float, remaining_hp: float, reason: String)
## 慈悲尖塔祝福触发：免死金牌/涅槃（一次性被动）
signal tower_blessing_triggered(player_id: int, blessing_name: String)

## ── 波风水门专属信号 ───────────────────────────────────────────
## 飞雷神标记数量变化
signal ftg_marks_changed(player_id: int, marks: int)
## 飞雷神标记被施加
signal ftg_mark_applied(target_id: int, attacker_id: int)
## 飞雷神标记被拔除
signal ftg_mark_removed(player_id: int)
## 飞雷神换位触发
signal ftg_swap_triggered(swapper_id: int, swapped_id: int, original_target_id: int)
## 飞雷神闪避触发
signal ftg_dodge_triggered(player_id: int, attacker_id: int)
## 飞雷神拦截决策请求（UI弹窗：选择换位/闪避/不操作）
signal ftg_intercept_required(target_id: int, attacker_id: int, marked_player_ids: Array[int], attacker_is_marked: bool)
## 飞雷神拦截决策完成（UI/网络回传）
signal ftg_intercept_made(target_id: int, choice: int, swap_target_id: int)
## 闪避成功后是否释放螺旋丸反击的二次确认请求（仅人类玩家）
signal rasengan_counter_required(target_id: int, attacker_id: int, minato_energy: int)
## 闪避后反击决策完成（UI/网络回传）
signal rasengan_counter_made(target_id: int, use_counter: bool)
## 九尾阶段变化
signal nine_tails_stage_changed(player_id: int, stage: int)
## 九尾无敌开始
signal nine_tails_invincible_started(player_id: int)
## 九尾无敌结束
signal nine_tails_invincible_ended(player_id: int)
## 九尾攻击触发
signal nine_tails_attack(player_id: int, stage: int, damage: float, target_ids: Array[int])

## ── 卫宫（射手）专属信号 ─────────────────────────────────────────────
## 投影技能选择请求（UI弹窗：选目标玩家+选技能）
signal project_skill_required(player_id: int, target_ids: Array[int])
## 投影技能选择完成（UI/网络回传，skill_path 为被复制技能的资源路径）
signal project_skill_made(player_id: int, target_id: int, skill_path: String)
## 无限剑制结界开启
signal binding_field_started(player_id: int, turns: int, target_ids: Array[int])
## 无限剑制结界结束
signal binding_field_ended(player_id: int)
## 投影成功获得技能
signal projected_skill_gained(player_id: int, skill_name: String)
## 投影技能消失（投影技能用掉后）
signal projected_skill_lost(player_id: int, skill_name: String)

## ── 宇智波泉奈专属信号 ─────────────────────────────────────────────
## 荣耀解锁状态变化（true=已解锁, false=已使用待重新解锁）
signal glory_unlocked_changed(player_id: int, unlocked: bool)
## 荣耀夺取触发：行动权转移+伤害+封技
signal glory_takeover(caster_id: int, target_id: int, damage: float, absorbed: float, clone_broken: bool)
## 荣耀释放确认请求：准备阶段轮询到人类泉奈时发射，等待玩家选择是否释放
signal glory_required(player_id: int, target_id: int)
## 宇智波流招架状态进入
signal uchiha_stance_entered(player_id: int)
## 宇智波流触发（反击封技+无法选择）
signal uchiha_counter_triggered(target_id: int, attacker_id: int)

## ── 宇智波止水专属信号 ─────────────────────────────────────────────
## 日晕舞中断点选择请求（UI弹窗：选择1段后/2段后/不中断），仅人类玩家
signal hiano_interrupt_required(player_id: int, target_id: int, max_interrupt: int)
## 日晕舞中断点选择完成（UI/网络回传，interrupt_at 0=不中断 1/2=第N段后中断）
signal hiano_interrupt_made(player_id: int, interrupt_at: int)
## 须佐能乎·斩 释放：本回合无敌 + 延迟伤害已挂
signal susanoo_slash_used(player_id: int, damage: float)
## 须佐能乎·螺旋 释放：多段伤害+封技+解锁九十九
signal susanoo_spiral_used(player_id: int, target_id: int, hit_count: int)
## 须佐能乎·九十九 释放
signal susanoo_ninety_nine_used(player_id: int, target_id: int, hit_count: int)
## 别天神夺舍确认请求（UI弹窗：选择是否夺舍），仅人类
signal kotoamatsukami_required(player_id: int, target_id: int)
## 别天神夺舍确认完成（UI/网络回传，takeover=true=夺舍 false=放弃）
signal kotoamatsukami_made(player_id: int, takeover: bool)
## 别天神夺舍成功（转移角色、恢复半血、继承气）
signal kotoamatsukami_takeover(player_id: int, target_id: int)
## 夺舍体死亡，回退到夺舍前止水状态
signal takeover_reverted(player_id: int)

## ── 新止水（天劫）专属信号 ─────────────────────────────────────────────
## 别天神回溯确认请求（UI弹窗：选择是否回溯），仅人类玩家
signal backtrack_required(player_id: int)
## 别天神回溯确认完成（UI/网络回传，use_backtrack=true=回溯 false=跳过）
signal backtrack_made(player_id: int, use_backtrack: bool)
## 别天神回溯执行成功（恢复全体玩家状态）
signal backtrack_performed(player_id: int, round: int)
## 幻影数量变化
signal phantom_changed(player_id: int, phantom_count: int)
## 幻影闪避触发（消耗1气+1幻影，完全免疫本次伤害）
signal phantom_dodge_triggered(player_id: int, attacker_id: int)
## 幻影闪避决策请求（UI弹窗：选择是否消耗1气+1幻影闪避），仅人类玩家
signal phantom_dodge_required(player_id: int, attacker_id: int)
## 幻影闪避决策完成（UI/网络回传，dodge=true=闪避 false=不闪避）
signal phantom_dodge_made(player_id: int, dodge: bool)
## 日影舞释放：对指定玩家分配4段斩击
signal hiroari_used(player_id: int, target_ids: Array[int])
## 日影舞目标选择请求（UI弹窗：逐段选择4个目标，可重复），仅人类玩家
signal hiroari_targets_required(player_id: int, target_ids: Array[int])
## 日影舞目标选择完成（UI/网络回传，targets 为4个目标ID数组）
signal hiroari_targets_made(player_id: int, targets: Array[int])

## ── 黑塔专属信号 ───────────────────────────────────────────────
## 送你砖石触发：对范围内（距离≤1）的其他玩家各造成1点伤害
signal herta_diamond_triggered(player_id: int, target_ids: Array[int])

## ── 大黑塔专属信号 ───────────────────────────────────────────────
## 目标获得【解】标记（大黑塔伤害导致）
signal jiedu_applied(target_id: int, herta_id: int)
## 格局打开回气：【解】玩家受伤，大黑塔获得1气
signal open_mind_triggered(herta_id: int)
## 魔法释放：主目标+所有【解】玩家AOE
signal magic_used(caster_id: int, main_target_id: int)

## ── 奥伯龙专属信号 ───────────────────────────────────────────────
## 只有本次行动权拥有者可以在准备阶段选择开启。
signal night_curtain_required(player_id: int)
## 夜之帷幕触发：获得夜幕降临状态 + 1气
signal night_curtain_activated(player_id: int)
## 梦之终结触发：结束夜幕 + 目标下次伤害x2
signal dream_end_used(caster_id: int, target_id: int)
## 免疫下次攻击触发（终极技能赋予，被攻击时免疫）
signal immune_next_attack_triggered(player_id: int)
## 梦之终结弹窗：选择目标（含自己）
signal dream_end_required(player_id: int, target_ids: Array[int])

## ── 阿尔托莉雅·卡斯特专属信号 ─────────────────────────────────────
## 巡礼触发：获得圣盾（全挡护盾）
signal pilgrimage_shield_gained(player_id: int)
## 巡礼升级：累计4次后获得圣剑锻造
signal sword_forge_unlocked_signal(player_id: int)
## 湖之加护弹窗：选择目标（含自己）使其获得1气
signal lake_blessing_required(player_id: int, target_ids: Array[int])
## 湖之加护执行完成
signal lake_blessing_used(caster_id: int, target_id: int)
## Around Caliburn 释放：目标获得圣盾+下次伤害x2
signal caliburn_used(caster_id: int, target_id: int)
## 圣剑锻造：卡斯特选择被指定角色的技能及施放目标。
signal sword_forge_required(caster_id: int, target_id: int, skill_names: Array[String], attack_target_ids: Array[int])
## 圣剑锻造执行完成
signal sword_forge_used(caster_id: int, target_id: int, skill_name: String)
## 圣剑锻造回退：目标无可用技能，获得3气
signal sword_forge_fallback(caster_id: int, target_id: int)

## 所有玩家状态数组
var _players: Array[PlayerState] = []
## 当前游戏阶段
var _current_phase: GamePhase = GamePhase.SETUP
## 加赛候选玩家ID列表
var _tiebreak_candidates: Array[int] = []
## 猜拳唯一胜者（非加赛时为-1）
var _sole_winner_id: int = -1
## AI控制器实例
var _ai_controller: AIController
## 距离系统实例
var _distance_system: DistanceSystem

## 结算延时计时器（2秒过渡动画）
var _resolve_timer: Timer
## 每次阶段切换或重开都使旧的延迟输入失效。
var phase_id := 0
## 对局数据记录
var _match_record: MatchRecord
## 当前回合编号
var _current_round_number: int = 0
## 前一个阶段（用于判断是否为新回合）
var _prev_phase: int = -1
## 当前回合快照
var _current_snapshot: RoundSnapshot
var _committed_skill: SkillAction
var _action_ready_phase := -1
## 调试开关：AI强制出剪刀
var _debug_force_scissors: bool = false

## ── 黑白配（手心手背）状态 ──────────────────────────────────
## 当前黑白配参与方ID列表（≥5人存活时启动）
var _odd_even_participants: Array[int] = []
## 黑白配每轮选择：pid → true(手心/正) / false(手背/反)
var _odd_even_choices: Dictionary = {}
## 黑白配是否已经启动（避免回合内重复进入）
var _odd_even_active: bool = false
## 本回合黑白配已完成（防止RPS平局重入时再次触发黑白配）
var _odd_even_done_this_round: bool = false
var controls: BattleControl
## 兼容塔内跨层的旧开关，联机房间按座位存储控制方式。
var auto_rps_enabled: bool:
	get:
		return controls != null and controls.modes.get(0, 0) != PlayerState.ControlMode.MANUAL
	set(on):
		set_control_mode(0, PlayerState.ControlMode.GESTURES if on else PlayerState.ControlMode.MANUAL)
## 塔模式对话暂停标记：true时阻止自动出拳（剧情对话弹出时设为true，对话结束恢复）
var tower_dialogue_paused: bool = false
## 黑白配（手心手背）自动模式：true时系统自动为所有参与者（含人类）随机选择，不要求手动点击
## 正常游戏按各自的操作方式选择；独立回归可以强制全员自动。
var odd_even_auto: bool = false
## 当前回合参与石头剪刀布的玩家ID（黑白配筛选后仅胜者参与；无黑白配时为全部存活玩家）
var _rps_participants: Array[int] = []
## 黑白配落选者也会写入 SKIP，只有轮初因麻痹跳过的人才消耗麻痹回合。
var _paralyzed_this_round: Array[int] = []

## 联机模式标志（服务器设置为 true，关闭单机"人类死亡即结束"逻辑）
var allow_watch := false
var _is_network_game: bool = false
## 慈悲尖塔模式标志（PvE组队：人类死亡不结束，队友可继续；敌人全灭=层胜利由外部管理器处理）
var _is_tower_mode: bool = false
## END_PHASE 招架决策队列（待决策的有钟玩家）
var _bell_decision_players: Array[PlayerState] = []
## 当前招架决策游标
var _bell_decision_index: int = 0
## 上回合行动胜者ID（用于追踪连续回合）
var _prev_winner_id: int = -1

## ── 飞雷神拦截状态 ──────────────────────────────────────────
## 飞雷神拦截选项枚举
enum FTGChoice { NONE = 0, SWAP = 1, DODGE = 2, SKIP = 3 }
## 闪避后反击决策（提交给 rasengan_counter_made 的 use_counter 使用）
enum FTGCounter { NO = 0, YES = 1 }
## 当前待处理的拦截上下文
var _ftg_pending: Dictionary = {}
## 拦截完成后回调的后续执行函数
var _ftg_resume_fn: Callable = Callable()

## ── 宇智波止水阶段状态 ──────────────────────────────────────────
## 日晕舞中断点选择枚举
enum HianoInterrupt { NONE = 0, AFTER_1 = 1, AFTER_2 = 2 }
## 日晕舞当前等待中断点决策的上下文（null=无进行中的日晕舞）
var _hiano_pending: Dictionary = {}
## 别天神夺舍待确认上下文（等待UI/网络选择是否夺舍）
var _koto_pending: Dictionary = {}

## ── 新止水（天劫）阶段状态 ──────────────────────────────────────────
## 回溯待确认上下文（等待UI/网络选择是否回溯）
var _backtrack_pending: Dictionary = {}
## 当前回合开始前的全体玩家快照（在猜拳结算后、进入准备阶段前拍摄）
## 用于新止水·别天神回溯：恢复上一行动玩家回合开始前的状态
## 格式：{ "winner_id": int, "round": int, "states": {pid: Dictionary}, "distance": Dictionary }
var _last_round_pre_snapshot: Dictionary = {}
## 上回合开始前的全体玩家快照（每次 _capture_round_pre_snapshot 时由 _last_round_pre_snapshot 滚动而来）
## 别天神回溯恢复的目标状态：撤销上一回合
## 格式：{ "winner_id": int, "round": int, "states": {pid: Dictionary}, "distance": Dictionary }
var _prev_round_pre_snapshot: Dictionary = {}
## 上回合的回合玩家ID（用于判断"上回合是否是自己回合"，决定回溯可用性）
var _prev_round_winner_id: int = -1
## 日影舞当前等待目标选择的上下文（null=无进行中的日影舞）
var _hiroari_pending: Dictionary = {}
## 日影舞目标选择枚举：4段各自的目标ID（-1=未选择）
var _hiroari_target_ids: Array[int] = [-1, -1, -1, -1]
## 幻影闪避待确认上下文（等待UI/网络选择是否闪避）
var _phantom_dodge_pending: Dictionary = {}

## ── 阿尔托莉雅·卡斯特阶段状态 ──────────────────────────────────
## 湖之加护待确认上下文（等待UI/网络选择目标）
var _lake_blessing_pending: Dictionary = {}
## 圣剑锻造待确认上下文（等待UI/网络选择目标玩家+技能）
var _sword_forge_pending: Dictionary = {}

## ── 卫宫（射手）阶段状态 ──────────────────────────────────────────
## 准备阶段当前进行中的玩家ID（-1=无）
var _prep_current_player_id: int = -1
var _curtain_decided := false
## 准备窗口固定实际技能，确认时校验玩家和选择类型。
var _prep_skill: SkillData

## ── 宙斯Boss阶段状态 ──────────────────────────────────────────
## 召唤物自增ID（用于分配新player_id）
var _zeus_next_player_id: int = 100
## 宙斯二阶段转换中标记（true=一阶段宙斯死亡后正在等待外部推进二阶段）
var _zeus_phase_transition: bool = false
## 二阶段切换后保留的玩家HP/状态
var _zeus_phase2_pending: bool = false

## 宙斯召唤物死亡爆炸信号
signal zeus_summon_destroyed(summon_id: int, damage_to_zeus: int, zeus_id: int)
## 宙斯二阶段转换信号
signal zeus_phase_transition_required(zeus_id: int)
## 宙斯行动权变化信号
signal zeus_action_points_changed(player_id: int, points: int)

func _ready() -> void:
	controls = BattleControl.new(self)
	_ai_controller = AIController.new()
	_resolve_timer = Timer.new()
	_resolve_timer.one_shot = true
	_resolve_timer.wait_time = 0.5  # 动画与流程解耦：0.5s后立即结算，动画照常播放
	_resolve_timer.timeout.connect(_on_resolve_timer_timeout)
	add_child(_resolve_timer)
	# 招架决策回调：UI/网络提交后继续推进队列
	end_phase_bell_decision_made.connect(_on_bell_decision_made)
	# 飞雷神拦截决策回调
	ftg_intercept_made.connect(_on_ftg_intercept_made)
	# 闪避后反击决策回调
	rasengan_counter_made.connect(_on_rasengan_counter_made)
	# 投影技能选择回调
	project_skill_made.connect(_on_project_skill_made)
	# 日晕舞中断点决策回调
	hiano_interrupt_made.connect(_on_hiano_interrupt_made)
	# 别天神夺舍决策回调
	kotoamatsukami_made.connect(_on_kotoamatsukami_made)
	# 别天神回溯决策回调
	backtrack_made.connect(_on_backtrack_made)
	# 幻影闪避决策回调
	phantom_dodge_made.connect(_on_phantom_dodge_made)
	# 日影舞目标选择回调
	hiroari_targets_made.connect(_on_hiroari_targets_made)

## 结算延时回调：2秒过渡动画后执行实际结算
func _on_resolve_timer_timeout() -> void:
	if _current_phase == GamePhase.RESOLVING:
		_resolve_round()
	elif _current_phase == GamePhase.TIEBREAK_RESOLVING:
		_resolve_tiebreak()
	elif _current_phase == GamePhase.ODD_EVEN_RESOLVING:
		_resolve_odd_even()

## 初始化游戏：创建玩家状态、距离系统、对局记录，进入首次出拳阶段
func end_session() -> void:
	_invalidate_pending()
	_current_phase = GamePhase.SETUP
	tower_dialogue_paused = false
	controls.modes.clear()

func _invalidate_pending() -> void:
	phase_id += 1
	_resolve_timer.stop()
	_action_ready_phase = -1
	for p in _players:
		p.koto_awaiting_confirm = false
	_current_snapshot = null
	_committed_skill = null
	_prep_current_player_id = -1
	_prep_skill = null
	_bell_decision_players.clear()
	_bell_decision_index = 0
	_ftg_resume_fn = Callable()
	_zeus_phase_transition = false
	_zeus_phase2_pending = false
	for pending in [_ftg_pending, _hiano_pending, _koto_pending, _backtrack_pending,
			_hiroari_pending, _phantom_dodge_pending, _lake_blessing_pending,
			_sword_forge_pending, _dream_end_pending]:
		pending.clear()

func setup_game(config: Dictionary) -> void:
	_invalidate_pending()
	_players.clear()
	_tiebreak_candidates.clear()
	_sole_winner_id = -1
	_current_phase  = GamePhase.SETUP
	_current_round_number = 0
	_prev_winner_id = -1
	_prev_round_winner_id = -1
	_last_round_pre_snapshot = {}
	_prev_round_pre_snapshot = {}
	_is_tower_mode = config.get("tower_mode", false)
	allow_watch = config.get("allow_watch",false) and not _is_tower_mode and not _is_network_game
	_odd_even_active = false
	_odd_even_done_this_round = false
	_odd_even_participants.clear()
	_odd_even_choices.clear()
	_rps_participants.clear()
	_paralyzed_this_round.clear()
	controls.configure(config)

	var player_configs: Array = config["players"]
	for i in range(player_configs.size()):
		var pc: Dictionary = player_configs[i]
		var state := PlayerState.new(i, pc["name"], pc["character"], pc["is_human"])
		if state.is_human:
			state.control_mode = controls.modes.get(i, PlayerState.ControlMode.MANUAL)
		if pc.has("team_id"):
			state.team_id = pc["team_id"]
		_players.append(state)

	# 波风水门初始化飞雷神标记
	for p in _players:
		if _is_minato(p):
			p.ftg_marks = 3
			ftg_marks_changed.emit(p.player_id, 3)

	_distance_system = DistanceSystem.new()
	var seat_order: Array[int] = []
	for p in _players:
		seat_order.append(p.player_id)
	_distance_system.setup(seat_order)

	_debug_force_scissors = config.get("debug_force_scissors", false)
	# 尖塔祝福：拥有尖塔祝福技能的角色开局获得2个气（宙斯=5个气由value指定）
	for p in _players:
		if _has_tower_blessing(p):
			var blessing_value := _get_tower_blessing_value(p)
			p.add_energy(blessing_value)
			player_charged.emit(p.player_id, p.energy)
	# ── 霸体（被动锁定技）：拥有"霸体"技能的角色开局设 bati_active=true ──
	for p in _players:
		if _tower_has_skill(p, "霸体"):
			p.bati_active = true
	# ── 阿尔托莉雅·卡斯特·乐园妖精：开局获得5个气 ──
	for p in _players:
		if _is_caster(p):
			p.add_energy(5)
			player_charged.emit(p.player_id, p.energy)
			print("[卡斯特] %s 乐园妖精生效，开局5气（当前气=%d）" % [p.player_name, p.energy])
	# ── 宙斯Boss初始化 ──
	for p in _players:
		if _is_zeus(p):
			p.is_zeus = true
			p.is_zeus_boss = true
			p.is_zeus_phase2 = _is_zeus_phase2_character(p)
			# 神怒：宙斯无法自己聚气 → 设气上限0使其add_energy无效
			# 但开局5气已经在上面给了，这里设max_energy=999以保留已给气
			# 神怒的真正实现在于：宙斯聚气时不获得气（_apply_actions中跳过）
			# 行动权由 _start_action_input 初始化
			_zeus_next_player_id = max(_zeus_next_player_id, _players.size() + 100)
	_init_match_record()
	if not config.get("mirror_only", false):
		_start_match.call_deferred(phase_id)

func _start_match(expected_id: int) -> void:
	if expected_id == phase_id:
		_enter_phase(GamePhase.GESTURE_INPUT)

## ── 状态机 ─────────────────────────────────────────────────────────────────────
## 核心状态机入口：根据新阶段分派相应逻辑
func _enter_phase(phase: GamePhase) -> void:
	phase_id += 1
	_prev_phase = _current_phase
	# 先决定本回合第一阶段，避免 UI 先看到一个不存在的出拳阶段。
	if phase == GamePhase.GESTURE_INPUT and _prev_phase in [GamePhase.SETUP, GamePhase.ROUND_END]:
		_current_round_number += 1
		_apply_paralyze()
		_collect_participants()
		if _should_start_odd_even():
			phase = GamePhase.ODD_EVEN_INPUT
	# UI 与房间快照都在 phase_changed 读取参与者，发信号前先冻结名单。
	if phase==GamePhase.ODD_EVEN_INPUT:
		if not _odd_even_active:
			_odd_even_participants.assign(_rps_participants)
			_rps_participants.clear()
			_odd_even_active=true
		_odd_even_choices.clear()
	_current_phase = phase
	phase_changed.emit(phase)

	match phase:
		GamePhase.ODD_EVEN_INPUT:      _start_odd_even()
		GamePhase.ODD_EVEN_RESOLVING:  _resolve_timer.start()
		GamePhase.GESTURE_INPUT:       _start_gesture_input()
		GamePhase.RESOLVING:           _resolve_timer.start()
		GamePhase.TIEBREAK_INPUT:      _start_tiebreak_input()
		GamePhase.TIEBREAK_RESOLVING:  _resolve_timer.start()
		GamePhase.PREPARATION:         _start_preparation_phase()
		GamePhase.ACTION_INPUT:        _start_action_input()
		GamePhase.APPLYING:            _apply_actions()
		GamePhase.ELIMINATION:         _check_elimination()
		GamePhase.END_PHASE:          _process_end_phase()
		GamePhase.ROUND_END:           _end_round()
		GamePhase.GAME_OVER:           _finish_game()

## 应用麻痹：被麻痹的玩家自动出 SKIP，发射 player_skipped 信号
func _apply_paralyze() -> void:
	_paralyzed_this_round.clear()
	for player in _players:
		if player.is_alive and player.paralyze_turns > 0:
			_paralyzed_this_round.append(player.player_id)
			player.current_gesture = PlayerState.Gesture.SKIP
			player_skipped.emit(player.player_id)

## ── 黑白配（手心手背）─────────────────────────────────────────
## 常量：≥5人存活时启动黑白配，≤4人时直接进入石头剪刀布
const ODD_EVEN_THRESHOLD := 5
const ODD_EVEN_MAX_SURVIVORS := 4

func _collect_participants() -> void:
	_rps_participants.clear()
	for p in _players:
		if p.is_alive and p.paralyze_turns <= 0:
			_rps_participants.append(p.player_id)

func _should_start_odd_even() -> bool:
	return not _odd_even_done_this_round and _rps_participants.size() >= ODD_EVEN_THRESHOLD

func _start_odd_even() -> void:
	odd_even_started.emit(_odd_even_participants.duplicate())
	# AI 与自动模式（odd_even_auto）下的人类玩家均系统自动随机选择，延时提交以保留过程可见
	var delay := SettingsManager.get_ai_delay()
	for pid in _odd_even_participants:
		var p := get_player(pid)
		if p == null:
			continue
		var auto_choose: bool = not p.is_human or p.is_ai_controlled or odd_even_auto
		if not auto_choose:
			controls.schedule(p)
		if auto_choose:
			var choice := randf() < 0.5  # true=手心(正), false=手背(反)
			get_tree().create_timer(delay).timeout.connect(
				_delayed_submit_odd_even.bind(pid, choice, phase_id), CONNECT_ONE_SHOT)
	if _all_odd_even_submitted():
		_enter_phase(GamePhase.ODD_EVEN_RESOLVING)

## 人类玩家提交黑白配选择（由UI调用）
func submit_odd_even(player_id: int, choice: bool) -> void:
	if _current_phase != GamePhase.ODD_EVEN_INPUT:
		return
	if not _odd_even_participants.has(player_id) or _odd_even_choices.has(player_id):
		return
	_odd_even_choices[player_id] = choice
	odd_even_submitted.emit(player_id)
	if _all_odd_even_submitted():
		_enter_phase(GamePhase.ODD_EVEN_RESOLVING)
	elif get_player(player_id) != null and get_player(player_id).is_human:
		_flush_pending_ai_odd_even()

## 刷新未提交的AI黑白配选择
func _flush_pending_ai_odd_even() -> void:
	if _current_phase != GamePhase.ODD_EVEN_INPUT:
		return
	for pid in _odd_even_participants:
		var p := get_player(pid)
		if p != null and not p.is_human and not _odd_even_choices.has(pid):
			_odd_even_choices[pid] = randf() < 0.5
			odd_even_submitted.emit(pid)
	if _all_odd_even_submitted():
		_enter_phase(GamePhase.ODD_EVEN_RESOLVING)

func _delayed_submit_odd_even(pid: int, choice: bool, expected: int) -> void:
	if phase_id == expected and _current_phase == GamePhase.ODD_EVEN_INPUT and (odd_even_auto or _ai_controls(pid)):
		submit_odd_even(pid, choice)

func _all_odd_even_submitted() -> bool:
	for pid in _odd_even_participants:
		if not _odd_even_choices.has(pid):
			return false
	return true

## 结算黑白配一轮：手心手背分组，少方胜出，平局则重来
func _resolve_odd_even() -> void:
	var palm_count := 0   # 手心数
	var back_count := 0   # 手背数
	var palm_ids: Array[int] = []
	var back_ids: Array[int] = []
	for pid in _odd_even_participants:
		if _odd_even_choices.get(pid, true):
			palm_count += 1
			palm_ids.append(pid)
		else:
			back_count += 1
			back_ids.append(pid)

	var winners: Array[int] = []
	# 两边等分或只有一边有人，都没有少数方。
	if palm_count == back_count or palm_count == 0 or back_count == 0:
		odd_even_resolved.emit(_odd_even_choices.duplicate(), winners, true)
		# 平局：清空选择，重新进入黑白配
		_odd_even_choices.clear()
		_enter_phase(GamePhase.ODD_EVEN_INPUT)
		return

	# 少方胜出
	if palm_count < back_count:
		winners = palm_ids
	else:
		winners = back_ids
	odd_even_resolved.emit(_odd_even_choices.duplicate(), winners.duplicate(), false)

	# 晋级人数 ≤4 → 结束黑白配
	if winners.size() <= ODD_EVEN_MAX_SURVIVORS:
		_odd_even_active = false
		_odd_even_done_this_round = true
		_rps_participants = winners.duplicate()
		# 重置这些玩家的手势
		for pid in winners:
			var p := get_player(pid)
			if p != null:
				p.current_gesture = PlayerState.Gesture.NONE
		# 清理非胜者的手势（设为SKIP标记，不参与RPS）
		for p in _players:
			if p.is_alive and not winners.has(p.player_id):
				p.current_gesture = PlayerState.Gesture.SKIP
		odd_even_finished.emit(winners.duplicate())
		if winners.size() == 1:
			_apply_round_result({"winners": winners, "losers": [], "is_draw": false})
		else:
			_enter_phase(GamePhase.GESTURE_INPUT)
	else:
		# 胜出人数仍 >4 → 继续黑白配
		_odd_even_participants = winners.duplicate()
		_odd_even_choices.clear()
		_enter_phase(GamePhase.ODD_EVEN_INPUT)

## ── 石头剪刀布阶段入口 ────────────────────────────────────────
func _start_gesture_input() -> void:
	# 确保非参与方为 SKIP（麻痹或黑白配淘汰的玩家）
	for p in _players:
		if p.is_alive and not _rps_participants.has(p.player_id):
			p.current_gesture = PlayerState.Gesture.SKIP
	_odd_even_active = false
	_process_ai_gestures()
	resume_auto_rps()

func set_control_mode(pid: int, mode: int) -> bool:
	return controls.set_mode(pid, mode)

func resume_auto_rps() -> void:
	for p in _players:
		controls.schedule(p)

## 处理AI出拳：每个AI延时后提交手势（延时由SettingsManager决定）
## 仅处理当前RPS参与方中的AI玩家
func _process_ai_gestures() -> void:
	var delay := SettingsManager.get_ai_delay()
	for player in _players:
		if player.is_alive and (not player.is_human or player.is_ai_controlled) and player.current_gesture == PlayerState.Gesture.NONE:
			# 非RPS参与方跳过（已设为SKIP）
			if not _rps_participants.has(player.player_id):
				continue
			var gesture := _ai_controller.decide_gesture(player)
			get_tree().create_timer(delay).timeout.connect(
				_delayed_submit_gesture.bind(player.player_id, gesture, phase_id), CONNECT_ONE_SHOT)
	if _current_phase == GamePhase.GESTURE_INPUT and _all_gestures_submitted():
		_enter_phase(GamePhase.RESOLVING)

## 玩家可在同一个输入窗口内取回控制，阶段序号不变。
func _ai_controls(pid: int) -> bool:
	var p := get_player(pid)
	return p != null and (not p.is_human or p.is_ai_controlled)

func _delayed_submit_gesture(pid: int, gesture: PlayerState.Gesture, expected: int) -> void:
	if phase_id == expected and _current_phase == GamePhase.GESTURE_INPUT and _ai_controls(pid):
		submit_gesture(pid, gesture)

func _all_gestures_submitted() -> bool:
	# 只检查RPS参与方是否都已提交手势
	for pid in _rps_participants:
		var player := get_player(pid)
		if player != null and player.is_alive and player.current_gesture == PlayerState.Gesture.NONE:
			return false
	return true

func _all_tiebreak_gestures_submitted() -> bool:
	for id in _tiebreak_candidates:
		var player := get_player(id)
		if player != null and player.is_alive and player.current_gesture == PlayerState.Gesture.NONE:
			return false
	return true

## 结算本回合手势：调用 RoundResolver，处理平局/单胜/多加赛三种结果
func _resolve_round() -> void:
	var gestures: Dictionary = {}
	for player in _players:
		if player.is_alive:
			gestures[player.player_id] = player.current_gesture

	_apply_round_result(RoundResolver.resolve_gestures(gestures))

## 单人晋级与猜拳共用判胜、战报和准备阶段。
func _apply_round_result(result: Dictionary) -> void:
	# ── 跺脚/无限剑制 强制判胜：force_win_next_round 的玩家直接成为唯一赢家 ──
	# 注意：必须在 round_resolved.emit 之前覆盖 result，否则 UI/战报/联机广播显示原始
	# 猜拳结果（柱间"输了"），与实际强制判胜不符，玩家会误以为机制未生效
	var force_win_id: int = -1
	for player in _players:
		if player.is_alive and player.paralyze_turns <= 0 and player.force_win_next_round:
			force_win_id = player.player_id
			player.force_win_next_round = false
			player.binding_field_force_win = false
			break
	if force_win_id >= 0:
		# 清除其他玩家的手势，仅保留跺脚/无限剑制玩家为唯一赢家
		result = { "winners": [force_win_id], "losers": [], "is_draw": false }

	round_resolved.emit(result)
	_record_round_snapshot(result)

	if force_win_id >= 0:
		_sole_winner_id = force_win_id
		var ws: PlayerMatchStats = _match_record.player_stats.get(_sole_winner_id)
		if ws:
			ws.win_count += 1
		_capture_round_pre_snapshot()
		_enter_phase(GamePhase.PREPARATION)
		return

	if result["is_draw"]:
		if result.get("all_skipped", false):
			for player in _players:
				if player.is_alive and player.paralyze_turns > 0:
					player.paralyze_turns -= 1
				# 击飞也每回合统一递减（与 _end_round 逻辑一致），但本回合新施加的不递减
				if player.is_alive and player.knockdown_turns > 0 and not player.knockdown_applied_this_round:
					player.knockdown_turns -= 1
					if player.knockdown_turns == 0:
						player_knocked_down.emit(player.player_id, 0)
				player.reset_round_data()
			_apply_paralyze()
			_collect_participants()
			_enter_phase(GamePhase.GESTURE_INPUT)
		else:
			# 只重置RPS参与方的手势，非参与方保持SKIP
			for pid in _rps_participants:
				var p := get_player(pid)
				if p != null and p.is_alive:
					p.current_gesture = PlayerState.Gesture.NONE
			_enter_phase(GamePhase.GESTURE_INPUT)
	elif (result["winners"] as Array).size() == 1:
		_sole_winner_id = int((result["winners"] as Array)[0])
		var ws: PlayerMatchStats = _match_record.player_stats.get(_sole_winner_id)
		if ws:
			ws.win_count += 1
		_capture_round_pre_snapshot()
		_enter_phase(GamePhase.PREPARATION)
	else:
		_tiebreak_candidates.clear()
		for id in (result["winners"] as Array):
			_tiebreak_candidates.append(int(id))
		# 只重置RPS参与方的手势，非参与方保持SKIP
		for pid in _rps_participants:
			var p := get_player(pid)
			if p != null:
				p.current_gesture = PlayerState.Gesture.NONE
		tiebreak_started.emit(_tiebreak_candidates)
		_enter_phase(GamePhase.TIEBREAK_INPUT)

## 启动加赛出拳阶段：AI延时提交加赛手势
func _start_tiebreak_input() -> void:
	var delay := SettingsManager.get_ai_delay()
	var _has_human_in_tiebreak := false
	for tid in _tiebreak_candidates:
		var tp := get_player(tid)
		if tp != null and tp.is_human:
			_has_human_in_tiebreak = true
			break
	for id in _tiebreak_candidates:
		var player := get_player(id)
		if player != null and player.is_alive and (not player.is_human or player.is_ai_controlled):
			var gesture := PlayerState.Gesture.SCISSORS if _debug_force_scissors and _has_human_in_tiebreak else _ai_controller.decide_gesture(player)
			get_tree().create_timer(delay).timeout.connect(
				_delayed_submit_tiebreak_gesture.bind(id, gesture, phase_id), CONNECT_ONE_SHOT)
	resume_auto_rps()

func _delayed_submit_tiebreak_gesture(pid: int, gesture: PlayerState.Gesture, expected: int) -> void:
	if phase_id == expected and _current_phase == GamePhase.TIEBREAK_INPUT and _ai_controls(pid):
		submit_tiebreak_gesture(pid, gesture)

## 结算加赛手势：单胜者进入行动阶段，平局或仍多胜者继续加赛循环
func _resolve_tiebreak() -> void:
	var gestures: Dictionary = {}
	for id in _tiebreak_candidates:
		var player := get_player(id)
		if player != null and player.is_alive:
			gestures[id] = player.current_gesture

	var result := RoundResolver.resolve_gestures(gestures)

	# Record tiebreak snapshot
	var snap := RoundSnapshot.new()
	snap.round_number = _current_round_number
	snap.is_tiebreak = true
	snap.tiebreak_candidates.assign(_tiebreak_candidates)
	for id in _tiebreak_candidates:
		var player := get_player(id)
		if player != null and player.is_alive:
			snap.gestures[id] = player.current_gesture
	snap.winners.assign(result.get("winners", []))
	snap.is_draw = result.get("is_draw", false)
	if not snap.is_draw:
		for id in snap.gestures:
			if not snap.winners.has(int(id)):
				snap.losers.append(int(id))
	_capture_player_states(snap)
	_match_record.round_snapshots.append(snap)
	_match_record.tiebreak_count += 1
	_current_snapshot = snap

	if result["is_draw"]:
		for id in _tiebreak_candidates:
			var player := get_player(id)
			if player != null:
				player.current_gesture = PlayerState.Gesture.NONE
		_enter_phase(GamePhase.TIEBREAK_INPUT)
	elif (result["winners"] as Array).size() == 1:
		_sole_winner_id = int((result["winners"] as Array)[0])
		var tws: PlayerMatchStats = _match_record.player_stats.get(_sole_winner_id)
		if tws:
			tws.tiebreak_win_count += 1
			tws.win_count += 1
		tiebreak_resolved.emit(_sole_winner_id)
		_capture_round_pre_snapshot()
		_enter_phase(GamePhase.PREPARATION)
	else:
		_tiebreak_candidates.clear()
		for id in (result["winners"] as Array):
			_tiebreak_candidates.append(int(id))
		for id in _tiebreak_candidates:
			var player := get_player(id)
			if player != null:
				player.current_gesture = PlayerState.Gesture.NONE
		tiebreak_started.emit(_tiebreak_candidates)
		_enter_phase(GamePhase.TIEBREAK_INPUT)

## ── 准备阶段（任意回合开始）──────────────────────────────────────────────
## 所有有准备阶段技能的玩家按"从回合主开始逆时针轮询"依次释放（每技能每回合一次，可跳过）
## 无准备技能或全部跳过时自动进入行动阶段
func _start_preparation_phase() -> void:
	_curtain_decided = false
	_scan_preparation(_sole_winner_id)

## 从回合主开始逆序检查，响应后从下一席继续；当轮已处理标记由各个技能持有。
func _scan_preparation(start_id: int) -> void:
	_prep_current_player_id = -1
	_prep_skill = null
	for i in _players.size():
		var p := get_player(posmod(start_id-i,_players.size()))
		if not p or not p.is_alive:
			continue
		var skill := _get_preparation_skill(p)
		if skill:
			_prep_current_player_id = p.player_id
			_prep_skill = skill
			_begin_prep_player(p,skill)
			return
	_enter_phase(GamePhase.ACTION_INPUT)

func _waiting_for_preparation(pid: int, move: String) -> bool:
	return _current_phase == GamePhase.PREPARATION and pid == _prep_current_player_id \
		and _prep_skill != null and _prep_skill.rule_name() == move

## 准备阶段轮询和实际夺权共用资格判断，麻痹期间保留荣耀和气。
func _available_glory(player: PlayerState) -> SkillData:
	if player.paralyze_turns > 0 or player.player_id == _sole_winner_id \
	or not player.glory_unlocked or player.glory_used_this_round or player.energy < 4:
		return null
	return _get_skill_by_name(player, "宇智波的荣耀")

## 获取玩家可用的准备阶段技能
## 目前支持：泉奈"荣耀"（在他人回合准备阶段自动触发，自动锁定回合主）+ 卫宫"投影"（自己回合）
## + 新止水"别天神（回溯）"（自己回合，上回合不是自己且快照存在）
## 气不足时视为不可用（否则 _process_prep_next 会无限轮回到该玩家导致栈溢出）
func _get_preparation_skill(player: PlayerState) -> SkillData:
	# 泉奈荣耀：仅在"其他玩家回合"（非自己回合）的准备阶段可触发
	# 荣耀被 get_all_skills 过滤，需直接查角色固有技能
	var glory := _available_glory(player)
	if glory != null:
		return glory
	# 卫宫投影：自己回合可用，每回合一次（荣耀夺取后回合主已变更，原回合主不再满足）
	var all := player.get_all_skills()
	for i in range(all.size()):
		var skill: SkillData = all[i]
		if skill.rule_name() == "投影":
			if player.player_id != _sole_winner_id:
				continue
			# 投影：每回合仅一次；本回合已使用则跳过
			if player.projected_used_this_round:
				continue
			# 气不足：本回合无法释放投影，视为不可用
			if player.energy < skill.energy_cost:
				continue
			return skill
	# 新止水·别天神（回溯）：自己回合准备阶段可用
	# 条件：上回合不是自己回合（且存在上回合）+ 存在上回合快照 + 气>=1
	if player.player_id == _sole_winner_id \
	and _prev_round_winner_id >= 0 \
	and player.player_id != _prev_round_winner_id \
	and not _prev_round_pre_snapshot.is_empty():
		var backtrack := _get_skill_by_name(player, "别天神")
		if backtrack != null and _is_new_shisui(player) and player.energy >= backtrack.energy_cost:
			return backtrack
	# 奥伯龙·夜之帷幕：自己回合准备阶段可发动（夜幕未激活时）
	# 效果：获得夜幕降临状态 + 本回合获1气（准备阶段即时获得）+ 本回合无法造成伤害
	# 夜幕一旦获得持续到主动用梦之终结取消，因此只在未激活时触发
	if player.player_id == _sole_winner_id and not _curtain_decided and _is_oberon(player) and not player.night_curtain_active:
		var curtain := _get_skill_by_name(player, "夜之帷幕")
		if curtain != null:
			return curtain
	return null

func _begin_prep_player(player: PlayerState, skill: SkillData) -> void:
	if skill != null and skill.rule_name() == "宇智波的荣耀":
		var target := get_player(_sole_winner_id)
		if player.chooses_actions():
			# 人类玩家：弹窗选择是否释放荣耀
			glory_required.emit(player.player_id, target.player_id)
			return
		# AI：自动释放
		_apply_glory_takeover(player, target)
		_process_prep_next()
		return
	# ── 新止水·别天神（回溯）：自己回合准备阶段触发 ──
	if skill != null and skill.rule_name() == "别天神" and _is_new_shisui(player):
		if player.chooses_actions():
			# 人类玩家：弹窗选择是否回溯
			_backtrack_pending = { "player_id": player.player_id }
			backtrack_required.emit(player.player_id)
			return
		# AI：自动回溯
		_apply_backtrack(player)
		_process_prep_next()
		return
	if skill != null and skill.rule_name() == "夜之帷幕" and _is_oberon(player):
		if player.chooses_actions():
			night_curtain_required.emit(player.player_id)
		else:
			submit_night_curtain(player.player_id,_ai_controller.wants_curtain(player,get_alive_players(),_distance_system))
		return
	if skill == null or skill.rule_name() != "投影":
		_process_prep_next()
		return
	if player.energy < skill.energy_cost:
		_process_prep_next()
		return
	player.projected_used_this_round = true
	if player.chooses_actions():
		# 人类玩家：弹窗选择目标玩家与技能
		var target_ids: Array[int] = []
		for p in get_alive_players():
			if p.player_id != player.player_id:
				target_ids.append(p.player_id)
		project_skill_required.emit(player.player_id, target_ids)
	else:
		# 投影预留实际出手费用，不能每回合把唯一的气耗在准备阶段。
		if player.energy <= 2 or player.projected_skill or player.is_ai_controlled:
			_process_prep_next()
			return
		var target := _best_ai_projection_target(player)
		if target == null:
			_process_prep_next()
			return
		var skill_path: String = _pick_ai_projected_skill(target,player)
		if skill_path == "":
			_process_prep_next()
			return
		_apply_projection(player, target, skill_path)
		_process_prep_next()

## 推进准备阶段：处理下一位玩家，全部结束后进入行动阶段
func _process_prep_next() -> void:
	var current := get_player(_prep_current_player_id)
	if not current or not current.is_alive:
		_prep_current_player_id = -1
		_prep_skill = null
		_enter_phase(GamePhase.ACTION_INPUT)
		return
	_scan_preparation(current.player_id-1)

## AI 投影目标选择：优先选择技能多的存活玩家
func _best_ai_projection_target(player: PlayerState) -> PlayerState:
	var best: PlayerState = null
	var best_count: int = -1
	for p in get_alive_players():
		if p.player_id == player.player_id:
			continue
		var cnt: int = p.get_all_skills().size()
		if cnt > best_count:
			best_count = cnt
			best = p
	return best

## AI 投影技能选择：从目标技能库中随机选一个可用的
func _pick_ai_projected_skill(target: PlayerState, actor: PlayerState = null) -> String:
	var all := target.get_all_skills()
	if actor:
		all = all.filter(func(s): return ActionRules.projection_issue(actor,s).is_empty() and not s.resource_path.is_empty())
	if all.is_empty():
		return ""
	var chosen: SkillData = all[randi() % all.size()]
	return chosen.resource_path

## 执行投影：将目标玩家的技能副本赋予施法者
func _apply_projection(player: PlayerState, target: PlayerState, skill_path: String) -> void:
	if player == null or target == null or skill_path == "":
		return
	var skill_res := projection_candidate(target, skill_path)
	if skill_res == null:
		return
	# 消耗投影能量（投影耗气1）
	var proj_skill := _get_skill_by_name(player, "投影")
	var cost: int = proj_skill.energy_cost if proj_skill != null else 1
	player.energy = max(0, player.energy - cost)
	player_charged.emit(player.player_id, player.energy)
	player.projected_skill = skill_res
	# 本回合已使用投影（每技能每回合一次）
	player.projected_used_this_round = true
	projected_skill_gained.emit(player.player_id, skill_res.skill_name)

## 按选中的原技能识别一次性投影，变招和结界技能不按名称匹配。
func _consume_projection(player: PlayerState, selected: SkillData) -> void:
	if player.projected_skill != selected:
		return
	player.projected_skill = null
	player.projected_used_this_round = false
	projected_skill_lost.emit(player.player_id, selected.skill_name)

## ── 无限剑制：开启结界 ──────────────────────────────────────────────
## 释放回合和之后5个全局回合内可使用锁定敌人的主动技能。下次猜拳必赢。
func _start_binding_field(caster: PlayerState) -> void:
	if caster == null:
		return
	caster.binding_field_turns = 6  # 释放回合+之后5回合=共6回合生效
	caster.binding_field_force_win = true
	# 下次猜拳必赢：复用跺脚机制
	caster.force_win_next_round = true
	# 仅按释放瞬间的距离和阵营锁定。
	var locked: Array[int] = []
	for p in _players:
		if not p.is_alive or p.player_id == caster.player_id:
			continue
		if caster.team_id != 0 and p.team_id == caster.team_id:
			continue
		var dist: int = _distance_system.get_distance(caster.player_id, p.player_id)
		if dist <= 1:
			locked.append(p.player_id)
	caster.binding_field_targets = locked
	caster.binding_field_skills.clear()
	for pid in locked:
		var p := get_player(pid)
		if p == null:
			continue
		for s in p.character.skills + p.unlocked_skills:
			if s.can_be_copied():
				caster.binding_field_skills.append(s)
	binding_field_started.emit(caster.player_id, 6, locked)

## 投影技能选择回调（UI/网络提交后执行）
func _on_project_skill_made(player_id: int, target_id: int, skill_path: String) -> void:
	if not _waiting_for_preparation(player_id,"投影"):
		return
	_prep_skill = null
	var player := get_player(player_id)
	if player == null:
		_process_prep_next()
		return
	# 无论投影还是跳过，本回合投影已处理（每技能每回合一次）
	player.projected_used_this_round = true
	if target_id < 0 or skill_path == "":
		# 跳过投影
		_process_prep_next()
		return
	var target := get_player(target_id)
	if target == null:
		_process_prep_next()
		return
	_apply_projection(player, target, skill_path)
	_process_prep_next()

## 人类玩家投影决策提交入口（由UI/网络主机调用）
## target_id < 0 或 skill_path 为空表示跳过投影
func submit_project_skill(player_id: int, target_id: int, skill_path: String) -> void:
	if not _waiting_for_preparation(player_id,"投影"):
		return
	if target_id >= 0:
		var skill := projection_candidate(get_player(target_id),skill_path)
		if target_id == player_id or not skill or not ActionRules.projection_issue(get_player(player_id),skill).is_empty():
			return
	project_skill_made.emit(player_id, target_id, skill_path)

func projection_candidate(target: PlayerState, path: String) -> SkillData:
	if target == null or not target.is_alive or target.hp <= 0 or path.is_empty():
		return null
	for skill in target.get_all_skills():
		if skill.resource_path == path and skill.can_be_copied():
			return skill
	return null

## 启动行动选择阶段：人类玩家显示UI，AI自动决策
func _start_action_input() -> void:
	var winner := get_player(_sole_winner_id)
	print("[GameManager] _start_action_input _sole_winner_id=%d winner=%s is_human=%s" % [_sole_winner_id, winner.player_name if winner else "null", winner.is_human if winner else "N/A"])
	if winner == null or not winner.is_alive:
		print("[GameManager] _start_action_input: winner dead/null, skipping to APPLYING")
		_enter_phase(GamePhase.APPLYING)
		return

	# 防反状态：触发后已在结算时取消；此处清理未触发而残留到下回合开始的防反
	# 宙斯多行动权重入ACTION_INPUT时跳过（仅在真正新回合开始时处理）
	var _is_zeus_reentry := _is_zeus(winner) and _prev_phase == GamePhase.APPLYING
	if not _is_zeus_reentry:
		# 等加赛、强制胜出和准备阶段夺权结束后，每轮只按最终行动权结算一次反馈。
		for p in _players:
			if p != winner and p.is_alive and p.fury_marks < 4 and _tower_has_skill(p, "反馈"):
				p.fury_marks += 1
		if winner.counter_stance:
			winner.counter_stance = false
			counter_stance_ended.emit(winner.player_id)
		# 宇智波流招架状态：与防反一致，自己的下个回合开始时清除
		if winner.uchiha_stance:
			winner.uchiha_stance = false

		# 连续回合追踪：如果本回合胜者与上回合相同则+1，否则重置为1
		if _sole_winner_id == _prev_winner_id:
			winner.consecutive_rounds += 1
		else:
			winner.consecutive_rounds = 1
		_prev_winner_id = _sole_winner_id

		# 慈悲尖塔 buff：回生 — 自己回合开始时回复 regen_per_round 点 HP
		_process_tower_regen(winner)

		# 鬼才（司马懿）：连续获得两回合时，额外获得一个回合（下回合强制判胜）
		_process_genius(winner)

	# ── 宙斯Boss：行动权初始化（仅在新回合首次进入时设置，多行动权重入时跳过）──
	if _is_zeus(winner):
		# 仅在从 PREPARATION 首次进入 ACTION_INPUT 时初始化行动权
		# 多行动权返回 ACTION_INPUT 时 _prev_phase == APPLYING，跳过初始化
		if _prev_phase != GamePhase.APPLYING:
			winner.action_points = 3 if _is_zeus_phase2_character(winner) else 2
			zeus_action_points_changed.emit(winner.player_id, winner.action_points)
	else:
		winner.action_points = 1

	var ready_phase := phase_id
	_action_ready_phase = ready_phase
	action_required.emit(_sole_winner_id)
	if phase_id != ready_phase:
		return

	if not winner.is_human or winner.is_ai_controlled:
		play_ai_action(winner)
	else:
		controls.schedule(winner)

func play_ai_action(winner: PlayerState) -> void:
	var decision := controls.cautious_action(winner) if winner.is_ai_controlled else _ai_controller.decide_action(winner, get_alive_players(), _distance_system)
	if not submit_action(winner.player_id, decision.action, decision.skill_index, decision.target_id, decision.get("hp_paid",0)):
		submit_action(winner.player_id, PlayerState.ActionType.CHARGE, -1, -1)

## 慈悲尖塔 buff：回生 — 行动权拥有者自己回合开始时回复 regen_per_round 点 HP
func _process_tower_regen(player: PlayerState) -> void:
	if player == null or not player.is_alive or player.regen_per_round <= 0 or player.hp <= 0:
		return
	var heal: float = min(player.regen_per_round, player.get_max_hp() - player.hp)
	if heal > 0:
		player.hp += heal
		_match_record.record_healing(player.player_id,heal)
		burn_damage_triggered.emit(player.player_id, -heal, player.hp, "回生")

## 执行胜者行动：CHARGE充能（含影分身加成）或 USE_SKILL释放技能
func _apply_actions() -> void:
	var action := _committed_skill
	_committed_skill = null
	var winner := get_player(_sole_winner_id)
	if winner == null or not winner.is_alive:
		_enter_phase(GamePhase.ELIMINATION)
		return
	if winner.knockdown_turns > 0:
		winner.pending_action = PlayerState.ActionType.CHARGE
		winner.pending_skill_index = -1
		winner.skill_target_id = -1
		winner.knockdown_consumed_this_round = true
	if winner.pending_action == PlayerState.ActionType.CHARGE:
		_apply_charge(winner)
		_finish_action(winner)
	elif action and action.actor == winner:
		_begin_skill_action(action)
	else:
		_enter_phase(GamePhase.ELIMINATION)

func _apply_charge(winner: PlayerState) -> void:
	if not _is_zeus(winner):
		# 基础1气，每个影分身额外增加1气。
		var gain: int = 1 + winner.clone_count
		if CharacterRegistry.tower_id(winner.character) == "漩涡鸣人（仙人模式）":
			gain += 1
		# ── 慈悲尖塔 buff：蓄锐每回合额外聚气 ──
		gain += winner.charge_bonus
		var before := winner.energy
		winner.add_energy(gain)
		player_charged.emit(_sole_winner_id, winner.energy)
		energy_gathered.emit(winner.player_id, winner.energy-before)
	else:
		# 宙斯被击飞或无可用行动时，聚气代表放弃本轮剩余行动。
		winner.action_points = 0
		zeus_action_points_changed.emit(winner.player_id, 0)
	var cs: PlayerMatchStats = _match_record.player_stats.get(_sole_winner_id)
	if cs:
		cs.charge_count += 1
	# 八门遁甲：聚气后自动开门
	_process_gate_open(winner)
	# 泉奈·荣耀解锁：聚气达到4时自动解锁（消耗4气；使用后需再次聚气4解锁）
	_process_glory_unlock(winner)
	# ── 宙斯·神怒：其他玩家聚气时宙斯+1气（宙斯自己不聚气）──
	if not _is_zeus(winner):
		_process_zeus_divine_wrath(winner.player_id, true, false)
	# Record charge action in replay snapshot
	if _current_snapshot:
		var alog := ActionLog.new()
		alog.actor_id = winner.player_id
		alog.action_type = PlayerState.ActionType.CHARGE
		alog.skill_name = "聚气"
		_current_snapshot.actions.append(alog)

func _begin_skill_action(action: SkillAction) -> void:
	var winner := action.actor
	var skill := action.skill
	var paid := action.pay_with_hp()
	winner.pending_hp_payment = 0
	if paid > 0:
		hp_payment_made.emit(winner.player_id,float(paid))
	if winner.energy < skill.energy_cost or winner.bell_count < skill.bell_cost:
		_enter_phase(GamePhase.ELIMINATION)
		return
	var move_name := skill.rule_name()
	if move_name == "明神门":
		winner.add_energy(2)
		player_charged.emit(winner.player_id,winner.energy)
	if move_name == "夕象" and winner.consecutive_rounds > 1:
		skill = _copy_skill_with_bonus(skill,winner.consecutive_rounds-1)
	elif move_name == "普攻":
		skill = _prepare_basic_attack(winner,skill)
	_consume_projection(winner,action.selected)
	var target: PlayerState = action.targets[0] if not action.targets.is_empty() else null
	if ActionRules.needs_target(skill) and not target:
		_enter_phase(GamePhase.ELIMINATION)
		return
	if move_name == "日影舞":
		_pay_skill_energy(winner,skill)
		_hiroari_pending = {"player_id":winner.player_id, "skill":skill}
		_hiroari_target_ids = [-1,-1,-1,-1]
		_request_hiroari_targets(winner)
		return
	action.skill = skill
	_run_ftg(winner,skill,action.targets,_resolve_skill_action.bind(action))

func _resolve_skill_action(targets: Array[PlayerState], action: SkillAction) -> void:
	action.targets = targets
	var winner := action.actor
	var skill := action.skill
	var move_name := skill.rule_name()
	var target: PlayerState = targets[0] if not targets.is_empty() else null
	if _is_zeus(winner) and move_name in ["神罚","神盾","神大罚","变异军团"]:
		_apply_zeus_action(action)
		return
	match move_name:
		"宇智波流·日晕舞":
			_pay_skill_energy(winner,skill)
			if not target:
				_record_action(winner,skill,[])
				_finish_action(winner)
				return
			_hiano_pending = {"player_id":winner.player_id, "target_id":target.player_id, "skill":skill}
			_request_hiano_interrupt(winner,target)
		"须佐能乎·斩","须佐能乎·螺旋","须佐能乎·九十九","魔法","蛙组手":
			_pay_skill_energy(winner,skill)
			_resolve_special_attack(winner,skill,target,winner.skill_target_id)
			_finish_action(winner)
		"圣剑锻造","Around Caliburn":
			_pay_skill_energy(winner,skill)
			_process_pilgrimage(winner,skill.energy_cost)
			if move_name == "圣剑锻造":
				_record_action(winner,skill,[{"target_id":target.player_id,"effect_type":SkillEffect.EffectType.SWORD_FORGE}])
				if _process_sword_forge(winner,target):
					return
			else:
				_apply_caliburn(winner,skill,target)
			_finish_action(winner)
		_:
			_continue_skill_action(winner,skill,action.targets,action.splash_targets)

## 这些技能在开窗前扣气。普通技仍由 RoundResolver 在反应结束后支付。
func _pay_skill_energy(actor: PlayerState, skill: SkillData) -> void:
	actor.energy -= skill.energy_cost
	player_charged.emit(actor.player_id,actor.energy)

func _resolve_special_attack(actor: PlayerState, skill: SkillData, victim: PlayerState, original_id: int) -> void:
	match skill.rule_name():
		"须佐能乎·斩": _process_susanoo_slash(actor,victim,skill)
		"须佐能乎·螺旋": _process_susanoo_spiral(actor,victim)
		"须佐能乎·九十九": _process_susanoo_ninety_nine(actor,victim)
		"魔法": _resolve_magic(actor,victim,skill,original_id)
		"蛙组手": _resolve_frog_strike(actor,victim,skill)

func _resolve_frog_strike(winner: PlayerState, target: PlayerState, skill: SkillData) -> void:
	var e_frog := SkillEffect.new()
	e_frog.effect_type = SkillEffect.EffectType.TRUE_DAMAGE
	e_frog.value = 2.0
	e_frog.target = SkillEffect.EffectTarget.ENEMY_SINGLE
	var res_frog := RoundResolver.apply_effect_standalone(e_frog, winner, target, _distance_system)
	var frog_logs: Array[Dictionary] = [{
		"attacker_id": winner.player_id,
		"target_id":   target.player_id,
		"effect_type": SkillEffect.EffectType.TRUE_DAMAGE,
		"value":       2.0,
		"result":      res_frog,
	}]
	_finalize_shisui_use(winner, skill, frog_logs)

func _apply_caliburn(winner: PlayerState, skill: SkillData, target: PlayerState) -> void:
	if target.shield != -1:
		target.shield = -1
		player_shielded.emit(target.player_id, -1.0)
	# 目标下次伤害x2（复用奥伯龙的 damage_double_next 字段）
	target.damage_double_next = true
	caliburn_used.emit(winner.player_id, target.player_id)
	var ac_logs: Array[Dictionary] = [{
		"attacker_id": winner.player_id,
		"target_id": target.player_id,
		"skill_name": "Around Caliburn",
		"effect_type": SkillEffect.EffectType.SHIELD,
		"value": -1.0,
		"result": {"shield_gained": -1, "shield_value":-1, "damage_double_next": true},
	}]
	skill_applied.emit(ac_logs)
	_record_action(winner, skill, ac_logs)

func _spend_zeus_point(winner: PlayerState) -> void:
	winner.action_points -= 1
	zeus_action_points_changed.emit(winner.player_id,winner.action_points)

func _apply_zeus_action(action: SkillAction) -> void:
	var winner := action.actor
	var skill := action.skill
	var targets := action.targets
	var splash_targets := action.splash_targets
	var move_name := skill.rule_name()
	if move_name == "神罚":
		var punish_logs := RoundResolver.apply_effects(winner, skill, targets, _distance_system, splash_targets)
		for entry in punish_logs:
			_emit_effect_signals(entry)
		skill_applied.emit(punish_logs)
		player_charged.emit(_sole_winner_id, winner.energy)
		_record_action(winner, skill, punish_logs)
		_process_hit_effects(winner, punish_logs)
		# 消耗1行动权
		_spend_zeus_point(winner)
		_finish_action(winner)
		return
	# 神盾：消耗1行动权获得1圣盾（0气）
	if move_name == "神盾":
		winner.shield = maxi(0,winner.shield) + 1
		player_shielded.emit(winner.player_id, 1.0)
		_spend_zeus_point(winner)
		var shield_logs: Array[Dictionary] = [{
			"attacker_id": winner.player_id,
			"target_id": winner.player_id,
			"effect_type": SkillEffect.EffectType.SHIELD,
			"value": 1.0,
			"result": {"shield_gained": 1, "shield_value":1, "total_shield":winner.shield},
		}]
		skill_applied.emit(shield_logs)
		_record_action(winner, skill, shield_logs)
		_finish_action(winner)
		return
	# 神大罚：限定技，0气0行动权，使目标HP降至1并麻痹3回合
	if move_name == "神大罚":
		var judge_target: PlayerState = targets[0] if targets.size() > 0 else null
		winner.zeus_judgement_used = true
		if not skill.skill_name in winner.limited_skills_used:
			winner.limited_skills_used.append(skill.skill_name)
		if judge_target == null:
			_record_action(winner,skill,[])
			_spend_zeus_point(winner)
			_finish_action(winner)
			return
		judge_target.hp = 1.0
		var control := RoundResolver.apply_effect_standalone(skill.effects[0], winner, judge_target, _distance_system)
		var immune: bool = control.get("counter_immune", false)
		if not immune:
			player_paralyzed.emit(judge_target.player_id, judge_target.paralyze_turns)
		var judge_logs: Array[Dictionary] = [{
			"attacker_id": winner.player_id,
			"target_id": judge_target.player_id,
			"effect_type": SkillEffect.EffectType.ZEUS_JUDGEMENT,
			"value": 3.0,
			"result": {"hp_set_to": 1, "paralyzed": 0 if immune else judge_target.paralyze_turns, "counter_immune": immune},
		}]
		skill_applied.emit(judge_logs)
		_record_action(winner, skill, judge_logs)
		# 神大罚消耗1行动权
		_spend_zeus_point(winner)
		_finish_action(winner)
		return
	# 变异军团：消耗1行动权召唤异种或克罗狄亚
	if move_name == "变异军团":
		_spend_zeus_point(winner)
		# 执行召唤
		_zeus_perform_summon(winner, skill)
		_finish_action(winner)
		return

# ── 阿尔托莉雅·卡斯特·圣剑锻造（操作阶段主动，3气）──
# 选择一名其他玩家，使其无消耗释放一次任意需耗气的技能
# 若目标无可用技能则获得3气

func _prepare_basic_attack(actor: PlayerState, skill: SkillData) -> SkillData:
	if _is_edo_hashirama(actor):
		actor.stomp_active = 2
	if _is_new_shisui(actor) and actor.phantom_count > 0:
		return _copy_skill_with_float_bonus(skill, 0.5 * actor.phantom_count)
	return skill

## 跳过、换位或闪避后，从下一个尚未响应的目标继续，最终只结算一次。
func _continue_skill_action(winner: PlayerState, skill: SkillData, targets: Array[PlayerState],
		splash_targets: Array[PlayerState], answered: Dictionary = {}) -> void:
	if _check_phantom_dodge_intercept(winner, skill, targets, answered, splash_targets).has("pending"):
		return
	for target in targets:
		splash_targets.erase(target)
	_apply_skill_effects(winner, skill, targets, splash_targets)
	_finish_action(winner)

## 普通施放与圣剑锻造共用命中后效和战报，回合推进由各自的调用方负责。
func _apply_skill_effects(winner: PlayerState, skill: SkillData, targets: Array[PlayerState],
		splash_targets: Array[PlayerState]) -> void:
	# 黑塔：记录结算前HP快照（用于砖石50%阈值判定）
	var herta_hp_before: Dictionary = {}
	if _is_herta(winner):
		for p in _players:
			if p.is_alive:
				herta_hp_before[p.player_id] = p.hp
	# 破败王者之刃：记录普攻结算前目标HP（阶段1的50%伤害依据）
	var blade_hp_before: Dictionary = {}
	if skill.rule_name() == "普攻" and _tower_has_skill(winner, "破败王者之刃"):
		for t in targets:
			blade_hp_before[t.player_id] = t.hp
	var logs := RoundResolver.apply_effects(winner, skill, targets, _distance_system, splash_targets)

	# ── 阿尔托莉雅·卡斯特·巡礼：消耗气时触发被动 ──
	# apply_effects 内部已扣除 energy_cost，此处检测并触发
	_process_pilgrimage(winner, skill.energy_cost)

	# ── 新止水·幻影瞬身：普攻命中后获得1幻影（至多3）──
	# 命中判定：普攻对目标造成了实际伤害（非无敌/护盾全挡/闪避）
	if skill.rule_name() == "普攻" and _is_new_shisui(winner) and winner.phantom_count < 3:
		var phantom_hit := false
		for entry in logs:
			var res: Dictionary = entry.get("result", {})
			if res.get("damage_dealt", 0) > 0:
				phantom_hit = true
				break
		if phantom_hit:
			winner.phantom_count += 1
			phantom_changed.emit(winner.player_id, winner.phantom_count)

	# 双龙戏珠后效：分身消失 + 与夜凯共用限定技名额
	if skill.rule_name() == "双龙戏珠":
		winner.clone_count = 0
		clone_destroyed.emit(winner.player_id)
		# 双龙戏珠与夜凯共用限定技名额
		if not "夜凯" in winner.limited_skills_used:
			winner.limited_skills_used.append("夜凯")

	# ── 波风水门·漂泊九尾处理 ──────────────────────────────
	if skill.rule_name() == "漂泊九尾":
		_process_nine_tails_release(winner,targets)

	# ── 秽土柱间·真数千手后效：本回合无敌 ─────────────────
	if skill.rule_name() == "仙法·真数千手":
		winner.invincible_turns = 1
		player_invincible.emit(winner.player_id, 1)

	# 标记造成伤害（用于钟获取）——消耗钟的技能（如砸钟）伤害不计入，防止砸钟回钟
	if skill.bell_cost <= 0:
		for entry in logs:
			if entry.get("effect_type", -1) == SkillEffect.EffectType.DAMAGE \
			or entry.get("effect_type", -1) == SkillEffect.EffectType.TRUE_DAMAGE \
			or entry.get("effect_type", -1) == SkillEffect.EffectType.FTG_MARK \
			or entry.get("effect_type", -1) == SkillEffect.EffectType.PIERCE_DAMAGE \
			or entry.get("effect_type", -1) == SkillEffect.EffectType.DEATH_SENTENCE:
				var res: Dictionary = entry.get("result", {})
				if res.get("damage_dealt", 0) > 0:
					winner.dealt_damage_this_round = true
					# ── 宙斯·神怒：其他玩家造成伤害时宙斯+1气 ──
					if not _is_zeus(winner):
						_process_zeus_divine_wrath(winner.player_id, false, true)
					break
	for entry in logs:
		_emit_effect_signals(entry)
	skill_applied.emit(logs)
	player_charged.emit(winner.player_id, winner.energy)

	# ── 泉奈·荣耀使用 ─────────────────────────────────────
	# 荣耀在准备阶段触发（行动权转移），此处仅标记"本回合已使用"防止重复
	if skill.rule_name() == "宇智波的荣耀":
		winner.glory_used_this_round = true

	# ── 卫宫·无限剑制开启 ──────────────────────────────────
	# 释放瞬间：下次猜拳必赢 + 锁定距离1以内的敌人 + 结界持续5全局回合
	if skill.rule_name() == "无限剑制":
		_start_binding_field(winner)

	# ── 黑塔被动：genjutsu 距离-1 + 送你砖石 AOE（含连锁）──
	var recorded_hits := logs
	if _is_herta(winner):
		# 连锁命中只合并到战报，不能让原技能的命中回调重复执行。
		recorded_hits = logs.duplicate()
		_process_herta_passives(winner, logs, herta_hp_before, [], recorded_hits)
	var cast := _record_action(winner, skill, recorded_hits)

	# ── 大黑塔被动：解读标记 + 格局打开（任何来源受伤都检查）──
	_process_hit_effects(winner, logs)

	# ── 尖塔敌人普攻机制：破败王者之刃 + 反馈 ──
	if skill.rule_name() == "普攻":
		var hit_target: PlayerState = null
		for entry in logs:
			if entry.get("effect_type", -1) == SkillEffect.EffectType.DAMAGE:
				var res: Dictionary = entry.get("result", {})
				if res.get("damage_dealt", 0) > 0:
					hit_target = get_player(entry.get("target_id", -1))
					break
		if hit_target != null and hit_target.is_alive:
			var bhp: float = float(blade_hp_before.get(hit_target.player_id, -1.0))
			_process_blade_of_the_fallen(winner, hit_target, bhp, cast)
			_process_fury_burst(winner, hit_target, cast)

	# ── 克罗狄亚·壳：额外给同队宙斯+1圣盾 ──
	if skill.rule_name() == "壳" and _is_clodia(winner):
		for p in _players:
			if p.is_alive and _is_zeus(p) and p.team_id == winner.team_id:
				p.shield = maxi(0,p.shield) + 1
				player_shielded.emit(p.player_id, 1.0)
				break

func _finish_action(winner: PlayerState) -> void:
	# ── 宙斯Boss行动权系统：行动后检查剩余行动权 ──
	if _is_zeus(winner) and winner.is_alive and winner.action_points > 0:
		# 还有行动权，回到行动选择阶段
		_enter_phase(GamePhase.ACTION_INPUT)
		return
	# 非宙斯或行动权耗尽：正常进入淘汰检测
	if _is_zeus(winner):
		winner.action_points = 0
	_enter_phase(GamePhase.ELIMINATION)

## 构建技能目标列表：ENEMY_ALL 取全部敌人，ENEMY_SINGLE/ALLY_OR_SELF 取指定目标
## 无法选择状态（untargetable_turns>0）的玩家不能被任何技能指定为目标
## ALLY_OR_SELF 与 ENEMY_SINGLE 一样取指定目标（attacker.skill_target_id），可指向自己/队友
func _build_skill_targets(attacker: PlayerState, skill: SkillData) -> Array[PlayerState]:
	var targets: Array[PlayerState] = []
	if skill.rule_name() == "漂泊九尾":
		return _nine_tails_targets(attacker,1)
	if ActionRules.targets_all(skill):
		# ENEMY_ALL 默认包含所有其他存活玩家（含队友）
		# 真数千手用此机制打全场，施法者自身通过技能后效无敌免疫伤害
		# 注：友伤（队友被AOE波及）是游戏设定，不排除同队
		for p in _players:
			if p.is_alive and p.hp > 0 and p.player_id != attacker.player_id:
				# 无法选择状态：不能被任何技能指定为目标（ENEMY_ALL 同样排除）
				if p.untargetable_turns > 0 or not ActionRules.in_range(attacker, skill, p, _distance_system):
					continue
				targets.append(p)
	elif ActionRules.needs_target(skill):
		var tgt := get_player(attacker.skill_target_id)
		if tgt != null and tgt.is_alive and tgt.hp > 0:
			# 无法选择状态：技能无法指定该玩家为目标
			if tgt.untargetable_turns > 0:
				return targets
			targets.append(tgt)
	return targets

## 构建溅射目标列表：取主目标周围 splash_range 距离内的其他玩家（含队友，不含自身）
## 无法选择状态（untargetable_turns>0）的玩家不被溅射波及
func _build_splash_targets(attacker: PlayerState, skill: SkillData, primary_id := -1) -> Array[PlayerState]:
	var splash_range := 1
	var has_splash   := false
	for effect in skill.effects:
		if effect.target == SkillEffect.EffectTarget.ENEMY_SPLASH:
			has_splash   = true
			splash_range = effect.splash_range
			break
	if not has_splash:
		return []

	var main_target := get_player(attacker.skill_target_id if primary_id == -1 else primary_id)
	if main_target == null:
		return []

	var splash: Array[PlayerState] = []
	for p in _players:
		if not p.is_alive or p.hp <= 0:
			continue
		if p.player_id == attacker.player_id or p.player_id == main_target.player_id:
			continue
		var dist: int = _distance_system.get_distance(main_target.player_id, p.player_id)
		if dist <= splash_range and p.untargetable_turns <= 0:
			splash.append(p)
	return splash

## 根据效果类型发射对应信号（护盾/麻痹/距离/影分身/解锁技能/失去技能/防反）
func _emit_effect_signals(entry: Dictionary) -> void:
	var res: Dictionary = entry.get("result", {})
	match entry.get("effect_type", -1):
		SkillEffect.EffectType.DAMAGE, SkillEffect.EffectType.FTG_MARK:
			if res.get("ftg_marked", false):
				ftg_mark_applied.emit(entry["target_id"], entry.get("attacker_id", -1))
			if res.get("clone_destroyed", false):
				clone_destroyed.emit(entry["target_id"])
			if res.get("counter_stance_triggered", false):
				counter_stance_triggered.emit(entry["target_id"], entry.get("attacker_id", -1))
				counter_stance_ended.emit(entry["target_id"])  # 防反触发后取消招架状态
			if res.get("uchiha_counter_triggered", false):
				uchiha_counter_triggered.emit(entry["target_id"], entry.get("attacker_id", -1))
		SkillEffect.EffectType.SHIELD:
			player_shielded.emit(entry["target_id"], res.get("shield_value", 0))
		SkillEffect.EffectType.CLONE_SHIELD:
			# 影分身的显示由技能日志和分身徽章驱动。
			pass
		SkillEffect.EffectType.PARALYZE:
			if not res.get("counter_immune", false):
				player_paralyzed.emit(entry["target_id"], res.get("turns", 0))
		SkillEffect.EffectType.KNOCKDOWN:
			if not res.get("counter_immune", false):
				player_knocked_down.emit(entry["target_id"], res.get("knockdown_turns", 0))
		SkillEffect.EffectType.CHANGE_DISTANCE:
			distance_changed.emit(
				entry.get("attacker_id", -1),
				entry["target_id"],
				res.get("new_distance", 0)
			)
		SkillEffect.EffectType.UNLOCK_SKILL:
			var sname: String = res.get("skill_name", "")
			if sname != "":
				skill_unlocked.emit(entry["target_id"], sname)
		SkillEffect.EffectType.DISABLE_SKILL:
			if not res.get("counter_immune", false):
				skill_disabled.emit(entry["target_id"], res.get("disabled_turns", 0))
		SkillEffect.EffectType.COUNTER_STANCE:
			counter_stance_entered.emit(entry["target_id"])
		SkillEffect.EffectType.TRUE_DAMAGE:
			# 真实伤害中防反触发后取消招架状态
			if res.get("counter_stance_triggered", false):
				counter_stance_triggered.emit(entry["target_id"], entry.get("attacker_id", -1))
				counter_stance_ended.emit(entry["target_id"])
			# 真实伤害日志已通过 skill_applied 信号传递，此处无需额外信号
			pass
		SkillEffect.EffectType.PIERCE_DAMAGE:
			# 穿透伤害日志通过 skill_applied 信号传递（含暴击信息）
			pass
		SkillEffect.EffectType.DEATH_SENTENCE:
			# 断罪死日志通过 skill_applied 信号传递（含7次猜拳结果）
			pass
		SkillEffect.EffectType.LOSE_SKILL:
			var lname: String = res.get("lost_skill", "")
			if lname != "":
				skill_lost.emit(entry["target_id"], lname)
		SkillEffect.EffectType.FTG_CHARGE:
			ftg_marks_changed.emit(entry["target_id"], res.get("ftg_marks", 0))
		SkillEffect.EffectType.FTG_REMOVE:
			ftg_mark_removed.emit(entry["target_id"])
		SkillEffect.EffectType.NINE_TAILS:
			pass
		SkillEffect.EffectType.UNTARGETABLE:
			# 无法选择状态：由 UI 徽章驱动显示，此处无额外信号
			pass
		SkillEffect.EffectType.GLORY_TAKEOVER:
			# 荣耀夺取：行动权转移与效果由 GameManager 准备阶段特殊处理，日志经 skill_applied 传递
			pass
		SkillEffect.EffectType.UCHIHA_STANCE:
			# 宇智波流招架：进入独立招架状态
			uchiha_stance_entered.emit(entry["target_id"])


## ── 八门遁甲处理 ──────────────────────────────────────────────────────────────
## 聚气后自动开门：每次聚气+1门，本回合+下回合无敌
## 第八门触发后：回10血 + 解锁夜凯/夕象 + 燃烧 + 狂战士，然后失去八门遁甲
func _process_gate_open(player: PlayerState) -> void:
	if CharacterRegistry.id_for(player.character) != "mightgai":
		return
	if "八门遁甲" in player.lost_skills:
		return

	player.gate_count += 1
	gate_changed.emit(player.player_id, player.gate_count)

	# 本回合+下回合无敌
	player.invincible_turns = 2
	player_invincible.emit(player.player_id, 2)

	if player.gate_count >= 8:
		# 第八门全开特效
		eighth_gate_opened.emit(player.player_id)
		# 回复10点生命（上限含塔buff：get_max_hp = 基础 + max_hp_bonus）
		var before := player.hp
		player.hp = minf(player.get_max_hp(), player.hp + 10.0)
		_match_record.record_healing(player.player_id,player.hp-before)
		# 获得燃烧和狂战士状态
		player.burning = true
		player_burning.emit(player.player_id)
		player.berserker = true
		player_berserker.emit(player.player_id)
		# 解锁夜凯/夕象/双龙戏珠（加载独立技能资源并加入解锁列表）
		var unlock_paths := [
			"res://resources/characters/skills/夜凯.tres",
			"res://resources/characters/skills/夕象.tres",
			"res://resources/characters/skills/双龙戏珠.tres",
		]
		for path in unlock_paths:
			var skill_res := load(path) as SkillData
			if skill_res and not player.unlocked_skills.has(skill_res):
				player.unlocked_skills.append(skill_res)
				skill_unlocked.emit(player.player_id, skill_res.skill_name)
		# 八门遁甲技能永久移除
		player.lost_skills.append("八门遁甲")
		skill_lost.emit(player.player_id, "八门遁甲")


## ── 宇智波泉奈：荣耀解锁 ─────────────────────────────────────────────────────
## 泉奈聚气达到4气时自动解锁荣耀（解锁不消耗气，解锁后需持有4气才能释放）
## 释放荣耀时消耗4气并清空解锁状态；需再次聚气4气重新解锁
func _process_glory_unlock(player: PlayerState) -> void:
	if player == null or not player.is_alive:
		return
	# 泉奈专属被动：只有角色技能包含"宇智波的荣耀"才处理
	if not _has_glory_skill(player):
		return
	# 已解锁则无需重复解锁
	if player.glory_unlocked:
		return
	# 达到4气：解锁荣耀（不消耗气）
	if player.energy >= 4:
		player.glory_unlocked = true
		glory_unlocked_changed.emit(player.player_id, true)
		skill_unlocked.emit(player.player_id, "宇智波的荣耀")

func _has_glory_skill(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "izuna"

## 荣耀夺取核心：在目标（回合主）的准备阶段触发
## 效果：目标本回合失去所有技能（即使其自身有无敌也生效，无敌不免疫封技）+ 对目标造成2点伤害
## 之后本回合行动权归泉奈
func _apply_glory_takeover(caster: PlayerState, target: PlayerState) -> void:
	if caster == null or target == null or not caster.is_alive or not target.is_alive:
		return
	if _available_glory(caster) == null:
		return
	# 荣耀消耗与解锁状态复位：使用后荣耀不再解锁（需重新聚气4解锁）
	caster.energy = max(0, caster.energy - 4)
	caster.glory_unlocked = false
	glory_unlocked_changed.emit(caster.player_id, false)
	# 消耗荣耀：标记本回合已使用（防同一回合重复触发）
	caster.glory_used_this_round = true

	# 效果1：目标本回合失去所有技能（封技1回合）——无视无敌/招架（通用状态）
	# 通用状态（无敌/无法选择等）依旧生效，但封技属于效果，独立于目标自身技能
	target.skill_disabled_turns = max(target.skill_disabled_turns, 1)
	skill_disabled.emit(target.player_id, target.skill_disabled_turns)
	# 目标招架状态解除（荣耀使其技能无效，招架作为技能效果不再生效）
	if target.counter_stance:
		target.counter_stance = false
		counter_stance_ended.emit(target.player_id)
	# 宇智波流招架同招架：荣耀夺取使目标本回合失去所有技能，招架不再生效
	target.uchiha_stance = false

	# 夺权和封技独立结算。无敌挡下伤害时不消耗分身或盾。
	var hit := DamageHit.new(2.0)
	if target.invincible_turns > 0 or target.nine_tails_invincible:
		hit.amount = 0.0
	else:
		hit.absorb(target)
	DamageHit.direct(target,hit.amount,caster)
	if hit.amount > 0:
		caster.dealt_damage_this_round = true
	_match_record.record_damage(caster.player_id,target.player_id,hit.amount,hit.absorbed,hit.shield_blocked())
	_on_damage_taken(caster,target,hit.amount)
	_sole_winner_id = caster.player_id
	glory_takeover.emit(caster.player_id,target.player_id,hit.amount,hit.absorbed,hit.clone_broken)


## ── 宇智波止水（须佐能）专属核心机制 ─────────────────────────────────────
func _is_shisui(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "shisui"

func _is_new_shisui(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "shisui_new"

## 判断角色是否获得过九十九（解锁/直接使用过均可，别天神触发条件）
func _has_kotoamatsukami(player: PlayerState) -> bool:
	if player == null:
		return false
	return player.has_kotoamatsukami_skill

## 获取止水角色技能资源（加载指定技能名对应的 .tres）
func _get_shisui_skill(skill_name: String) -> SkillData:
	var skill := load("res://resources/characters/skills/%s.tres" % skill_name) as SkillData
	return skill

## ── 日晕舞中断点决策：人类弹窗 / AI 自动选择 ──────────────────────────────
## 只有人类玩家需要弹窗选择中断点；AI 自动选择"不中断"或"按血线选择"
func _request_hiano_interrupt(player: PlayerState, target: PlayerState) -> void:
	if player == null or target == null:
		return
	if player.chooses_actions():
		hiano_interrupt_required.emit(player.player_id, target.player_id, 2)
	else:
		# AI 策略：目标残血时提前中断（1段后），否则不中断
		var interrupt_at: int = 0
		if target.hp <= 1.5:
			interrupt_at = 1
		elif target.hp <= 2.5:
			interrupt_at = 2
		_on_hiano_interrupt_made(player.player_id, interrupt_at)

## 日晕舞中断点决策回调（UI/网络回传，或AI自动选择后直接调用）
## interrupt_at: 0=不中断 1=1段后中断 2=2段后中断
func _on_hiano_interrupt_made(player_id: int, interrupt_at: int) -> void:
	if _hiano_pending.get("player_id", -1) != player_id:
		return
	if _current_phase != GamePhase.APPLYING:
		return
	var ctx: Dictionary = _hiano_pending
	_hiano_pending = {}
	var player := get_player(player_id)
	if player == null:
		_enter_phase(GamePhase.ELIMINATION)
		return
	var target := get_player(ctx.get("target_id", -1))
	if target == null or not target.is_alive:
		_enter_phase(GamePhase.ELIMINATION)
		return

	# 执行多段伤害（每段独立结算，目标死亡自动停止），break_after=预选中断点
	var logs := RoundResolver.apply_multi_hit_damage(player, target, 1.0, 3, _distance_system, interrupt_at, "日晕舞")
	# 记录伤害来源（last_hit_by_id）已由 apply_multi_hit_damage 内部 DAMAGE 分支记录
	for entry in logs:
		_emit_effect_signals(entry)
	skill_applied.emit(logs)
	_record_action(player, ctx.get("skill", null) as SkillData, logs)
	_process_hit_effects(player, logs)

	# 中断后衔接：若中断（1段或2段后）且气足够，立即释放【须佐能乎·九十九】（消耗2气）
	# 设计确认：中断点后立即消耗2气释放九十九；气不足则仅中断不释放
	var did_break: bool = interrupt_at > 0
	if did_break and player.energy >= 2 and target.is_alive:
		player.energy -= 2
		player_charged.emit(player.player_id, player.energy)
		_process_susanoo_ninety_nine(player, target)

	_enter_phase(GamePhase.ELIMINATION)

## 通用日志封装：为技能使用后的日志发射信号、记录行动、刷新能量
func _finalize_skill_use(winner: PlayerState, skill: SkillData, logs: Array[Dictionary]) -> void:
	# 造成伤害标记（钟获取）——砸钟等 bell_cost>0 技能伤害不计入，防止砸钟回钟
	if skill.bell_cost <= 0:
		for entry in logs:
			if entry.get("effect_type", -1) == SkillEffect.EffectType.DAMAGE \
			or entry.get("effect_type", -1) == SkillEffect.EffectType.TRUE_DAMAGE \
			or entry.get("effect_type", -1) == SkillEffect.EffectType.PIERCE_DAMAGE:
				var res: Dictionary = entry.get("result", {})
				if res.get("damage_dealt", 0) > 0:
					winner.dealt_damage_this_round = true
					break
	for entry in logs:
		_emit_effect_signals(entry)
	skill_applied.emit(logs)
	player_charged.emit(winner.player_id, winner.energy)
	_record_action(winner, skill, logs)

## ── 须佐能乎·斩：本回合无敌 + 2点延迟伤害（目标回合结束阶段结算） ──────────────
func _process_susanoo_slash(winner: PlayerState, target: PlayerState, skill: SkillData) -> void:
	# 本回合无敌（无敌持续到本回合结束，回合结束时递减）
	winner.invincible_turns = 1
	player_invincible.emit(winner.player_id, 1)
	# 解锁须佐能乎·螺旋（技能链永久解锁，跨回合可用）
	if not winner.susanoo_spiral_unlocked:
		winner.susanoo_spiral_unlocked = true
		var spiral := _get_shisui_skill("须佐能乎·螺旋")
		if spiral and not winner.unlocked_skills.has(spiral):
			winner.unlocked_skills.append(spiral)
			skill_unlocked.emit(winner.player_id, "须佐能乎·螺旋")
	if not target:
		_record_action(winner,skill,[])
		return
	# 2点伤害延迟到目标回合结束阶段结算（标准吸收链，duration=1：释放回合结束时触发）
	var damage := 2.0
	target.delayed_damages.append({ "damage": damage, "trigger_in": 1, "attacker_id": winner.player_id })
	susanoo_slash_used.emit(winner.player_id, damage)
	_record_action(winner,skill,[{"target_id":target.player_id,"effect_type":SkillEffect.EffectType.DELAYED_DAMAGE,"result":{"damage":damage}}])

## ── 须佐能乎·螺旋：3段1伤 + 本回合无敌 + 目标本回合封技 + 解锁九十九 ─────
func _process_susanoo_spiral(winner: PlayerState, target: PlayerState) -> void:
	# 本回合无敌
	winner.invincible_turns = 1
	player_invincible.emit(winner.player_id, 1)
	# 封技与三段伤害属于同一次攻击，不能先封技使招架失效。
	if target and not RoundResolver.can_counter(target):
		target.skill_disabled_turns = max(target.skill_disabled_turns, 1)
		skill_disabled.emit(target.player_id, target.skill_disabled_turns)
	# 获得过九十九（别天神触发条件；日晕舞中断不满足此条件，只有螺旋/解锁链满足）
	if not winner.has_kotoamatsukami_skill:
		winner.has_kotoamatsukami_skill = true
	# 解锁须佐能乎·九十九（技能链永久解锁，跨回合可用）
	if not winner.unlocked_skills.has(_load_shisui_skill("须佐能乎·九十九")):
		var ninety_nine := _load_shisui_skill("须佐能乎·九十九")
		if ninety_nine:
			winner.unlocked_skills.append(ninety_nine)
			skill_unlocked.emit(winner.player_id, "须佐能乎·九十九")
	# 3段1伤害（每段独立走吸收链，目标死亡自动停止）
	if not target:
		_record_action(winner,_load_shisui_skill("须佐能乎·螺旋"),[])
		return
	var logs := RoundResolver.apply_multi_hit_damage(winner, target, 1.0, 3, _distance_system, 0, "须佐能乎·螺旋")
	_finalize_shisui_use(winner, _load_shisui_skill("须佐能乎·螺旋"), logs)
	susanoo_spiral_used.emit(winner.player_id, target.player_id, logs.size())

## ── 须佐能乎·九十九：4段1 + 本回合无敌 ─────────────────────────────────
func _process_susanoo_ninety_nine(winner: PlayerState, target: PlayerState) -> void:
	# 本回合无敌
	winner.invincible_turns = 1
	player_invincible.emit(winner.player_id, 1)
	# 4段1伤害
	if not target:
		_record_action(winner,_load_shisui_skill("须佐能乎·九十九"),[])
		return
	var logs := RoundResolver.apply_multi_hit_damage(winner, target, 1.0, 4, _distance_system, 0, "须佐能乎·九十九")
	_finalize_shisui_use(winner, _load_shisui_skill("须佐能乎·九十九"), logs)
	susanoo_ninety_nine_used.emit(winner.player_id, target.player_id, logs.size())

## 仅行动后的普通离场允许夺舍，回合末和召唤物不触发。
func _can_take_over(killer: PlayerState) -> bool:
	return killer != null and killer.is_alive and killer.hp > 0 and _is_shisui(killer) \
		and _has_kotoamatsukami(killer) and not killer.kotoamatsukami_used and not killer.takeover_active

## 执行别天神夺舍：保存快照 + 完全替换为被杀者角色 + 半血 + 继承气
func _apply_kotoamatsukami_takeover(killer: PlayerState, victim: PlayerState) -> void:
	if killer == null or killer.hp <= 0 or victim == null:
		return
	killer.enter_takeover(victim)
	if _is_minato(killer):
		killer.ftg_marks = 3
	# 发射信号
	kotoamatsukami_takeover.emit(killer.player_id, victim.player_id)
	# 记录击杀者造成伤害（夺舍不改变当前击杀统计）
	killer.dealt_damage_this_round = true

## 夺舍体死亡回退：夺舍体（当前为被杀者角色）死亡后，止水回到夺舍前状态
## 在淘汰检测循环中调用：若玩家处于 takeover_active 且 hp<=0，则回退并保持存活
func _revert_takeover_if_needed(player: PlayerState) -> bool:
	if player == null or not player.takeover_active:
		return false
	if player.hp > 0:
		return false
	# 夺舍体死亡：回退到夺舍前止水状态
	player.restore_pre_takeover_snapshot()
	takeover_reverted.emit(player.player_id)
	# 回退后血量>0（快照时为存活状态），保持存活
	return true

## ── 辅助：加载止水技能资源 ───────────────────────────────────────────────
func _load_shisui_skill(skill_name: String) -> SkillData:
	return load("res://resources/characters/skills/%s.tres" % skill_name) as SkillData

## ── 新止水·别天神回溯机制 ───────────────────────────────────────────────
## 拍摄当前回合（准备阶段前）的全体玩家状态快照
## 在猜拳唯一胜者确定后、进入 PREPARATION 前调用
## 同时记录上回合的回合主ID（用于回溯可用性判断）
func _capture_round_pre_snapshot() -> void:
	# 滚动快照：当前"当前回合开始前"快照 → "上回合开始前"快照（作为回溯恢复目标）
	_prev_round_pre_snapshot = _last_round_pre_snapshot
	# 记录上回合的玩家主：_sole_winner_id 已是当前回合胜者（在 _resolve_round/_resolve_tiebreak 中先更新）
	# 因此用 _prev_winner_id（上一回合胜者，在 _start_action_input 中维护）记录"上回合是谁"
	_prev_round_winner_id = _prev_winner_id
	_last_round_pre_snapshot = BattleBacktrack.capture(self)

## 执行别天神回溯：将全体玩家状态恢复到 _prev_round_pre_snapshot（上回合开始前状态，即撤销上一回合）
## 条件：施法者为新止水，且上回合不是自己回合（在 _get_preparation_skill 已校验）
func _apply_backtrack(player: PlayerState) -> void:
	if player == null or not player.is_alive:
		return
	var snap := _prev_round_pre_snapshot
	if snap.is_empty():
		return
	BattleBacktrack.restore(self,snap)
	# 消耗1气（别天神技能消耗）——放在快照恢复之后，作为回溯的施法代价
	var skill := _get_skill_by_name(player, "别天神")
	var cost: int = skill.energy_cost if skill != null else 1
	player.energy = max(0, player.energy - cost)
	player_charged.emit(player.player_id, player.energy)
	# 清除上回合快照（已用完）
	_prev_round_pre_snapshot = {}
	# 发射信号
	backtrack_performed.emit(player.player_id, snap.get("round", 0))

## 两个分支都先登记已响应，避免跳过后准备阶段再次轮询到同一玩家。
func submit_night_curtain(pid: int, enable: bool) -> bool:
	if not _waiting_for_preparation(pid,"夜之帷幕") or _curtain_decided or pid!=_sole_winner_id:
		return false
	var player := get_player(pid)
	if player==null or not player.is_alive or not _is_oberon(player) or player.night_curtain_active:
		return false
	_prep_skill = null
	_curtain_decided = true
	if enable:
		_apply_night_curtain(player)
	_process_prep_next()
	return true

## 奥伯龙选择在本次准备阶段开启夜之帷幕。
## 获得夜幕降临状态 + 立即获得1气；本回合无法造成伤害（伤害归零，不取消夜幕）
## 夜幕持续到主动用梦之终结取消
func _apply_night_curtain(player: PlayerState) -> void:
	if player == null or not player.is_alive:
		return
	player.night_curtain_active = true
	# 立即获得1气
	player.add_energy(1)
	player_charged.emit(player.player_id, player.energy)
	night_curtain_activated.emit(player.player_id)
	print("[奥伯龙] %s 发动夜之帷幕，获得夜幕降临状态 +1气（当前气=%d）" % [player.player_name, player.energy])

## ── 奥伯龙·梦之终结：结束阶段触发 ──────────────────────────────
## 结束夜幕降临状态，选择任意玩家（含自己）使其下次伤害x2
## 人类弹窗/AI自动决策，由 submit_dream_end 回调推进
var _dream_end_pending: Dictionary = {}  # { player_id: int }

func _distance_system_contains(player_id: int) -> bool:
	return _distance_system != null and _distance_system.contains_player(player_id)

## 别天神回溯确认回调（人类玩家 UI/网络回传，use_backtrack=true=回溯 false=跳过）
func _on_backtrack_made(player_id: int, use_backtrack: bool) -> void:
	if _backtrack_pending.get("player_id", -1) != player_id:
		return
	if not _waiting_for_preparation(player_id,"别天神"):
		return
	_prep_skill = null
	_backtrack_pending = {}
	var player := get_player(player_id)
	if player == null:
		_process_prep_next()
		return
	if use_backtrack:
		_apply_backtrack(player)
	else:
		# 跳过：本次回溯机会已消耗，清空上回合快照，防止 _process_prep_next 轮询回自己时再次触发回溯弹窗
		_prev_round_pre_snapshot = {}
	# 无论回溯/跳过，继续推进准备阶段
	_process_prep_next()

## 人类玩家回溯决策提交入口（由UI/网络主机调用）
## use_backtrack=true=回溯 false=跳过
func submit_backtrack_decision(player_id: int, use_backtrack: bool) -> void:
	backtrack_made.emit(player_id, use_backtrack)

func _resolve_magic(winner: PlayerState, magic_target: PlayerState, skill: SkillData, original_id: int) -> void:
	var logs_m: Array[Dictionary] = []
	# 主目标 2 伤（解读增伤在吸收链内处理）
	if magic_target:
		var e_main := SkillEffect.new()
		e_main.effect_type = SkillEffect.EffectType.DAMAGE
		e_main.value = 2.0
		e_main.target = SkillEffect.EffectTarget.ENEMY_SINGLE
		var res_main := RoundResolver.apply_effect_standalone(e_main, winner, magic_target, _distance_system)
		logs_m.append({
			"attacker_id": winner.player_id,
			"target_id":   magic_target.player_id,
			"effect_type": SkillEffect.EffectType.DAMAGE,
			"value":       2.0,
			"result":      res_main,
		})
		_process_hit_effects(winner, logs_m)
	# AOE：所有【解】玩家各1伤（含主目标，此时主目标可能刚被标记）
	var aoe_logs_m: Array[Dictionary] = []
	for p in get_alive_players():
		if p == winner or (p.player_id == original_id and p != magic_target):
			continue
		if p.jiedu_by.is_empty():
			continue
		var e_aoe := SkillEffect.new()
		e_aoe.effect_type = SkillEffect.EffectType.DAMAGE
		e_aoe.value = 1.0
		e_aoe.target = SkillEffect.EffectTarget.ENEMY_SINGLE
		var res_aoe := RoundResolver.apply_effect_standalone(e_aoe, winner, p, _distance_system)
		aoe_logs_m.append({
			"attacker_id": winner.player_id,
			"target_id":   p.player_id,
			"effect_type": SkillEffect.EffectType.DAMAGE,
			"value":       1.0,
			"result":      res_aoe,
		})
	# AOE 伤害同样处理解读标记+格局打开（新标记的玩家被AOE打）
	_process_hit_effects(winner, aoe_logs_m)
	logs_m.append_array(aoe_logs_m)
	if magic_target:
		magic_used.emit(winner.player_id, magic_target.player_id)
	# 通用收尾：标记伤害/信号/记录
	_finalize_shisui_use(winner, skill, logs_m, true)

## ── 辅助：封装多段伤害日志的最终处理（标记伤害/信号/记录） ───────────────
func _finalize_shisui_use(winner: PlayerState, skill: SkillData, logs: Array[Dictionary], hits_processed := false) -> void:
	# 补全 skill_name（多段伤害路径可能在构造 logs 时遗漏）
	var sn: String = skill.skill_name if skill else ""
	for entry in logs:
		if not entry.has("skill_name") and sn != "":
			entry["skill_name"] = sn
	for entry in logs:
		if entry.get("effect_type", -1) == SkillEffect.EffectType.DAMAGE \
		or entry.get("effect_type", -1) == SkillEffect.EffectType.TRUE_DAMAGE \
		or entry.get("effect_type", -1) == SkillEffect.EffectType.PIERCE_DAMAGE:
			var res: Dictionary = entry.get("result", {})
			if res.get("damage_dealt", 0) > 0:
				winner.dealt_damage_this_round = true
				break
	for entry in logs:
		_emit_effect_signals(entry)
	skill_applied.emit(logs)
	player_charged.emit(winner.player_id, winner.energy)
	_record_action(winner, skill, logs)
	if not hits_processed:
		_process_hit_effects(winner,logs)

## ── 新止水·日影舞 ─────────────────────────────────────────────────────────────
## 请求日影舞4段目标选择：人类弹窗逐段选择 / AI 自动分配
func _request_hiroari_targets(player: PlayerState) -> void:
	if player == null:
		_enter_phase(GamePhase.ELIMINATION)
		return
	# 四段可以重复指定同一名敌人。
	var target_ids: Array[int] = []
	for p in get_alive_players():
		if p != player and p.untargetable_turns <= 0 and (player.team_id == 0 or p.team_id != player.team_id):
			target_ids.append(p.player_id)
	if target_ids.is_empty():
		_on_hiroari_targets_made(player.player_id, [])
		return
	if player.chooses_actions():
		# 人类玩家：弹窗逐段选择（4个目标ID，可重复）
		hiroari_targets_required.emit(player.player_id, target_ids)
	else:
		# AI：随机/按血线分配4段（优先低血量目标）
		var ai_targets: Array[int] = []
		var alive_others: Array[PlayerState] = []
		for p in get_alive_players():
			if p.player_id in target_ids:
				alive_others.append(p)
		alive_others.sort_custom(func(a, b): return a.hp < b.hp)
		for i in range(4):
			if alive_others.size() > 0:
				ai_targets.append(alive_others[0].player_id)
		_on_hiroari_targets_made(player.player_id, ai_targets)

## 日影舞目标选择回调（UI/网络回传，targets 为4个目标ID数组）
func _on_hiroari_targets_made(player_id: int, targets: Array[int]) -> void:
	if _hiroari_pending.get("player_id", -1) != player_id:
		return
	if _current_phase != GamePhase.APPLYING:
		return
	var ctx: Dictionary = _hiroari_pending
	_hiroari_pending = {}
	var player := get_player(player_id)
	if player == null:
		_enter_phase(GamePhase.ELIMINATION)
		return
	var skill: SkillData = ctx.skill
	if player.phantom_count < skill.phantom_cost:
		_enter_phase(GamePhase.ELIMINATION)
		return
	player.phantom_count -= skill.phantom_cost
	phantom_changed.emit(player.player_id, player.phantom_count)
	var victims: Array[PlayerState] = []
	for id in targets.slice(0,4):
		var victim := get_player(id)
		if victim:
			victims.append(victim)
	_run_ftg(player,skill,victims.duplicate(),_resolve_hiroari.bind(player,skill,victims))

func _resolve_hiroari(targets: Array[PlayerState], player: PlayerState, skill: SkillData,
		original: Array[PlayerState]) -> void:
	var evaded := original.filter(func(p): return p not in targets)
	# 逐段结算4段（每段2伤，每段独立指定目标，可重复；目标死亡顺延到下一存活玩家）
	var logs: Array[Dictionary] = []
	var resolved: Array[int] = []
	for victim in targets:
		var target := victim
		if not _dance_target(player,target):
			target = _next_dance_target(player,victim.player_id,evaded)
		if not target:
			break
		resolved.append(target.player_id)
		var e := SkillEffect.new()
		e.effect_type = SkillEffect.EffectType.DAMAGE
		e.value = 2.0
		e.target = SkillEffect.EffectTarget.ENEMY_SINGLE
		var res := RoundResolver.apply_effect_standalone(e, player, target, _distance_system)
		logs.append({
			"attacker_id": player.player_id,
			"target_id":   target.player_id,
			"effect_type": SkillEffect.EffectType.DAMAGE,
			"value":       2.0,
			"result":      res,
		})
	hiroari_used.emit(player.player_id, resolved)
	# 最终处理（标记伤害/信号/记录）
	_finalize_shisui_use(player,skill,logs)
	# 进入淘汰检测（日影舞为异步回调，需手动推进阶段）
	_enter_phase(GamePhase.ELIMINATION)

## 人类玩家日影舞目标选择提交入口（由UI/网络主机调用）
## 每段独立选择，可以重复。
func submit_hiroari_targets(player_id: int, targets: Array[int]) -> void:
	hiroari_targets_made.emit(player_id, targets)

## 人类玩家日晕舞中断点提交入口（由UI/网络主机调用）
## interrupt_at: 0=不中断 1=1段后中断 2=2段后中断
func submit_hiano_interrupt(player_id: int, interrupt_at: int) -> void:
	hiano_interrupt_made.emit(player_id, interrupt_at)

func _dance_target(caster: PlayerState, target: PlayerState) -> bool:
	return target != null and target != caster and target.is_alive and target.hp > 0 \
			and target.untargetable_turns <= 0 and (caster.team_id == 0 or caster.team_id != target.team_id)

func _next_dance_target(caster: PlayerState, after_id: int, evaded: Array[PlayerState]) -> PlayerState:
	var order := _distance_system._seat_order
	var start := order.find(after_id)
	if start < 0:
		start = order.find(caster.player_id)
	for i in range(1, order.size()+1):
		var target := get_player(order[posmod(start-i,order.size())])
		if target not in evaded and _dance_target(caster,target):
			return target
	return null

## ── 燃烧/狂战士结算（END_PHASE中调用）──────────────────────────────────────────
## 燃烧：每回合结束失去1血（HP>1保护）
## 狂战士：本回合受过伤害则额外失去1血（可致死）
## 奥伯龙·梦之终结：被标记玩家受到的燃烧/狂战士伤害也x2（触发后清除标记）
func _process_burn_and_berserker() -> void:
	for player in _players:
		if not player.is_alive:
			continue
		if player.burning and player.hp > 1:
			_apply_self_loss(player,"燃烧")
		if player.berserker and player.took_damage_this_round and player.hp > 0:
			_apply_self_loss(player,"狂战士")

func _apply_self_loss(player: PlayerState, reason: String) -> void:
	var damage := 2.0 if player.damage_double_next else 1.0
	if reason == "燃烧":
		damage = minf(damage, player.hp - 1.0)
	player.damage_double_next = false
	DamageHit.lose_hp(player,damage,reason)
	_match_record.record_damage(-1,player.player_id,damage)
	burn_damage_triggered.emit(player.player_id,damage,player.hp,reason)


## 慈悲尖塔死亡保护：免死金牌（免疫致命伤，保留1血）→ 涅槃（半血重生）
## 两者均为一次性被动；返回 true 表示已触发保护（该玩家不淘汰）
func _try_tower_death_protection(player: PlayerState) -> bool:
	if not _is_tower_mode or player == null or not player.is_alive or player.hp > 0:
		return false
	# 免死金牌优先：免疫一次致命伤害，血量保留为1（不死亡）
	if player.immortal_medal:
		player.immortal_medal = false
		player.hp = 1.0
		# 立即将玩家移出距离系统？不需要：死亡保护未淘汰，保持在场
		tower_blessing_triggered.emit(player.player_id, "免死金牌")
		print("[塔] %s 触发免死金牌，保留1血存活" % player.player_name)
		return true
	# 涅槃：以半血重生
	if player.niepan_active:
		player.niepan_active = false
		player.hp = player.get_max_hp() * 0.5
		tower_blessing_triggered.emit(player.player_id, "涅槃")
		print("[塔] %s 触发涅槃，半血复活（%.1f）" % [player.player_name, player.hp])
		return true
	return false

## 检测淘汰：HP<=0的玩家标记死亡、从距离系统移除、发射淘汰信号
## 别天神夺舍：止水击杀时若满足条件触发弹窗/自动夺舍；夺舍体死亡时回退到夺舍前状态
func _check_elimination(defeated: Array = []) -> void:
	if _current_phase == GamePhase.GAME_OVER or not _koto_pending.is_empty():
		return
	# 按本次结算开始时的生命判断双亡，避免先处理的保命祝福改变另一席的夺舍资格。
	if defeated.is_empty():
		for player in _players:
			if player.is_alive and player.hp <= 0:
				defeated.append(player.player_id)
	if _resolve_defeats(false, defeated):
		_enter_phase(GamePhase.GAME_OVER if _outcome().finished else GamePhase.END_PHASE)

## 统一离场顺序。返回 false 表示后续推进已交给夺舍确认回调，包括信号内立即响应的情况。
func _resolve_defeats(round_end: bool, defeated: Array = []) -> bool:
	# 回合末若召唤爆炸波及排在前面的宙斯，按原顺序再查一次。
	for _pass in (2 if round_end else 1):
		var exploded := false
		for player in _players:
			if not player.is_alive or player.hp > 0:
				continue
			if _try_tower_death_protection(player) or _revert_takeover_if_needed(player):
				continue
			var reason := player.fatal_damage_source if player.fatal_damage_source else "HP归零"
			if _is_mutant(player) or _is_clodia(player):
				_process_zeus_summon_explosion(player)
				exploded = true
				if not round_end:
					reason = "召唤物死亡"
			elif _is_zeus(player) and not player.is_zeus_phase2:
				_zeus_start_phase_transition(player)
				continue
			elif not round_end:
				var killer := get_player(player.last_hit_by_id)
				if _can_take_over(killer) and killer.player_id not in defeated:
					if killer.chooses_actions():
						_koto_pending = {"player_id":killer.player_id,"target_id":player.player_id,"defeated":defeated}
						killer.koto_awaiting_confirm = true
						kotoamatsukami_required.emit(killer.player_id,player.player_id)
						return false
					_apply_kotoamatsukami_takeover(killer,player)
					reason = "HP归零"
			_eliminate_player(player,reason,round_end)
		if not exploded:
			break
	return true

func _eliminate_player(player: PlayerState, reason: String, round_end: bool) -> void:
	player.is_alive = false
	_distance_system.remove_player(player.player_id)
	# 行动后监听方先看到离场，回合末监听方还会看到已写入的统计。
	if not round_end:
		player_eliminated.emit(player.player_id)
	var stats: PlayerMatchStats = _match_record.player_stats.get(player.player_id)
	if stats:
		stats.elimination_round = _current_round_number
		stats.elimination_reason = reason
	if round_end:
		player_eliminated.emit(player.player_id)

func _outcome() -> BattleOutcome:
	var stop_on_loss := not _is_network_game and not _is_tower_mode and not allow_watch
	return BattleOutcome.evaluate(_players,stop_on_loss,_match_record.stopped_early)

## 别天神夺舍确认回调（人类玩家 UI/网络回传，takeover=true=夺舍 false=放弃）
func _on_kotoamatsukami_made(player_id: int, takeover: bool) -> void:
	if _koto_pending.get("player_id", -1) != player_id:
		return
	var ctx: Dictionary = _koto_pending
	_koto_pending = {}
	var killer := get_player(ctx.get("player_id", -1))
	var victim := get_player(ctx.get("target_id", -1))
	if killer == null or victim == null:
		return
	if killer.koto_awaiting_confirm:
		killer.koto_awaiting_confirm = false
	if takeover and _can_take_over(killer):
		_apply_kotoamatsukami_takeover(killer, victim)
	_eliminate_player(victim,"HP归零",false)
	# 继续淘汰检测（可能因人类死亡结束游戏）
	_check_elimination(ctx.get("defeated",[]))

## ── END_PHASE（钟结算+招架决策）─────────────────────────────────────────────────
## 回合结束前处理：1.造成伤害者获得钟 2.有钟玩家决定是否招架 3.燃烧/狂战士结算
func _process_end_phase() -> void:
	# 1. 本回合造成伤害的玩家获得钟
	for player in _players:
		if player.is_alive and player.dealt_damage_this_round and player.bell_count >= 0:
			# 只给有钟机制的角色（通过角色id或技能判断）
			if _has_bell_mechanic(player):
				player.bell_count += 1
				bell_gained.emit(player.player_id, player.bell_count)
	# 2. 燃烧/狂战士结算
	_process_burn_and_berserker()
	_process_dream_end()

## ── 阿尔托莉雅·卡斯特·湖之加护：结束阶段入口 ──────────────────
## 遍历存活玩家，找到卡斯特且为本回合胜者时触发
func _process_lake_blessing_phase() -> void:
	var caster := get_player(_sole_winner_id)
	if caster and caster.is_alive and _is_caster(caster) and _process_lake_blessing(caster):
		return
	_process_bell_decisions()

## 有提示时由应答入口接手后续流程，即使在发信号的同一调用栈内已经答复。
func _process_dream_end() -> void:
	for p in _players:
		if not p.is_alive or not _is_oberon(p) or not p.night_curtain_active:
			continue
		if p.chooses_actions():
			_dream_end_pending = {"player_id":p.player_id}
			var ids: Array[int] = []
			for target in get_alive_players():
				ids.append(target.player_id)
			dream_end_required.emit(p.player_id,ids)
			return
		var chosen := _ai_controller.decide_dream_end_target(p,get_alive_players())
		_apply_dream_end(p,chosen if chosen else p)
		break
	_process_lake_blessing_phase()

## 执行梦之终结：取消夜幕 + 标记目标下次伤害x2
func _apply_dream_end(caster: PlayerState, target: PlayerState) -> void:
	caster.night_curtain_active = false
	target.damage_double_next = true
	dream_end_used.emit(caster.player_id, target.player_id)
	print("[奥伯龙] %s 发动梦之终结，结束夜幕，%s 下次伤害x2" % [caster.player_name, target.player_name])

## 人类玩家梦之终结决策回调（由UI调用）
func submit_dream_end(caster_id: int, target_id: int) -> void:
	if _current_phase != GamePhase.END_PHASE:
		return
	if _dream_end_pending.get("player_id", -1) != caster_id:
		return
	_dream_end_pending = {}
	var caster := get_player(caster_id)
	var target := get_player(target_id)
	if caster and target:
		_apply_dream_end(caster,target)
	_process_lake_blessing_phase()

## 检查角色是否拥有钟机制（有招架或砸钟技能）
func _has_bell_mechanic(player: PlayerState) -> bool:
	for skill in player.character.skills:
		if skill.bell_cost > 0:
			return true
	return false

## 处理招架决策：仅询问本回合行动权拥有者（_sole_winner_id）
## 招架是"赢得猜拳获得行动权"的玩家回合结束时的主动技能
func _process_bell_decisions() -> void:
	_bell_decision_players.clear()
	_bell_decision_index = 0
	var winner := get_player(_sole_winner_id)
	if winner == null or not winner.is_alive or winner.bell_count <= 0 or not _has_bell_mechanic(winner):
		_enter_phase(GamePhase.ROUND_END)
		return
	_bell_decision_players.append(winner)
	_process_next_bell_decision()

## 递归处理招架决策：处理队列中 index 位置的玩家，完成后推进到下一位
func _process_next_bell_decision() -> void:
	if _bell_decision_index >= _bell_decision_players.size():
		_enter_phase(GamePhase.ROUND_END)
		return
	var player := _bell_decision_players[_bell_decision_index]
	if not player.is_alive or player.bell_count <= 0:
		_bell_decision_index += 1
		_process_next_bell_decision()
		return
	if player.chooses_actions():
		# 人类玩家：发射信号等待UI确认，提交后由 _on_bell_decision_made 推进
		end_phase_bell_decision_required.emit(player.player_id, player.bell_count)
	else:
		# AI决策
		_bell_decision_index += 1
		var use_bell := _ai_controller.decide_bell_action(player, get_alive_players())
		if use_bell:
			player.bell_count -= 1
			player.counter_stance = true
			counter_stance_entered.emit(player.player_id)
		_process_next_bell_decision()

## 招架决策回调：UI/网络提交后推进队列到下一位玩家
func _on_bell_decision_made(_player_id: int, _use_bell: bool) -> void:
	if _current_phase != GamePhase.END_PHASE:
		return
	_process_next_bell_decision()

## 人类玩家招架决策回调（由UI调用）
func submit_bell_decision(player_id: int, use_bell: bool) -> void:
	if _current_phase != GamePhase.END_PHASE or _bell_decision_index >= _bell_decision_players.size():
		return
	if _bell_decision_players[_bell_decision_index].player_id != player_id:
		return
	var player := get_player(player_id)
	if player == null or not player.is_alive:
		return
	_bell_decision_index += 1
	if use_bell and player.bell_count > 0:
		player.bell_count -= 1
		player.counter_stance = true
		counter_stance_entered.emit(player.player_id)
	end_phase_bell_decision_made.emit(player_id, use_bell)

## 回合末招架与分身、护盾互斥。延迟伤害与九尾分别决定能否反击以及何时发分身信号。
func _defend_round_end_hit(target: PlayerState, damage: float, counter_target: PlayerState) -> DamageHit:
	var hit := DamageHit.new(damage)
	if not RoundResolver.can_counter(target):
		hit.absorb(target)
		return hit
	hit.amount = DamageHit.parried(damage)
	target.add_energy(1)
	if counter_target:
		var reflected := DamageHit.counter(target,counter_target)
		_match_record.record_damage(target.player_id,counter_target.player_id,reflected)
		_on_damage_taken(target,counter_target,reflected)
		counter_stance_triggered.emit(target.player_id,counter_target.player_id)
	target.counter_stance = false
	counter_stance_ended.emit(target.player_id)
	return hit

## 回合收尾：触发延迟伤害、九尾阶段推进、再次检测淘汰、减麻痹计数、重置回合数据
func _end_round() -> void:
	# 触发延迟伤害
	_process_delayed_damages()
	# 九尾阶段推进（阶段2/3在回合结束时触发）
	_process_nine_tails_progress(_finish_round)

func _finish_round() -> void:
	_resolve_defeats(true)
	if _outcome().finished:
		for player in _players:
			player.reset_round_data()
		_enter_phase(GamePhase.GAME_OVER)
		return
	if _current_snapshot and _current_snapshot.round_number==_current_round_number:
		_capture_player_states(_current_snapshot)
	# 正常进入下一回合
	for player in _players:
		if player.paralyze_turns > 0 and player.player_id in _paralyzed_this_round:
			player.paralyze_turns -= 1
			if player.paralyze_turns == 0:
				player_paralyzed.emit(player.player_id, 0)
		# 减少失去技能回合数
		if player.skill_disabled_turns > 0:
			player.skill_disabled_turns -= 1
			if player.skill_disabled_turns == 0:
				skill_disabled.emit(player.player_id, 0)
		# 减少击飞回合数（每回合结束所有被击飞角色统一递减，但本回合新施加的不递减）
		if player.knockdown_turns > 0 and not player.knockdown_applied_this_round:
			player.knockdown_turns -= 1
			if player.knockdown_turns == 0:
				player_knocked_down.emit(player.player_id, 0)
		# 无敌回合递减
		if player.invincible_turns > 0:
			player.invincible_turns -= 1
		# 跺脚激活回合递减
		if player.stomp_active > 0:
			player.stomp_active -= 1
		# 卫宫·无限剑制结界回合递减（全局回合结束）
		if player.binding_field_turns > 0:
			player.binding_field_turns -= 1
			if player.binding_field_turns == 0:
				player.binding_field_targets.clear()
				player.binding_field_skills.clear()
				binding_field_ended.emit(player.player_id)
		player.reset_round_data()
	_odd_even_active = false
	_odd_even_done_this_round = false
	_rps_participants.clear()
	_enter_phase(GamePhase.GESTURE_INPUT)

## 处理延迟伤害队列：每回合结束时 tick 倒计时，触发的伤害执行吸收链
func _process_delayed_damages() -> void:
	for player in get_alive_players():
		var triggered: Array[Dictionary] = []
		for entry in player.delayed_damages:
			entry["trigger_in"] -= 1
			if entry["trigger_in"] <= 0:
				triggered.append(entry)
		for entry in triggered:
			player.delayed_damages.erase(entry)
			_apply_delayed_damage(player, entry["damage"], entry.get("attacker_id", -1))

## 延迟与九尾共用普通增伤、减伤、吸血和受击后效，保留回合末招架独立于盾的顺序。
func _apply_late_hit(target: PlayerState, damage: float, attacker: PlayerState, reason: String) -> float:
	if target.hp <= 0 or target.invincible_turns > 0 or target.nine_tails_invincible:
		return 0.0
	if target.immune_next_attack:
		target.immune_next_attack = false
		immune_next_attack_triggered.emit(target.player_id)
		return 0.0
	var source_id := attacker.player_id if attacker else -1
	if attacker:
		damage += RoundResolver.agent_bonus(attacker,target) + RoundResolver.jiedu_bonus(attacker,target)
		if RoundResolver.is_xiye(attacker):
			damage *= RoundResolver.phase_sword_pre_apply(attacker,damage).multiplier
			damage *= RoundResolver.crit_check(attacker).multiplier
		damage += attacker.damage_bonus_basic
		if attacker.is_alive and attacker.damage_double_next:
			damage *= 2.0
			attacker.damage_double_next = false
		if attacker.night_curtain_active:
			damage = 0
	var counter_target := attacker if attacker and attacker.is_alive and attacker.hp > 0 else null
	var hit := _defend_round_end_hit(target,damage,counter_target)
	hit.amount = maxf(0.0,hit.amount-target.damage_reduction)
	DamageHit.lose_hp(target,hit.amount,reason,source_id)
	if hit.amount > 0:
		target.took_damage_this_round = true
		target.last_hit_by_id = source_id
		if target.hp <= 0 and RoundResolver.is_xiye(attacker):
			attacker.can_crit_next = true
		_match_record.record_healing(source_id,RoundResolver.apply_lifesteal(attacker,hit.amount))
		_on_damage_taken(attacker,target,hit.amount)
	_match_record.record_damage(source_id,target.player_id,hit.amount,hit.incoming-hit.amount,hit.shield_blocked())
	if hit.clone_broken:
		clone_destroyed.emit(target.player_id)
	return hit.amount

func _apply_delayed_damage(player: PlayerState, damage: float, attacker_id: int = -1) -> void:
	if player.hp <= 0:
		return
	var dealt := _apply_late_hit(player,damage,get_player(attacker_id),"延迟伤害")
	delayed_damage_triggered.emit(player.player_id, dealt, player.hp)

func finish_watching(pid: int) -> void:
	var p := get_player(pid)
	if not allow_watch or not p or not p.is_human or p.is_alive or _current_phase in [GamePhase.GAME_OVER,GamePhase.SETUP]:
		return
	_match_record.stopped_early = true
	_resolve_timer.stop()
	_enter_phase(GamePhase.GAME_OVER)

## 结束游戏：填充 MatchRecord 最终数据，发射 game_over 信号
func _finish_game() -> void:
	var result := _outcome()
	var winner_id := result.winner_id
	_match_record.winning_team_id = result.winning_team_id
	if _current_snapshot and _current_snapshot.round_number==_current_round_number:
		_capture_player_states(_current_snapshot)
	_match_record.total_rounds = _current_round_number
	_match_record.winner_id = winner_id
	for p in _players:
		var stats: PlayerMatchStats = _match_record.player_stats.get(p.player_id)
		if stats:
			stats.final_hp = p.hp
			for s in p.unlocked_skills:
				stats.unlocked_skills.append(s.skill_name)
	game_over.emit(winner_id, _match_record)

## ── 数据收集 ──────────────────────────────────────────────────────────────────
## 初始化对局记录：为每位玩家创建空的 PlayerMatchStats
func _init_match_record() -> void:
	_match_record = MatchRecord.new()
	for p in _players:
		var stats := PlayerMatchStats.new()
		stats.player_id = p.player_id
		stats.team_id = p.team_id
		stats.player_name = p.player_name
		stats.character = p.character
		stats.is_human = p.is_human
		stats.max_hp = p.get_max_hp()
		_match_record.player_stats[p.player_id] = stats

## 记录回合快照：新建 RoundSnapshot 并填充手势、胜负、玩家状态
func _record_round_snapshot(result: Dictionary) -> void:
	var snap := RoundSnapshot.new()
	snap.round_number = _current_round_number
	for player in _players:
		if player.is_alive:
			snap.gestures[player.player_id] = player.current_gesture
	snap.winners.assign(result.get("winners", []))
	if not result.get("is_draw", false):
		for id in snap.gestures:
			if not snap.winners.has(int(id)):
				snap.losers.append(int(id))
	snap.is_draw = result.get("is_draw", false)
	_capture_player_states(snap)
	_match_record.round_snapshots.append(snap)
	_current_snapshot = snap

func _capture_player_states(snap: RoundSnapshot) -> void:
	snap.player_states_after.clear()
	for player in _players:
		snap.player_states_after.append(PlayerStateSnapshot.from_player(player))
		var stats: PlayerMatchStats = _match_record.player_stats.get(player.player_id)
		if stats and not player.takeover_active:
			stats.max_hp = player.get_max_hp()

func _record_action(winner: PlayerState, skill: SkillData, logs: Array[Dictionary]) -> MatchRecord.SkillEntry:
	return _match_record.record_skill(winner,skill,logs,_current_round_number,_current_snapshot,get_player)

## ── 公开方法 ───────────────────────────────────────────────────────────────────
## 提交手势（由UI调用）：仅在 GESTURE_INPUT 阶段有效，全部提交后自动进入结算
# 立即处理所有待提交的 AI 手势（跳过 timer 延时）
func _flush_pending_ai_gestures() -> void:
	if _current_phase != GamePhase.GESTURE_INPUT:
		return
	for p in _players:
		if p.is_alive and (not p.is_human or p.is_ai_controlled) and p.current_gesture == PlayerState.Gesture.NONE:
			# 非RPS参与方跳过
			if not _rps_participants.has(p.player_id):
				continue
			var g := _ai_controller.decide_gesture(p)
			p.current_gesture = g
			gesture_submitted.emit(p.player_id, g)
	if _all_gestures_submitted():
		_enter_phase(GamePhase.RESOLVING)

func submit_gesture(player_id: int, gesture: PlayerState.Gesture) -> void:
	if _current_phase != GamePhase.GESTURE_INPUT or not _rps_participants.has(player_id):
		return
	var player := get_player(player_id)
	if player == null or not player.is_alive or player.current_gesture != PlayerState.Gesture.NONE:
		return
	if gesture not in [PlayerState.Gesture.ROCK, PlayerState.Gesture.SCISSORS, PlayerState.Gesture.PAPER]:
		return
	player.current_gesture = gesture
	gesture_submitted.emit(player_id, gesture)
	if _all_gestures_submitted():
		_enter_phase(GamePhase.RESOLVING)
	elif player.is_human:
		_flush_pending_ai_gestures()

## 提交加赛手势：仅在 TIEBREAK_INPUT 阶段有效，仅加赛候选玩家可提交
func _flush_pending_ai_tiebreak_gestures() -> void:
	if _current_phase != GamePhase.TIEBREAK_INPUT:
		return
	for tid in _tiebreak_candidates:
		var p := get_player(tid)
		if p != null and p.is_alive and (not p.is_human or p.is_ai_controlled) and p.current_gesture == PlayerState.Gesture.NONE:
			var g := _ai_controller.decide_gesture(p)
			p.current_gesture = g
			gesture_submitted.emit(p.player_id, g)
	if _all_tiebreak_gestures_submitted():
		_enter_phase(GamePhase.TIEBREAK_RESOLVING)

func submit_tiebreak_gesture(player_id: int, gesture: PlayerState.Gesture) -> void:
	if _current_phase != GamePhase.TIEBREAK_INPUT:
		return
	if not _tiebreak_candidates.has(player_id):
		return
	var player := get_player(player_id)
	if player == null or not player.is_alive or player.current_gesture != PlayerState.Gesture.NONE:
		return
	if gesture not in [PlayerState.Gesture.ROCK, PlayerState.Gesture.SCISSORS, PlayerState.Gesture.PAPER]:
		return
	player.current_gesture = gesture
	gesture_submitted.emit(player_id, gesture)
	if _all_tiebreak_gestures_submitted():
		_enter_phase(GamePhase.TIEBREAK_RESOLVING)
	elif player.is_human:
		_flush_pending_ai_tiebreak_gestures()

## 提交荣耀释放决策（由UI调用）：人类泉奈在准备阶段选择是否释放荣耀
func submit_glory_decision(player_id: int, use_glory: bool) -> void:
	if not _waiting_for_preparation(player_id,"宇智波的荣耀"):
		return
	_prep_skill = null
	var player := get_player(player_id)
	if player == null or not player.is_alive:
		return
	if use_glory:
		var target := get_player(_sole_winner_id)
		if target == null or not target.is_alive:
			_process_prep_next()
			return
		_apply_glory_takeover(player, target)
	else:
		player.glory_used_this_round = true
	_process_prep_next()

## 提交行动选择（由UI调用）：仅在 ACTION_INPUT 阶段有效，立即进入 APPLYING
func submit_action(player_id: int, action: PlayerState.ActionType, skill_index: int, target_id: int, hp_paid: int = 0) -> bool:
	if _current_phase != GamePhase.ACTION_INPUT or _action_ready_phase != phase_id or player_id != _sole_winner_id:
		return false
	var player := get_player(player_id)
	if player == null or not player.is_alive:
		return false
	if player.knockdown_turns > 0 and action == PlayerState.ActionType.USE_SKILL:
		action = PlayerState.ActionType.CHARGE
		hp_paid = 0
	var selected: SkillData
	var skill: SkillData
	if action == PlayerState.ActionType.USE_SKILL:
		var skills := player.get_all_skills()
		if skill_index < 0 or skill_index >= skills.size():
			return false
		selected = skills[skill_index]
		skill = ActionRules.effective(player,selected)
		if hp_paid != ActionRules.hp_cost(player,skill) or not ActionRules.valid_choice(player,skill,get_player(target_id),get_alive_players(),_distance_system):
			return false
	elif action != PlayerState.ActionType.CHARGE or hp_paid != 0:
		return false
	player.pending_action = action
	player.pending_skill_index = skill_index
	player.skill_target_id = target_id
	player.pending_hp_payment = hp_paid
	if skill:
		# 阶段监听者可能同步更改技能列表，发布阶段之前锁定本次出手。
		_committed_skill = SkillAction.new(player,selected,skill,_build_skill_targets(player,skill),
			_build_splash_targets(player,skill),hp_paid)
	_enter_phase(GamePhase.APPLYING)
	return true

## 获取所有存活玩家的数组
func get_alive_players() -> Array[PlayerState]:
	var result: Array[PlayerState] = []
	for player in _players:
		if player.is_alive:
			result.append(player)
	return result

## 根据ID获取玩家状态，不存在返回 null
func get_player(player_id: int) -> PlayerState:
	for player in _players:
		if player.player_id == player_id:
			return player
	return null

## 获取两玩家间的环形距离（委托给 DistanceSystem）
func get_distance(from_id: int, to_id: int) -> int:
	return _distance_system.get_distance(from_id, to_id)

## 在角色的所有技能（含解锁技能）中按名称查找
func _get_skill_by_name(player: PlayerState, skill_name: String) -> SkillData:
	for skill in player.character.skills:
		if skill.rule_name() == skill_name:
			return skill
	for skill in player.unlocked_skills:
		if skill.rule_name() == skill_name:
			return skill
	return null

## 创建技能副本，对第一个DAMAGE/TRUE_DAMAGE效果的value叠加bonus
## 用于夕象连续回合增伤（不修改原始资源）
func _copy_skill_with_bonus(skill: SkillData, bonus: int) -> SkillData:
	return skill.with_damage_bonus(bonus)

## 创建技能副本，对第一个DAMAGE/TRUE_DAMAGE效果的value叠加浮点bonus
## 用于新止水·幻影瞬身普攻增伤（每个幻影+0.5，不修改原始资源）
func _copy_skill_with_float_bonus(skill: SkillData, bonus: float) -> SkillData:
	return skill.with_damage_bonus(bonus)

## ── 波风水门辅助方法 ──────────────────────────────────────────────────────────
func _is_minato(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "minato"

## ── 秽土柱间辅助方法 ──────────────────────────────────────────────────────────
func _is_edo_hashirama(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "edohashirama"

## ── 黑塔辅助方法与被动处理 ──────────────────────────────────────────────
func _is_herta(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "herta"

func _is_oberon(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "oberon"

func _is_caster(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.id_for(player.character) == "caster"

## ── 阿尔托莉雅·卡斯特·巡礼：消耗气时触发被动 ─────────────────────
## 每次消耗气（energy_cost > 0 的技能释放）时触发：
## 1. 获得一个圣盾（shield=-1 全挡护盾，不可叠加）
## 2. pilgrimage_count +1，累计4次后解锁圣剑锻造并移除巡礼
## cost: 本次技能消耗的气量（仅当 > 0 时触发）
func _process_pilgrimage(player: PlayerState, cost: int) -> void:
	if player == null or not player.is_alive:
		return
	if not _is_caster(player):
		return
	if cost <= 0:
		return
	if player.sword_forge_unlocked:
		return  # 巡礼已升级，不再触发
	# 1. 获得圣盾（全挡护盾，不可叠加：已有护盾时不覆盖）
	if player.shield == 0:
		player.shield = -1
		pilgrimage_shield_gained.emit(player.player_id)
	# 2. 累计计数 + 升级检查
	player.pilgrimage_count += 1
	if player.pilgrimage_count >= 4 and not player.sword_forge_unlocked:
		player.sword_forge_unlocked = true
		sword_forge_unlocked_signal.emit(player.player_id)
		print("[卡斯特] %s 巡礼累计4次，升级为圣剑锻造！" % player.player_name)

## ── 阿尔托莉雅·卡斯特·圣剑锻造 ─────────────────────────────────
## 使目标无消耗释放一次任意需耗气的技能（无视释放条件）
## 卡斯特决定技能和目标，被指定角色负责施放。
func _process_sword_forge(caster: PlayerState, target: PlayerState) -> bool:
	if caster == null or target == null:
		return false
	# 收集目标可用的技能（需耗气的非被动技，排除招架/限定技已用/巡礼/湖之加护等被动标记）
	var target_skills: Array[SkillData] = []
	for s in target.get_all_skills():
		if s.is_passive:
			continue
		if s.energy_cost <= 0:
			continue  # 只选需耗气的技能
		if s.bell_cost > 0:
			continue  # 忽略需消耗钟的技能
		if s.rule_name() in ["圣剑锻造","投影"]:
			continue
		if ActionRules.needs_target(s) and not get_alive_players().any(func(p): return ActionRules.target_issue(target,s,p,_distance_system,true).is_empty()):
			continue
		target_skills.append(s)

	if target_skills.is_empty():
		# 目标无可用技能：获得3气
		target.add_energy(3)
		player_charged.emit(target.player_id, target.energy)
		sword_forge_fallback.emit(caster.player_id, target.player_id)
		print("[卡斯特] %s 圣剑锻造→%s 无可用技能，%s获得3气" % [caster.player_name, target.player_name, target.player_name])
		return false

	_sword_forge_pending = {
		"caster_id": caster.player_id,
		"target_id": target.player_id,
		"target_skills": target_skills,
	}
	if caster.chooses_actions():
		var skill_names: Array[String] = []
		for s in target_skills:
			skill_names.append(s.skill_name)
		# 同一列表中有攻击和支援技，选择技能后再按阵营过滤。
		var attack_target_ids: Array[int] = []
		for p in get_alive_players():
			if p.untargetable_turns <= 0:
				attack_target_ids.append(p.player_id)
		sword_forge_required.emit(caster.player_id, target.player_id, skill_names, attack_target_ids)
		return true
	finish_forge_automatically()
	return true

func finish_forge_automatically() -> void:
	if _sword_forge_pending.is_empty():
		return
	var ctx := _sword_forge_pending
	var target := get_player(ctx.target_id)
	var skills: Array = ctx.target_skills
	var best := 0
	var damage := -1.0
	for i in skills.size():
		for effect in skills[i].effects:
			if effect.effect_type in [SkillEffect.EffectType.DAMAGE, SkillEffect.EffectType.TRUE_DAMAGE, SkillEffect.EffectType.PIERCE_DAMAGE] and effect.value > damage:
				damage = effect.value
				best = i
	var attack_id := _ai_sword_forge_pick_target(target, skills[best])
	_execute_sword_forge(get_player(ctx.caster_id), target, skills[best], attack_id)

func _ai_sword_forge_pick_target(target: PlayerState, chosen_skill: SkillData) -> int:
	if not ActionRules.needs_target(chosen_skill):
		return -1
	if ActionRules.target_issue(target,chosen_skill,target,_distance_system,true).is_empty():
		return target.player_id
	var best: PlayerState
	for p in get_alive_players():
		if ActionRules.target_issue(target,chosen_skill,p,_distance_system,true).is_empty() and (not best or p.hp < best.hp):
			best = p
	return best.player_id if best else -1

## 执行圣剑锻造：让目标无消耗释放选定技能，攻击指定对象
func _execute_sword_forge(caster: PlayerState, target: PlayerState, chosen_skill: SkillData, attack_target_id: int) -> void:
	# 消费窗口后才触发技能、战报和提示。监听者同步提交旧选项时不能再次执行。
	_sword_forge_pending = {}
	if caster == null or target == null or chosen_skill == null:
		return
	var forge_targets: Array[PlayerState] = []
	var victim := get_player(attack_target_id)
	if chosen_skill.rule_name() == "漂泊九尾":
		forge_targets = _nine_tails_targets(target,1)
	elif ActionRules.targets_all(chosen_skill):
		for p in get_alive_players():
			if p != target and p.untargetable_turns <= 0:
				forge_targets.append(p)
	elif ActionRules.needs_target(chosen_skill) and victim:
		forge_targets.append(victim)
	_consume_projection(target, chosen_skill)
	var free_skill := _copy_skill_zero_cost(chosen_skill)
	_run_ftg(target,free_skill,forge_targets,_resolve_forge.bind(caster,target,free_skill,attack_target_id))

func _resolve_forge(forge_targets: Array[PlayerState], caster: PlayerState, target: PlayerState,
		free_skill: SkillData, attack_target_id: int) -> void:
	var victim: PlayerState = forge_targets[0] if not forge_targets.is_empty() else null
	match free_skill.rule_name():
		"日影舞","宇智波流·日晕舞":
			var dance := free_skill.rule_name() == "日影舞"
			var logs := RoundResolver.apply_multi_hit_damage(target,victim,2 if dance else 1,4 if dance else 3,_distance_system,0,free_skill.skill_name)
			_finalize_shisui_use(target,free_skill,logs)
		"须佐能乎·斩","须佐能乎·螺旋","须佐能乎·九十九","魔法":
			_resolve_special_attack(target,free_skill,victim,attack_target_id)
		_:
			if free_skill.rule_name() == "普攻":
				free_skill = _prepare_basic_attack(target, free_skill)
			var splash := _build_splash_targets(target,free_skill,attack_target_id)
			for primary in forge_targets:
				splash.erase(primary)
			_apply_skill_effects(target,free_skill,forge_targets,splash)
			if free_skill.rule_name() == "Around Caliburn":
				victim.damage_double_next = true
				caliburn_used.emit(target.player_id,victim.player_id)
	sword_forge_used.emit(caster.player_id, target.player_id, free_skill.skill_name)
	print("[卡斯特] %s 圣剑锻造：%s 无消耗释放了 %s" % [caster.player_name, target.player_name, free_skill.skill_name])
	_finish_action(caster)

## 卡斯特提交圣剑锻造选择，施放者由首次指定的角色确定。
## skill_index: 在 target_skills 列表中的索引
## attack_target_id: 攻击目标ID（无敌方效果的技能传-1）
func submit_sword_forge(caster_id: int, skill_index: int, attack_target_id: int) -> void:
	if _current_phase != GamePhase.APPLYING or _sword_forge_pending.get("caster_id") != caster_id:
		return
	var ctx := _sword_forge_pending
	var caster := get_player(caster_id)
	var target := get_player(ctx.target_id)
	var skills: Array = ctx.target_skills
	if target == null or caster == null or skill_index < 0 or skill_index >= skills.size():
		return
	var skill: SkillData = skills[skill_index]
	if ActionRules.needs_target(skill) and not ActionRules.target_issue(target,skill,get_player(attack_target_id),_distance_system,true).is_empty():
		return
	_execute_sword_forge(caster, target, skill, attack_target_id)

## 复制技能但不消耗能量（用于圣剑锻造的无消耗释放）
func _copy_skill_zero_cost(src: SkillData) -> SkillData:
	return src.for_free_cast()

## ── 阿尔托莉雅·卡斯特·湖之加护 ─────────────────────────────────
## 施法者自己回合结束阶段：选择任意玩家使其获得1气
func _process_lake_blessing(caster: PlayerState) -> bool:
	if caster.chooses_actions():
		_lake_blessing_pending = {"player_id":caster.player_id}
		var ids: Array[int] = []
		for p in get_alive_players():
			ids.append(p.player_id)
		lake_blessing_required.emit(caster.player_id,ids)
		return true
	var target := caster
	if caster.team_id != 0:
		for p in get_alive_players():
			if p.team_id == caster.team_id and p.energy < caster.energy:
				target = p
				break
	_apply_lake_blessing(caster,target)
	return false

## 执行湖之加护：使目标获得1气
func _apply_lake_blessing(caster: PlayerState, target: PlayerState) -> void:
	if target == null:
		return
	target.add_energy(1)
	player_charged.emit(target.player_id, target.energy)
	lake_blessing_used.emit(caster.player_id, target.player_id)
	print("[卡斯特] %s 湖之加护：%s 获得1气（当前气=%d）" % [caster.player_name, target.player_name, target.energy])

## 人类玩家湖之加护决策入口（由UI调用）
func submit_lake_blessing(caster_id: int, target_id: int) -> void:
	if _lake_blessing_pending.get("player_id", -1) != caster_id:
		return
	if _current_phase != GamePhase.END_PHASE:
		return
	_lake_blessing_pending = {}
	var caster := get_player(caster_id)
	var target := get_player(target_id)
	if caster == null or target == null:
		_process_bell_decisions()
		return
	_apply_lake_blessing(caster, target)
	_process_bell_decisions()

## 奥伯龙·梦之终结：结束阶段触发（湖之加护在梦之终结之后、招架决策之前）
## 1. genjutsu：对每个受到实际伤害的目标，黑塔对其距离-1（本结算链每玩家至多一次，可跨回合累积至最小1）
## 2. 送你砖石：目标血量从 ≥50% 跨到 <50% 时，对与黑塔距离≤1的所有其他玩家造成1点伤害
##    砖石AOE伤害本身也触发 genjutsu 与砖石（连锁触发），每玩家每结算链至多作为触发源一次（防无限循环）
## hp_before：本次伤害结算前各存活玩家的HP快照 {player_id: hp}
## triggered_ids：本结算链已作为砖石触发源的玩家ID（递归传递）
func _process_herta_passives(winner: PlayerState, logs: Array[Dictionary], hp_before: Dictionary,
		triggered_ids: Array[int], recorded_hits: Array[Dictionary]) -> void:
	if not _is_herta(winner):
		return
	var new_triggers: Array[int] = []
	var genjutsu_done: Array[int] = []
	for entry in logs:
		var res: Dictionary = entry.get("result", {})
		if res.get("damage_dealt", 0) <= 0:
			continue
		var target_id: int = entry.get("target_id", -1)
		if target_id < 0:
			continue
		var target := get_player(target_id)
		if target == null or not target.is_alive:
			continue
		# genjutsu：对受伤玩家距离-1
		if not genjutsu_done.has(target_id):
			genjutsu_done.append(target_id)
			_distance_system.modify_distance(winner.player_id, target_id, -1)
			distance_changed.emit(winner.player_id, target_id, _distance_system.get_distance(winner.player_id, target_id))
		# 送你砖石：血量跨过50%阈值（伤前≥50% 且 伤后<50%）
		var before: float = hp_before.get(target_id, target.hp)
		var half: float = target.get_max_hp() * 0.5
		if before >= half and target.hp < half and not triggered_ids.has(target_id):
			triggered_ids.append(target_id)
			new_triggers.append(target_id)
	# 砖石 AOE：对黑塔距离≤1的所有其他玩家各造成1点伤害（正常吸收链）
	for trigger_id in new_triggers:
		var aoe_target_ids: Array[int] = []
		var aoe_logs: Array[Dictionary] = []
		var aoe_hp_before: Dictionary = {}
		for p in get_alive_players():
			if p.player_id == winner.player_id:
				continue
			if _distance_system.get_distance(winner.player_id, p.player_id) > 1:
				continue
			aoe_hp_before[p.player_id] = p.hp
			aoe_target_ids.append(p.player_id)
			var e := SkillEffect.new()
			e.effect_type = SkillEffect.EffectType.DAMAGE
			e.value = 1.0
			e.target = SkillEffect.EffectTarget.ENEMY_SINGLE
			var res := RoundResolver.apply_effect_standalone(e, winner, p, _distance_system)
			aoe_logs.append({
				"attacker_id": winner.player_id,
				"target_id":   p.player_id,
				"effect_type": SkillEffect.EffectType.DAMAGE,
				"value":       1.0,
				"result":      res,
			})
		if aoe_target_ids.size() > 0:
			herta_diamond_triggered.emit(winner.player_id, aoe_target_ids)
		# 连锁：AOE伤害继续触发 genjutsu + 砖石（每玩家每链至多一次）
		if not aoe_logs.is_empty():
			recorded_hits.append_array(aoe_logs)
			_process_herta_passives(winner, aoe_logs, aoe_hp_before, triggered_ids, recorded_hits)
		# 黑塔砖石AOE伤害也触发大黑塔的格局打开（【解】玩家受伤回气）
		_process_hit_effects(winner, aoe_logs)

## 每一段有效命中只派发一次受伤被动。反击有独立的受击者。
func _process_hit_effects(attacker: PlayerState, logs: Array[Dictionary]) -> void:
	for entry in logs:
		var res: Dictionary = entry.get("result", {})
		var target := get_player(entry.get("target_id",-1))
		_on_damage_taken(target, attacker, res.get("uchiha_counter_damage",0.0))
		_on_damage_taken(target, attacker, res.get("counter_damage",0.0))
		_on_damage_taken(attacker, target, res.get("damage_dealt",0.0))

func _on_damage_taken(attacker: PlayerState, target: PlayerState, amount: float) -> void:
	if amount <= 0 or target == null or not target.is_alive:
		return
	if target.stomp_active > 0:
		target.add_energy(1)
		target.force_win_next_round = true
		player_charged.emit(target.player_id, target.energy)
	# 新施加的解标记从下一段起才回气，已有的每位标记者各回一次。
	var previous := target.jiedu_by.duplicate()
	if attacker and attacker.is_alive and RoundResolver.is_big_herta(attacker) and attacker.player_id not in previous:
		target.jiedu_by.append(attacker.player_id)
		_distance_system.modify_distance(attacker.player_id,target.player_id,-1)
		distance_changed.emit(attacker.player_id,target.player_id,_distance_system.get_distance(attacker.player_id,target.player_id))
		jiedu_applied.emit(target.player_id,attacker.player_id)
	_reward_open_mind(previous)

func _reward_open_mind(markers: Array[int]) -> void:
	for mid in markers:
		var mark_owner := get_player(mid)
		if mark_owner != null and mark_owner.is_alive and mark_owner.hp > 0:
			mark_owner.add_energy(1)
			player_charged.emit(mark_owner.player_id, mark_owner.energy)
			open_mind_triggered.emit(mark_owner.player_id)

## ── 慈悲尖塔敌人机制 ─────────────────────────────────────────────────
## 检查角色是否拥有指定技能（含解锁技能）
func _tower_has_skill(player: PlayerState, skill_name: String) -> bool:
	if player == null or player.character == null:
		return false
	for skill in player.character.skills:
		if skill.rule_name() == skill_name:
			return true
	for skill in player.unlocked_skills:
		if skill.rule_name() == skill_name:
			return true
	return false

## 尖塔祝福：开局获得2个气
func _has_tower_blessing(player: PlayerState) -> bool:
	return _tower_has_skill(player, "尖塔祝福")

## 获取尖塔祝福的气值（默认2，宙斯神赐=5）
func _get_tower_blessing_value(player: PlayerState) -> int:
	for skill in player.character.skills:
		if skill.is_passive and skill.rule_name() == "尖塔祝福":
			for effect in skill.effects:
				if effect.effect_type == SkillEffect.EffectType.TOWER_BLESSING:
					return int(effect.value)
	return 2

func _is_zeus(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.tower_id(player.character) in ["宙斯（幻象）","宙斯（幻象·二阶段）"]

func _is_zeus_phase1(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.tower_id(player.character) == "宙斯（幻象）"

func _is_zeus_phase2_character(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.tower_id(player.character) == "宙斯（幻象·二阶段）"

func _is_mutant(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.tower_id(player.character) == "异种"

func _is_clodia(player: PlayerState) -> bool:
	return player != null and CharacterRegistry.tower_id(player.character) == "克罗狄亚"

## ── 宙斯Boss召唤系统 ─────────────────────────────────────────
## 执行 summons（异种或克罗狄亚）
func _zeus_perform_summon(zeus: PlayerState, skill: SkillData) -> void:
	# 检查召唤物类型
	var is_phase2 := _is_zeus_phase2_character(zeus)
	# 检查已有召唤物数量限制
	var existing_count := 0
	for p in _players:
		if p.is_alive:
			if is_phase2 and _is_clodia(p):
				existing_count += 1
			elif not is_phase2 and _is_mutant(p):
				existing_count += 1
	var max_summons := 1 if is_phase2 else 2
	if existing_count >= max_summons:
		# 已满，不召唤
		return
	# 加载召唤物角色资源
	var char_path := "res://resources/characters/tower/克罗狄亚.tres" if is_phase2 else "res://resources/characters/tower/异种.tres"
	var summon_char := load(char_path) as CharacterData
	if summon_char == null:
		return
	# 分配新player_id
	_zeus_next_player_id += 1
	var new_id := _zeus_next_player_id
	var summon_state := PlayerState.new(new_id, summon_char.character_name, summon_char, false)
	summon_state.team_id = zeus.team_id  # 召唤物与宙斯同队
	summon_state.action_points = 0
	# 添加到玩家列表和距离系统
	_players.append(summon_state)
	# 距离系统：将召唤物插入宙斯旁边的座位
	_distance_system._seat_order.insert(_distance_system._seat_order.find(zeus.player_id) + 1, new_id)
	var summon_logs: Array[Dictionary] = [{
		"attacker_id": zeus.player_id,
		"target_id": new_id,
		"skill_name": skill.skill_name,
		"effect_type": SkillEffect.EffectType.ZEUS_SUMMON_MUTANT if not is_phase2 else SkillEffect.EffectType.ZEUS_SUMMON_CLODIA,
		"value": 0.0,
		"result": {"summon_id": new_id, "summon_name": summon_char.character_name},
	}]
	skill_applied.emit(summon_logs)
	# 记录行动
	_record_action(zeus, skill, [{
		"attacker_id": zeus.player_id,
		"target_id": new_id,
		"skill_name": skill.skill_name,
		"summon": true,
	}])

## 召唤物死亡爆炸：异种-1伤/克罗狄亚-3伤对宙斯
func _process_zeus_summon_explosion(summon: PlayerState) -> void:
	if not _is_mutant(summon) and not _is_clodia(summon):
		return
	# 找到同队的宙斯
	var zeus: PlayerState = null
	for p in _players:
		if p.is_alive and _is_zeus(p) and p.team_id == summon.team_id:
			zeus = p
			break
	if zeus == null:
		return
	var damage := 1 if _is_mutant(summon) else 3
	# 爆炸伤害走真实伤害（直接扣HP，不经过吸收链）
	DamageHit.lose_hp(zeus,damage,"召唤物爆炸",summon.player_id)
	_match_record.record_damage(-1,zeus.player_id,float(damage))
	zeus_summon_destroyed.emit(summon.player_id, damage, zeus.player_id)
	burn_damage_triggered.emit(zeus.player_id, float(damage), zeus.hp, "召唤物爆炸")

## 宙斯二阶段转换：一阶段宙斯HP归零时触发
## 不淘汰宙斯，而是切换到二阶段角色，保留玩家状态
func _zeus_start_phase_transition(zeus: PlayerState) -> void:
	# 加载二阶段角色
	var phase2_char := load("res://resources/characters/tower/宙斯（幻象·二阶段）.tres") as CharacterData
	if phase2_char == null:
		return
	# 切换角色
	zeus.character = phase2_char
	# 回复到满血
	zeus.hp = phase2_char.max_hp
	# 重置限定技
	zeus.zeus_judgement_used = false
	zeus.limited_skills_used.clear()
	# 标记为二阶段
	zeus.is_zeus_phase2 = true
	zeus.bati_active = _tower_has_skill(zeus, "霸体")
	zeus.paralyze_turns = 0
	zeus.knockdown_turns = 0
	zeus.knockdown_applied_this_round = false
	zeus.knockdown_consumed_this_round = false
	zeus.skill_disabled_turns = 0
	zeus.untargetable_turns = 0
	_paralyzed_this_round.erase(zeus.player_id)
	# 保持气量
	# 行动权重置在下一回合 _start_action_input 中自动处理
	_zeus_phase_transition = false
	# 发信号通知UI
	zeus_phase_transition_required.emit(zeus.player_id)

## 神怒获气：其他玩家聚气或造成伤害时，场上宙斯+1气
func _process_zeus_divine_wrath(excluded_id: int, _is_charge: bool = false, _is_damage: bool = false) -> void:
	if not _is_tower_mode:
		return
	for p in _players:
		if p.is_alive and _is_zeus(p) and p.player_id != excluded_id:
			# 神怒：宙斯不聚气但获得1气（直接加，不经过聚气逻辑）
			# 宙斯的max_energy默认999，add_energy正常工作
			p.energy += 1
			p.energy = min(p.energy, p.max_energy)
			player_charged.emit(p.player_id, p.energy)

## 附伤只结算一次，追加到原普攻战报，不再广播主技能或触发一次普攻。
func _apply_basic_bonus(attacker: PlayerState, target: PlayerState, effect: SkillEffect, cast: MatchRecord.SkillEntry) -> void:
	var result := RoundResolver.apply_effect_standalone(effect,attacker,target,_distance_system)
	var logs: Array[Dictionary] = [{
		"target_id":target.player_id, "effect_type":effect.effect_type, "result":result
	}]
	_match_record.record_effects(attacker.player_id,logs,cast)
	_process_hit_effects(attacker,logs)

## 破败王者之刃（锁定技）：普攻命中后按阶段触发
## 阶段1（第1次普攻）：附带目标现有生命值（普攻结算前）50%的伤害
## 阶段2（第2次普攻）：恢复自身一半生命值
## 阶段3（第3次普攻）：获得2个气
## 悲痛：血量低于一半时刷新阶段（重新从阶段1开始）
func _process_blade_of_the_fallen(attacker: PlayerState, target: PlayerState, hp_before: float, cast: MatchRecord.SkillEntry) -> void:
	if attacker == null or target == null:
		return
	if not _tower_has_skill(attacker, "破败王者之刃"):
		return
	# 悲痛：血量低于一半时刷新阶段
	if attacker.hp < attacker.get_max_hp() * 0.5:
		attacker.blade_stage = 0
	if attacker.blade_stage >= 3:
		return  # 三次用完，等待悲痛刷新
	match attacker.blade_stage:
		0:
			# 附带目标现有生命值（普攻结算前）50%的伤害（走正常吸收链）
			var before_hp: float = hp_before if hp_before >= 0.0 else target.hp
			var extra := SkillEffect.new()
			extra.effect_type = SkillEffect.EffectType.DAMAGE
			extra.value = before_hp * 0.5
			extra.target = SkillEffect.EffectTarget.ENEMY_SINGLE
			_apply_basic_bonus(attacker,target,extra,cast)
		1:
			# 恢复自身一半生命值（最大生命值的一半）
			var before := attacker.hp
			var cap := attacker.get_max_hp()
			attacker.hp = minf(cap, attacker.hp + cap * 0.5)
			_match_record.record_healing(attacker.player_id,attacker.hp-before)
		2:
			# 获得2个气
			attacker.add_energy(2)
			player_charged.emit(attacker.player_id, attacker.energy)
	attacker.blade_stage += 1

## 反馈（司马懿）：普攻命中后附加怒标记数的真实伤害，然后清空怒
func _process_fury_burst(attacker: PlayerState, target: PlayerState, cast: MatchRecord.SkillEntry) -> void:
	if attacker == null or target == null:
		return
	if not _tower_has_skill(attacker, "反馈"):
		return
	if attacker.fury_marks <= 0:
		return
	var e := SkillEffect.new()
	e.effect_type = SkillEffect.EffectType.TRUE_DAMAGE
	e.value = float(attacker.fury_marks)
	e.target = SkillEffect.EffectTarget.ENEMY_SINGLE
	_apply_basic_bonus(attacker,target,e,cast)
	attacker.fury_marks = 0

## 鬼才（司马懿）：连续获得两回合时，额外获得一个回合（复用强制判胜）
## 每连赢2回合触发一次（consecutive_rounds % 2 == 0），由 _start_action_input 调用
func _process_genius(winner: PlayerState) -> void:
	if winner == null or not winner.is_alive:
		return
	if not _tower_has_skill(winner, "鬼才"):
		return
	if winner.consecutive_rounds >= 2 and winner.consecutive_rounds % 2 == 0:
		winner.force_win_next_round = true

## ── 漂泊九尾释放处理 ──────────────────────────────────────────────────────────
## 释放时：进入无敌 + 咆哮（0.5x3伤害对所有其他玩家）
func _process_nine_tails_release(caster: PlayerState, targets: Array[PlayerState] = get_alive_players()) -> void:
	caster.nine_tails_release_round = _current_round_number
	caster.nine_tails_invincible = true
	nine_tails_invincible_started.emit(caster.player_id)
	caster.nine_tails_stage = 1
	nine_tails_stage_changed.emit(caster.player_id, 1)
	# 咆哮：对所有其他玩家造成0.5x3伤害
	var target_ids: Array[int] = []
	for p in targets:
		if p.player_id != caster.player_id:
			target_ids.append(p.player_id)
			# 3次0.5伤害
			for i in range(3):
				_apply_nine_tails_damage(p, 0.5, caster)
	nine_tails_attack.emit(caster.player_id, 1, 0.5, target_ids)

func _nine_tails_targets(caster: PlayerState, stage: int) -> Array[PlayerState]:
	var targets := get_alive_players()
	targets.erase(caster)
	if stage == 2:
		targets = targets.filter(func(p): return _distance_system.get_distance(caster.player_id,p.player_id) <= 2)
	return targets

## 每个阶段只询问一次。等待响应期间保留剩余施法者，不重跑回合末的延迟伤害。
func _process_nine_tails_progress(done: Callable = Callable(), remaining: Array[PlayerState] = get_alive_players()) -> void:
	while not remaining.is_empty():
		var player: PlayerState = remaining.pop_front()
		if player.nine_tails_stage == 0 or player.nine_tails_release_round == _current_round_number:
			continue
		player.nine_tails_stage += 1
		nine_tails_stage_changed.emit(player.player_id,player.nine_tails_stage)
		var targets := _nine_tails_targets(player,player.nine_tails_stage)
		var skill := preload("res://resources/characters/skills/漂泊九尾.tres")
		_run_ftg(player,skill,targets,_resolve_nine_tails_stage.bind(player,done,remaining))
		return
	if done.is_valid():
		done.call()

func _resolve_nine_tails_stage(targets: Array[PlayerState], player: PlayerState, done: Callable,
		remaining: Array[PlayerState]) -> void:
	var stage := player.nine_tails_stage
	var damage := 1.0 if stage == 2 else 4.0
	var target_ids: Array[int] = []
	for target in targets:
		target_ids.append(target.player_id)
		for i in range(2 if stage == 2 else 1):
			_apply_nine_tails_damage(target,damage,player)
	nine_tails_attack.emit(player.player_id,stage,damage,target_ids)
	if stage == 3:
		player.nine_tails_invincible = false
		player.nine_tails_stage = 0
		nine_tails_invincible_ended.emit(player.player_id)
		nine_tails_stage_changed.emit(player.player_id, 0)
	_process_nine_tails_progress(done,remaining)

## 九尾伤害应用：遵循无敌→防反→影分身→护盾→HP的吸收链
func _apply_nine_tails_damage(target: PlayerState, damage: float, caster: PlayerState) -> void:
	_apply_late_hit(target,damage,caster,"九尾")


## ── 飞雷神换位/闪避拦截逻辑 ──────────────────────────────────────────────────

## 目标确定后、命中前统一询问。响应后继续原技能的结算，不重复扣费或选目标。
func _run_ftg(attacker: PlayerState, skill: SkillData, targets: Array[PlayerState],
		resolve: Callable, answered: Dictionary = {}) -> void:
	if not _check_ftg_intercept(attacker,skill,targets,answered,resolve).has("pending"):
		resolve.call(targets)

## 检查目标中是否有波风水门且可触发换位/闪避
## 返回 Dictionary: { "pending": bool } 如果需要等待人类玩家决策
## 如果不需要拦截或AI已自动决策，直接修改 targets 并返回 {}
func _check_ftg_intercept(attacker: PlayerState, skill: SkillData, targets: Array[PlayerState],
		answered: Dictionary = {}, resolve: Callable = Callable()) -> Dictionary:
	# 按敌方目标判定，延迟、穿透与多段攻击同样可拦截。蛙组手必中。
	var attack := false
	for effect in skill.effects:
		if effect.effect_type in [SkillEffect.EffectType.HEAL, SkillEffect.EffectType.FROG_KATA]:
			continue
		if effect.target in [SkillEffect.EffectTarget.ENEMY_SINGLE, SkillEffect.EffectTarget.ENEMY_ALL] or effect.effect_type == SkillEffect.EffectType.NINE_TAILS:
			attack = true
			break
	if not attack:
		return {}

	# 检查每个目标是否为波风水门
	for target: PlayerState in targets.duplicate():
		if target == attacker or answered.has(target.player_id):
			continue
		if not _can_intercept(target):
			continue

		# 收集场上有水门标记的其他玩家
		var marked_players: Array[int] = []
		for p in _players:
			if p.is_alive and p.player_id != target.player_id and p.player_id != attacker.player_id:
				if p.ftg_marked_by.has(target.player_id):
					marked_players.append(p.player_id)

		# 检查攻击者是否被水门标记
		var attacker_is_marked: bool = attacker.ftg_marked_by.has(target.player_id)

		# 无可用选项则不拦截
		if marked_players.is_empty() and not attacker_is_marked:
			continue

		# 人类玩家：发射信号等待UI决策
		if target.chooses_actions():
			_ftg_pending = {
				"winner":attacker, "skill":skill, "targets":targets, "resolve":resolve,
				"player_id":target.player_id, "answered":answered,
			}
			ftg_intercept_required.emit(target.player_id, attacker.player_id, marked_players, attacker_is_marked)
			return { "pending": true }

		answered[target.player_id] = true
		# AI自动决策
		var choice := _ai_decide_ftg_intercept(target, attacker, marked_players, attacker_is_marked)
		_apply_ftg_choice(target, attacker, choice, marked_players, targets, {"skill":skill})

	# 无需等待
	return {}

## ── 新止水·幻影瞬身闪避拦截逻辑 ───────────────────────────────────────────
## 检查目标中是否有新止水且可触发闪避（消耗1气+1幻影）
## 返回 Dictionary: { "pending": bool } 如果需要等待人类玩家决策
## 如果不需要拦截或AI已自动决策，直接修改 targets 并返回 {}
func _check_phantom_dodge_intercept(attacker: PlayerState, skill: SkillData, targets: Array[PlayerState],
		answered: Dictionary = {}, splash_targets: Array[PlayerState] = []) -> Dictionary:
	# 止水技能由 GameManager 特殊处理，不参与幻影闪避拦截
	if skill.rule_name() in ["宇智波流·日晕舞", "须佐能乎·斩", "须佐能乎·螺旋", "须佐能乎·九十九", "日影舞"]:
		return {}
	# 攻击者自己的幻影闪避无法拦截（不能闪避自己）
	# 只对有伤害类效果的技能触发拦截
	var has_damage_effect := false
	for effect in skill.effects:
		if effect.target == SkillEffect.EffectTarget.ENEMY_SINGLE or effect.target == SkillEffect.EffectTarget.ENEMY_ALL:
			if effect.effect_type == SkillEffect.EffectType.DAMAGE \
			or effect.effect_type == SkillEffect.EffectType.TRUE_DAMAGE \
			or effect.effect_type == SkillEffect.EffectType.PIERCE_DAMAGE:
				has_damage_effect = true
				break
	if not has_damage_effect:
		return {}

	# 检查每个目标是否为新止水且可闪避
	for target: PlayerState in targets.duplicate():
		if answered.has(target.player_id):
			continue
		if target.player_id == attacker.player_id:
			continue
		if not _is_new_shisui(target):
			continue
		if not target.is_alive:
			continue
		# 闪避条件：气>=1 且 幻影>=1 且 未麻痹（麻痹状态不可使用任何技能）
		if target.energy < 1 or target.phantom_count < 1:
			continue
		if target.paralyze_turns > 0:
			continue

		# 人类玩家：发射信号等待UI决策
		if target.chooses_actions():
			_phantom_dodge_pending = {
				"winner":attacker, "skill":skill, "targets":targets, "splash_targets":splash_targets,
				"player_id":target.player_id, "answered":answered,
			}
			phantom_dodge_required.emit(target.player_id, attacker.player_id)
			return { "pending": true }

		answered[target.player_id] = true
		# AI自动决策：闪避优先（保命）
		if _ai_decide_phantom_dodge(target, attacker):
			_apply_phantom_dodge(target, attacker, targets)

	# 无需等待
	return {}

## AI幻影闪避决策：残血时闪避，否则不闪避
func _ai_decide_phantom_dodge(target: PlayerState, attacker: PlayerState) -> bool:
	# 血量低于一半或即将死亡时闪避
	if target.hp <= target.get_max_hp() * 0.5:
		return true
	# 对手是高威胁角色时闪避
	return false

## 应用幻影闪避：消耗1气+1幻影，从 targets 中移除该玩家
## 麻痹状态不可使用任何技能，直接忽略（防御性校验，正常路径已在 _check_phantom_dodge_intercept 拦截）
func _apply_phantom_dodge(target: PlayerState, attacker: PlayerState, targets: Array[PlayerState] = []) -> void:
	if target == null or target.paralyze_turns > 0:
		return
	target.energy = max(0, target.energy - 1)
	target.phantom_count = max(0, target.phantom_count - 1)
	phantom_changed.emit(target.player_id, target.phantom_count)
	phantom_dodge_triggered.emit(target.player_id, attacker.player_id)
	# 从 targets 中移除（闪避成功，本次伤害免疫）
	for i in range(targets.size() - 1, -1, -1):
		if targets[i].player_id == target.player_id:
			targets.remove_at(i)

## AI飞雷神拦截决策：闪避(优先)>换位>跳过
func _ai_decide_ftg_intercept(minato: PlayerState, attacker: PlayerState, marked_players: Array[int], attacker_is_marked: bool) -> int:
	# 闪避+螺旋丸反击（需2气）
	if attacker_is_marked and minato.energy >= 2:
		return FTGChoice.DODGE
	# 换位
	if not marked_players.is_empty():
		return FTGChoice.SWAP
	return FTGChoice.SKIP

## 应用飞雷神拦截选择
## targets 为当前攻击目标数组（引用传递，SWAP/DODGE 时会修改以移除/替换水门）
func _can_intercept(player: PlayerState) -> bool:
	return player != null and player.is_alive and player.hp > 0 and player.paralyze_turns <= 0 and _is_minato(player)

func _apply_ftg_choice(minato: PlayerState, attacker: PlayerState, choice: int, marked_players: Array[int], targets: Array[PlayerState], pending: Dictionary = {}) -> int:
	if not _can_intercept(minato):
		return FTGChoice.SKIP
	match choice:
		FTGChoice.SWAP:
			# 换位：与第一个被标记玩家交换座位，该玩家替代水门成为目标
			if marked_players.is_empty():
				return FTGChoice.SKIP
			var swap_target_id: int = marked_players[0]
			var swap_target := get_player(swap_target_id)
			if swap_target == null or not swap_target.is_alive:
				return FTGChoice.SKIP
			# 交换座位
			_distance_system.swap_seats(minato.player_id, swap_target_id)
			# 移除被标记玩家的飞雷神标记
			swap_target.ftg_marked_by.erase(minato.player_id)
			ftg_swap_triggered.emit(minato.player_id, swap_target_id, minato.player_id)
			ftg_mark_removed.emit(swap_target_id)
			# 修改 targets 数组：将水门替换为被标记玩家
			var repeated: bool = pending.has("skill") and pending.skill.rule_name() == "日影舞"
			_replace_minato_in_targets(targets, minato.player_id, swap_target, repeated)
			return FTGChoice.SWAP

		FTGChoice.DODGE:
			# 闪避：移除攻击者身上的标记，水门免疫本次技能
			attacker.ftg_marked_by.erase(minato.player_id)
			ftg_dodge_triggered.emit(minato.player_id, attacker.player_id)
			ftg_mark_removed.emit(attacker.player_id)
			# 从 targets 中移除水门（闪避成功）
			_remove_minato_from_targets(targets, minato.player_id)
			# 螺旋丸反击（二次确认）：人类玩家需先确认，AI 直接反击
			if minato.energy >= 2:
				if minato.chooses_actions():
					pending["awaiting_counter"] = true
					pending["player_id"] = minato.player_id
					_ftg_pending = pending
					rasengan_counter_required.emit(minato.player_id, attacker.player_id, minato.energy)
				else:
					_perform_rasengan_counter(minato, attacker)
			return FTGChoice.DODGE

	return FTGChoice.SKIP

## 从 targets 数组中移除指定玩家（闪避）
func _remove_minato_from_targets(targets: Array[PlayerState], player_id: int) -> void:
	for i in range(targets.size() - 1, -1, -1):
		if targets[i].player_id == player_id:
			targets.remove_at(i)

## 将 targets 数组中的指定玩家替换为另一个（换位）
func _replace_minato_in_targets(targets: Array[PlayerState], player_id: int, replacement: PlayerState, repeated: bool) -> void:
	if not repeated and replacement in targets:
		_remove_minato_from_targets(targets, player_id)
		return
	for i in range(targets.size()):
		if targets[i].player_id == player_id:
			targets[i] = replacement

## 执行螺旋丸反击：对攻击者释放螺旋丸（消耗2气，造成3伤）
## energy 由 RoundResolver.apply_effects 自动扣除
func _perform_rasengan_counter(minato: PlayerState, attacker: PlayerState) -> void:
	if not _can_intercept(minato) or minato.energy < 2:
		return
	var rasengan := _get_skill_by_name(minato, "螺旋丸")
	if rasengan == null:
		rasengan = load("res://resources/characters/skills/螺旋丸.tres") as SkillData
	if rasengan:
		var counter_logs := RoundResolver.apply_effects(minato, rasengan, [attacker], _distance_system)
		for entry in counter_logs:
			_emit_effect_signals(entry)
		skill_applied.emit(counter_logs)
		_match_record.record_effects(minato.player_id,counter_logs)
		_process_hit_effects(minato,counter_logs)

## 人类玩家闪避后反击决策回调（由UI/网络调用）
func submit_rasengan_counter(player_id: int, use_counter: bool) -> void:
	rasengan_counter_made.emit(player_id, use_counter)

## 闪避反击决策信号回调：继续被暂停的拦截流程
func _on_rasengan_counter_made(player_id: int, use_counter: bool) -> void:
	if not _ftg_pending.get("awaiting_counter",false) or _ftg_pending.player_id != player_id:
		return
	var pending := _ftg_pending
	_ftg_pending = {}
	var minato := get_player(player_id)
	var attacker: PlayerState = pending.winner
	if minato and attacker and use_counter:
		_perform_rasengan_counter(minato,attacker)
	_resume_intercept(pending,player_id)

## 人类玩家飞雷神拦截决策回调（由UI调用）
func submit_ftg_intercept(player_id: int, choice: int, swap_target_id: int = -1) -> void:
	ftg_intercept_made.emit(player_id, choice, swap_target_id)

## 飞雷神拦截决策信号回调：执行选择并恢复被暂停的 apply_actions
func _on_ftg_intercept_made(player_id: int, choice: int, swap_target_id: int) -> void:
	if _ftg_pending.is_empty() or _ftg_pending.get("player_id",player_id) != player_id or _ftg_pending.has("awaiting_counter"):
		return
	var minato := get_player(player_id)
	var winner: PlayerState = _ftg_pending.winner
	if not minato or not winner:
		return
	if not _can_intercept(minato):
		choice = FTGChoice.SKIP
	var marked: Array[int] = []
	for p in _players:
		if p.is_alive and p != minato and p != winner and player_id in p.ftg_marked_by:
			if swap_target_id < 0 or p.player_id == swap_target_id:
				marked.append(p.player_id)
	if choice == FTGChoice.SWAP and marked.is_empty():
		return
	if choice == FTGChoice.DODGE and player_id not in winner.ftg_marked_by:
		return
	var pending := _ftg_pending
	_ftg_pending = {}
	pending.targets = pending.targets.duplicate()
	_apply_ftg_choice(minato,winner,choice,marked,pending.targets,pending)
	# 同步应答反击时，回调已经消耗旧上下文，也可能开启了另一名玩家的窗口。
	if not pending.is_empty() and not pending.has("awaiting_counter"):
		_resume_intercept(pending,player_id)

func _resume_intercept(pending: Dictionary, player_id: int) -> void:
	var winner: PlayerState = pending.winner
	var skill: SkillData = pending.skill
	var targets: Array[PlayerState] = pending.targets
	var resolve: Callable = pending.get("resolve",Callable())
	var splash_targets: Array[PlayerState] = pending.get("splash_targets",[] as Array[PlayerState])
	var answered: Dictionary = pending.get("answered", {})
	answered[player_id] = true
	pending.clear()
	if resolve.is_valid():
		_run_ftg(winner,skill,targets,resolve,answered)
	else:
		_continue_skill_action(winner,skill,targets,splash_targets,answered)

## 人类玩家幻影闪避决策提交入口（由UI/网络主机调用）
## dodge=true=闪避 false=不闪避
func submit_phantom_dodge(player_id: int, dodge: bool) -> void:
	phantom_dodge_made.emit(player_id, dodge)

## 幻影闪避决策信号回调：执行闪避并恢复被暂停的 apply_actions
func _on_phantom_dodge_made(player_id: int, dodge: bool) -> void:
	if _phantom_dodge_pending.is_empty() or _phantom_dodge_pending.player_id != player_id:
		return
	var pending := _phantom_dodge_pending
	_phantom_dodge_pending = {}
	var target := get_player(player_id)
	if target and dodge and target.paralyze_turns <= 0:
		_apply_phantom_dodge(target,pending.winner,pending.targets)
	_resume_intercept(pending,player_id)
