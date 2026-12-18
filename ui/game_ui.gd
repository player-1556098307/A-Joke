## 战斗界面协调输入、决策弹窗与战报。场地动画和结算分别由 SkyArena、BattleSession 驱动。
class_name GameUI
extends Control

@onready var round_label: Label              = $RoundLabel
@onready var phase_label: Label              = $PhaseLabel
@onready var log_scroll: ScrollContainer     = $LogScroll
@onready var log_vbox: VBoxContainer         = $LogScroll/LogVBox
@onready var gesture_panel: Control    = $GesturePanel
@onready var btn_rock: Button                = $GesturePanel/BtnRock
@onready var btn_scissors: Button            = $GesturePanel/BtnScissors
@onready var btn_paper: Button               = $GesturePanel/BtnPaper
@onready var action_panel: HBoxContainer     = $ActionPanel
@onready var btn_charge: SkillCard              = $ActionPanel/BtnCharge
@onready var skills_container: HBoxContainer = $ActionPanel/SkillsScroll/SkillsContainer
@onready var target_panel: HBoxContainer     = $TargetPanel
@onready var players_container: SkyArena      = $PlayersContainer
@onready var right_header_label: Label       = $RightHeaderLabel
@onready var timer_label: Label              = $TimerLabel
@onready var timer_badge: ColorRect          = $TimerBadge

var _human_player_id: int = -1
var _current_action_player_id: int = -1
var _player_cards: Dictionary = {}
var _in_tiebreak: bool = false
var _tiebreak_candidate_ids: Array[int] = []
var _current_round: int = 0
var _elimination_log: Array[Dictionary] = []
var _elim_order: int = 0
const S = preload("res://ui/sky_theme.gd")
var hud := BattleHud.new()
## 联机模式客户端引用（非 null 时走网络通道）
var net_client: NetworkGameClient = null
var is_spectating: bool = false
var _prediction := -1
var _watch_panel: PanelContainer
var _finished := false
var _last_cheer := -3000
var _spectator_view_idx: int = 0

const LT_PHASE  := 0
const LT_WIN    := 1
const LT_DAMAGE := 2
const LT_STATUS := 3
const MAX_LOG_ENTRIES := 200

const LOG_COLORS := [
	[Color("#1b3454"),Color("#2e4969"),Color("#c6defb"),S.MIST],
	[Color("#193e48"),Color("#376758"),S.JADE,S.IVORY],
	[Color("#412a3e"),Color("#673950"),S.RUBY,S.IVORY],
	[Color("#352f39"),Color("#625141"),S.GOLD,S.IVORY],
]

var _turn_timer: Timer
var _turn_seconds_left: float = 0.0
var _timer_start_msec: int = 0
var _timer_total_seconds: float = 0.0

var _log_entries: Array[Dictionary] = []
var _log_rows: Array[PanelContainer] = []
var _log_filter_pid: int = -1

func _ready() -> void:
	_setup_odd_even_panel()
	_style_panels()
	_setup_turn_timer()
	$ActionPanel/SkillsScroll.resized.connect(_fit_skill_cards)

	btn_rock.pressed.connect(_on_gesture_pressed.bind(PlayerState.Gesture.ROCK))
	btn_scissors.pressed.connect(_on_gesture_pressed.bind(PlayerState.Gesture.SCISSORS))
	btn_paper.pressed.connect(_on_gesture_pressed.bind(PlayerState.Gesture.PAPER))
	btn_charge.inspected.connect(_inspect_skill)
	btn_charge.pressed.connect(func():
		if not btn_charge.held and not _has_modal():
			_on_charge_pressed())

	log_scroll.follow_focus = true
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gesture_panel.hide()
	action_panel.hide()
	target_panel.hide()

	GameManager.phase_changed.connect(_on_phase_changed)
	GameManager.gesture_submitted.connect(_on_gesture_submitted)
	GameManager.round_resolved.connect(_on_round_resolved)
	GameManager.action_required.connect(_on_action_required)
	GameManager.skill_applied.connect(_on_skill_applied)
	GameManager.player_charged.connect(_on_player_charged)
	GameManager.energy_gathered.connect(_on_energy_gathered)
	GameManager.player_eliminated.connect(_on_player_eliminated)
	GameManager.game_over.connect(_on_game_over)
	GameManager.tiebreak_started.connect(_on_tiebreak_started)
	GameManager.tiebreak_resolved.connect(_on_tiebreak_resolved)
	# ── 黑白配（手心手背）信号 ──
	GameManager.odd_even_started.connect(_on_odd_even_started)
	GameManager.odd_even_resolved.connect(_on_odd_even_resolved)
	GameManager.odd_even_finished.connect(_on_odd_even_finished)
	GameManager.player_shielded.connect(_on_player_shielded)
	GameManager.player_paralyzed.connect(_on_player_paralyzed)
	GameManager.player_knocked_down.connect(_on_player_knocked_down)
	GameManager.distance_changed.connect(_on_distance_changed)
	GameManager.player_skipped.connect(_on_player_skipped)
	GameManager.delayed_damage_triggered.connect(_on_delayed_damage_triggered)
	GameManager.clone_destroyed.connect(_on_clone_destroyed)
	GameManager.skill_unlocked.connect(_on_skill_unlocked)
	GameManager.bell_gained.connect(_on_bell_gained)
	GameManager.counter_stance_entered.connect(_on_counter_stance_entered)
	GameManager.counter_stance_triggered.connect(_on_counter_stance_triggered)
	GameManager.counter_stance_ended.connect(_on_counter_stance_ended)
	GameManager.skill_disabled.connect(_on_skill_disabled)
	GameManager.end_phase_bell_decision_required.connect(_on_end_phase_bell_decision_required)
	GameManager.player_invincible.connect(_on_player_invincible)
	GameManager.player_burning.connect(_on_player_burning)
	GameManager.player_berserker.connect(_on_player_berserker)
	GameManager.gate_changed.connect(_on_gate_changed)
	GameManager.eighth_gate_opened.connect(_on_eighth_gate_opened)
	GameManager.skill_lost.connect(_on_skill_lost)
	GameManager.burn_damage_triggered.connect(_on_burn_damage_triggered)
	GameManager.hp_payment_made.connect(_on_hp_payment_made)
	# ── 慈悲尖塔一次性被动祝福触发（免死金牌/涅槃）──
	GameManager.tower_blessing_triggered.connect(_on_tower_blessing_triggered)
	# ── 波风水门专属信号 ──
	GameManager.ftg_marks_changed.connect(_on_ftg_marks_changed)
	GameManager.ftg_mark_applied.connect(_on_ftg_mark_applied)
	GameManager.ftg_mark_removed.connect(_on_ftg_mark_removed)
	GameManager.ftg_swap_triggered.connect(_on_ftg_swap_triggered)
	GameManager.ftg_dodge_triggered.connect(_on_ftg_dodge_triggered)
	GameManager.nine_tails_stage_changed.connect(_on_nine_tails_stage_changed)
	GameManager.nine_tails_invincible_started.connect(_on_nine_tails_invincible_started)
	GameManager.nine_tails_invincible_ended.connect(_on_nine_tails_invincible_ended)
	GameManager.nine_tails_attack.connect(_on_nine_tails_attack)
	GameManager.ftg_intercept_required.connect(_on_ftg_intercept_required)
	GameManager.rasengan_counter_required.connect(_on_rasengan_counter_required)
	# ── 卫宫专属信号 ──
	GameManager.project_skill_required.connect(_on_project_skill_required)
	GameManager.project_skill_made.connect(_on_project_skill_made)
	GameManager.binding_field_started.connect(_on_binding_field_started)
	GameManager.binding_field_ended.connect(_on_binding_field_ended)
	GameManager.projected_skill_gained.connect(_on_projected_skill_gained)
	GameManager.projected_skill_lost.connect(_on_projected_skill_lost)
	# ── 宇智波泉奈专属信号 ──
	GameManager.glory_unlocked_changed.connect(_on_glory_unlocked_changed)
	GameManager.glory_takeover.connect(_on_glory_takeover)
	GameManager.glory_required.connect(_on_glory_required)
	GameManager.kotoamatsukami_required.connect(_on_takeover_required)
	GameManager.uchiha_stance_entered.connect(_on_uchiha_stance_entered)
	# ── 新止水（天劫）专属信号 ──
	GameManager.phantom_changed.connect(_on_phantom_changed)
	GameManager.phantom_dodge_required.connect(_on_phantom_dodge_required)
	GameManager.backtrack_required.connect(_on_backtrack_required)
	GameManager.backtrack_performed.connect(_on_backtrack_performed)
	GameManager.hiroari_targets_required.connect(_on_hiroari_targets_required)
	GameManager.hiroari_used.connect(_on_hiroari_used)
	GameManager.hiano_interrupt_required.connect(_on_hiano_interrupt_required)
	# ── 奥伯龙 / 卡斯特 专属信号 ──
	GameManager.night_curtain_required.connect(_on_night_curtain_required)
	GameManager.night_curtain_activated.connect(_on_night_curtain)
	GameManager.dream_end_required.connect(_on_dream_end_required)
	GameManager.lake_blessing_required.connect(_on_lake_blessing_required)
	GameManager.sword_forge_required.connect(_on_sword_forge_required)
	GameManager.pilgrimage_shield_gained.connect(_on_pilgrimage_shield_gained)
	GameManager.sword_forge_unlocked_signal.connect(_on_sword_forge_unlocked)
	GameManager.sword_forge_used.connect(_on_sword_forge_used)
	GameManager.sword_forge_fallback.connect(_on_sword_forge_fallback)
	GameManager.lake_blessing_used.connect(_on_lake_blessing_used)
	GameManager.caliburn_used.connect(_on_caliburn_used)
	GameManager.dream_end_used.connect(_on_dream_end_used)

func _style_panels() -> void:
	hud.build(self, players_container)
	players_container.selected.connect(_seat_tapped)
	players_container.inspect.connect(_inspect_seat)
	players_container.hover.connect(_seat_hovered)
	for i in 3:
		var b: BattleOrb = [btn_rock,btn_scissors,btn_paper][i]
		b.set_hand(i+1)
	action_panel.move_child(btn_charge,-1)
	action_panel.alignment = BoxContainer.ALIGNMENT_END
	var track := get_node("ActionPanel/SkillsScroll") as ScrollContainer
	track.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	track.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_more_skills = S.button(action_panel,"›",false,25)
	_more_skills.custom_minimum_size = Vector2(38,64)
	_more_skills.size_flags_vertical = SIZE_SHRINK_CENTER
	_more_skills.hide()
	action_panel.move_child(_more_skills,1)
	var bar := track.get_h_scroll_bar()
	bar.value_changed.connect(func(value):
		var ending: bool = value+bar.page >= bar.max_value-2
		_more_skills.text = "‹" if ending else "›"
		_more_skills.tooltip_text = "回到首张" if ending else "更多技能 · 可横向滑动")
	_more_skills.pressed.connect(func():
		if bar.value+bar.page >= bar.max_value-2:
			track.scroll_horizontal = 0
		else:
			track.scroll_horizontal += roundi(bar.page*.88))

func _view_size() -> Vector2:
	return get_viewport_rect().size

func _modal_style(panel: Control) -> void:
	panel.add_theme_stylebox_override("panel",S.inset(S.Plate.Kind.FRAME,21))

func _has_modal() -> bool:
	return get_tree().get_first_node_in_group("battle_modal") != null

func _center_overlay(overlay: Control) -> void:
	_hide_hover()
	var mask := ColorRect.new()
	mask.color = Color("#060e25a9")
	mask.mouse_filter = MOUSE_FILTER_STOP
	mask.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mask.z_index = 13
	add_child(mask)
	overlay.tree_exited.connect(mask.queue_free,CONNECT_ONE_SHOT)
	overlay.z_index = 1
	overlay.add_to_group("battle_modal")
	_modal_style(overlay)
	for node in overlay.find_children("*","Button",true,false):
		if node is BattleChoices.Target or node.has_meta("choice_row"):
			continue
		var caption: String = node.text
		var primary := caption in ["继续游戏","继续观战","接管","招架","释放荣耀","剩余段数攻击同一人"]
		if caption.begins_with("确认") or caption.begins_with("闪避") or caption.begins_with("反击") or caption.begins_with("发动回溯"):
			primary = true
		if caption.begins_with("跳过") or caption.begins_with("放弃") or caption.begins_with("硬抗"):
			S.button_surface(node,S.Plate.Kind.LINK,false,14)
		else:
			S.style_button(node,primary,15)
		node.custom_minimum_size.y = maxf(node.custom_minimum_size.y,41)
		if node.get_parent() is HBoxContainer:
			node.custom_minimum_size.x = maxf(node.custom_minimum_size.x,138)
	for node in overlay.find_children("*","Label",true,false):
		if node.has_theme_font_override("font"):
			continue
		node.add_theme_color_override("font_color",S.IVORY)
		node.add_theme_font_override("font",S.font(500))
		node.add_theme_font_size_override("font_size",maxi(13,node.get_theme_font_size("font_size")))
	# 安卓字体回退、翻译换行、横屏尺寸变动都会改变最小高度，交给容器持续居中。
	overlay.custom_minimum_size.x = maxf(326,overlay.custom_minimum_size.x)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(overlay)
	S.reveal(mask,.14)

func _hide_hover() -> void:
	_tooltip_hovered_pid = -1
	if not _tooltip_fixed:
		_hide_skill_tooltip()

func _setup_turn_timer() -> void:
	_turn_timer = Timer.new()
	_turn_timer.one_shot = false
	_turn_timer.wait_time = 0.2
	_turn_timer.ignore_time_scale = true
	_turn_timer.timeout.connect(_on_turn_timer_tick)
	add_child(_turn_timer)

var _mode_dialog: PanelContainer
var _menu_dialog: PanelContainer

func _update_auto_rps_btn_style() -> void:
	hud.set_mode_text(GameManager.get_player(_human_player_id))
	if is_spectating and not _tower_theme_active:
		hud.mode.text = "观战选项"

func _on_auto_rps_toggled() -> void:
	if is_spectating and not _tower_theme_active:
		_watch_options()
		return
	var p := GameManager.get_player(_human_player_id)
	if p == null or not p.is_alive or is_spectating or is_instance_valid(_mode_dialog):
		return
	if p.is_ai_controlled and net_client:
		net_client.set_control_mode(PlayerState.ControlMode.MANUAL)
		return
	_mode_dialog = PanelContainer.new()
	var body := VBoxContainer.new()
	_mode_dialog.add_child(body)
	var title := S.label(body,"操作方式",18,S.GOLD,700)
	title.custom_minimum_size = Vector2(310,36)
	var captions := ["每次由你选择","获胜后由你行动","自动聚气，关键选择交给你","交给 AI，随时可以接管"]
	var count := 2 if net_client and not _tower_theme_active else 4
	for i in count:
		var b := S.button(body,"%s    ·    %s" % [BattleHud.INPUT_MODES[i],captions[i]],i==p.control_mode,14)
		S.button_surface(b,S.Plate.Kind.SLOT if i==p.control_mode else S.Plate.Kind.ROW,i==p.control_mode,14)
		b.set_meta("choice_row",true)
		b.custom_minimum_size = Vector2(322,46)
		b.pressed.connect(func():
			_mode_dialog.queue_free()
			if net_client:
				net_client.set_control_mode(i)
			else:
				GameManager.set_control_mode(_human_player_id,i)
				_control_changed())
	var cancel := S.button(body,"关闭")
	cancel.custom_minimum_size.y = 40
	cancel.pressed.connect(_mode_dialog.queue_free)
	_center_overlay(_mode_dialog)

var _odd_even_panel: HBoxContainer
var _palm_due := false
var _palm_tie := false

func _setup_odd_even_panel() -> void:
	_odd_even_panel = HBoxContainer.new()
	_odd_even_panel.name = "HandsPanel"
	_odd_even_panel.add_theme_constant_override("separation",12)
	_odd_even_panel.hide()
	add_child(_odd_even_panel)
	for palm in [true,false]:
		var b := BattleOrb.new()
		b.name = "Palm" if palm else "BackOfHand"
		_odd_even_panel.add_child(b)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.set_hand(4 if palm else 5)
		b.pressed.connect(_submit_palm.bind(palm))

func _submit_palm(palm: bool) -> void:
	if not _palm_due: return
	_palm_due = false
	_odd_even_panel.hide()
	_mark_decided(_human_player_id)
	SFXManager.play("gesture")
	if net_client:
		net_client.submit_odd_even(palm)
	else:
		GameManager.submit_odd_even(_human_player_id,palm)

func _refresh_palm_prompt() -> void:
	var human := GameManager.get_player(_human_player_id)
	var auto := (not net_client and GameManager.odd_even_auto) or (human and (human.is_ai_controlled or human.control_mode!=PlayerState.ControlMode.MANUAL))
	_odd_even_panel.visible = _palm_due and not auto
	if not _palm_due:
		phase_label.text = "等待其他玩家选择"
	elif auto:
		phase_label.text = "手心手背 · 自动选择"
	else:
		phase_label.text = "平局 · 重新选择" if _palm_tie else "手心手背 · 请选择"
	hud.set_hint()

func _on_menu_pressed() -> void:
	if is_instance_valid(_menu_dialog):
		return
	_menu_dialog = PanelContainer.new()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	_menu_dialog.add_child(body)
	var title := S.label(body,"返回主菜单",19,S.GOLD,700)
	title.custom_minimum_size = Vector2(310,30)
	var message := "离开后，本局进度将丢失。"
	if net_client:
		message = "联机计时继续，离开后由 AI 接管。"
	elif _tower_theme_active:
		message = "离开后可从本层起点继续。"
	var desc := S.label(body,message,14)
	desc.custom_minimum_size.y = 30
	for leave in [false,true]:
		var b := S.button(body,"确定返回" if leave else "继续游戏",not leave)
		b.custom_minimum_size.y = 43
		b.pressed.connect(func():
			_menu_dialog.queue_free()
			if leave:
				if net_client:
					NetworkManager.disconnect_from_game()
				GameManager.end_session()
				SceneManager.go_to("res://scenes/main_menu.tscn"))
	_center_overlay(_menu_dialog)

func _play_attack_effect(target_id: int) -> void:
	players_container.play_effect(target_id,"strike")

func _play_skill_effect(target_id: int, effect_type: int) -> void:
	if effect_type in [SkillEffect.EffectType.PARALYZE,SkillEffect.EffectType.KNOCKDOWN]:
		players_container.play_effect(target_id,"strike")

var _hit_counts := {}
var _more_skills: Button

func _show_damage_popup(target_id: int, amount: float, kind := "normal") -> void:
	var text := str(amount).trim_suffix(".0")
	var healing := kind == "heal"
	var color := S.JADE if healing else (S.GOLD if kind == "crit" else S.RUBY)
	var hit: int = _hit_counts.get(target_id,0)
	_hit_counts[target_id] = hit+1
	players_container.float_text(target_id,("+" if healing else "−") + text if amount > 0 else ("回复" if healing else "抵挡"),color,23,hit)

func setup_players(players: Array[PlayerState]) -> void:
	_human_player_id = -1
	_current_round = GameManager._current_round_number
	_elimination_log.clear()
	_elim_order = 0
	for p in players:
		if p.is_human:
			_human_player_id = p.player_id
			break
	if net_client and net_client.my_player_id >= 0:
		_human_player_id = net_client.my_player_id
	players_container.populate(players,_human_player_id)
	_player_cards = players_container.cards
	_log_filter_pid = -1
	_reset_log_filter(players)
	_rebuild_log_display()
	_update_auto_rps_btn_style()

func _reset_log_filter(players: Array[PlayerState]) -> void:
	hud.log_filter.clear()
	hud.log_filter.add_item("全部角色")
	hud.log_filter.set_item_metadata(0,-1)
	for p in players:
		hud.log_filter.add_item("%d · %s" % [p.player_id+1,p.character.character_name])
		hud.log_filter.set_item_metadata(hud.log_filter.item_count - 1,p.player_id)
		if p.player_id==_log_filter_pid: hud.log_filter.select(hud.log_filter.item_count-1)

var _skill_tooltip: PanelContainer
var _tooltip_hovered_pid := -1
var _tooltip_fixed := false

func _seat_tapped(pid: int) -> void:
	if target_panel.visible and _aim_index >= 0:
		_on_target_selected(pid,_aim_index)
	else:
		_inspect_seat(pid)

func _seat_hovered(pid: int, inside: bool) -> void:
	if OS.has_feature("mobile") or _tooltip_fixed:
		return
	_tooltip_hovered_pid = pid if inside else -1
	if not inside:
		_hide_skill_tooltip()
		return
	if target_panel.visible:
		_target_hint(pid)
		return
	await get_tree().create_timer(0.42).timeout
	if is_inside_tree() and _tooltip_hovered_pid == pid and not _tooltip_fixed and not target_panel.visible:
		_show_skill_tooltip(pid,false)

func _inspect_seat(pid: int) -> void:
	_show_skill_tooltip(pid,true)

func _show_skill_tooltip(pid: int, fixed := false) -> void:
	_hide_skill_tooltip()
	var p := GameManager.get_player(pid)
	var card: ArenaUnit = _player_cards.get(pid)
	if p == null or not card:
		return
	_tooltip_fixed = fixed
	_skill_tooltip = PanelContainer.new()
	_skill_tooltip.name = "SkillTooltip"
	var panel := _skill_tooltip
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",7)
	panel.add_child(body)
	var title := S.label(body,p.character.character_name,17,S.GOLD,700)
	title.custom_minimum_size = Vector2(314,25)
	var status := card.statuses()
	status.insert(0,"生命 %s  ·  气 %d  ·  距离 %d" % [p.hp,p.energy,card.distance])
	var brief := S.label(body,"  /  ".join(status),13,S.JADE)
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.clip_text = false
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(320,220)
	body.add_child(scroll)
	S.scroll_skin(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var skills: Array[SkillData] = p.character.skills.duplicate()
	for skill in p.get_all_skills():
		if skill not in skills:
			skills.append(skill)
	for sk in skills:
		var active := ActionRules.effective(p,sk)
		if active != sk and active in skills:
			continue
		var price := SkillArt.cost(p,active)
		if active.skill_name in p.lost_skills:
			price = "已失去"
		elif active.is_limited:
			price += " · 已用" if active.skill_name in p.limited_skills_used else " · 限定"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		list.add_child(row)
		SkillArt.framed(row,SkillArt.icon(p.character,active,p.gate_count>=8),44)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(words)
		var skill_title := S.label(words,"%s   ·   %s" % [active.skill_name,price],14,S.GOLD,700)
		skill_title.clip_text = false
		skill_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var desc := S.label(words,SkillArt.description(p,active),13,S.MIST)
		desc.clip_text = false
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if fixed:
		var close := S.button(body,"关闭")
		close.custom_minimum_size.y = 39
		close.pressed.connect(_hide_skill_tooltip)
		_center_overlay(panel)
	else:
		for child in panel.find_children("*","Control",true,false):
			child.mouse_filter = MOUSE_FILTER_IGNORE
		panel.mouse_filter = MOUSE_FILTER_IGNORE
		panel.z_index = 12
		_modal_style(panel)
		add_child(panel)
		panel.reset_size()
		panel.position = _calc_tooltip_pos(card,panel.size)

func _hide_skill_tooltip() -> void:
	if is_instance_valid(_skill_tooltip):
		_skill_tooltip.queue_free()
	_skill_tooltip = null
	_tooltip_fixed = false

func _skill_range_str(skill: SkillData) -> String:
	if ActionRules.targets_all(skill):
		return "全体"
	if not ActionRules.needs_target(skill):
		return "自身"
	if skill.max_range >= 999:
		return "全场"
	return "距离 %d" % skill.min_range if skill.min_range == skill.max_range else "距离 %d–%d" % [skill.min_range,skill.max_range]

func _calc_tooltip_pos(card: Control, panel_size: Vector2) -> Vector2:
	var card_pos := card.global_position
	var card_size := card.size
	var vs := _view_size()
	var view_width := vs.x
	var view_height := vs.y
	var gap := 8.0
	# 优先放卡片右侧
	var x := card_pos.x + card_size.x + gap
	if x + panel_size.x > view_width:
		# 放左侧
		x = card_pos.x - panel_size.x - gap
	if x < 0:
		x = gap
	# 垂直居中对齐卡片
	var y := card_pos.y - (panel_size.y - card_size.y) / 2.0
	if y < 4.0:
		y = 4.0
	if y + panel_size.y > view_height:
		y = view_height - panel_size.y - 4.0
	return Vector2(x, y)

func _refresh_player_card(player_id: int) -> void:
	var card: ArenaUnit = _player_cards.get(player_id)
	if card:
		card.refresh()

func _refresh_all_distances() -> void:
	_refresh_all_cards()

func _refresh_all_cards() -> void:
	var count := _player_cards.size()
	players_container.sync_seats()
	if _player_cards.size()!=count: _reset_log_filter(GameManager._players)
	for card: ArenaUnit in _player_cards.values():
		card.refresh()

func _show_all_thinking() -> void:
	for card: ArenaUnit in _player_cards.values():
		var p := card.player
		var active := p.current_gesture != PlayerState.Gesture.SKIP
		if net_client:
			active = p.player_id in net_client.frame.get("participants",[])
		if _in_tiebreak:
			active = p.player_id in _tiebreak_candidate_ids
		card.set_intent("思考" if active else "")
		if active and net_client and p.player_id in net_client.frame.get("decided",[]):
			card.set_intent("就绪")

func _hide_all_thinking() -> void:
	for card: ArenaUnit in _player_cards.values():
		card.set_intent("")

func _mark_decided(player_id: int) -> void:
	if player_id==_human_player_id:
		_gesture_due = false
		if _current_phase_for_timer==GameManager.GamePhase.ODD_EVEN_INPUT:
			_palm_due = false
			_refresh_palm_prompt()
		else:
			_refresh_gesture_prompt()
	var card: ArenaUnit = _player_cards.get(player_id)
	if card:
		card.set_intent("就绪")

func _on_filter_button_pressed(pid: int) -> void:
	_log_filter_pid = pid
	_rebuild_log_display()

func _rebuild_log_display() -> void:
	for row in _log_rows:
		row.queue_free()
	_log_rows.clear()
	for entry in _log_entries:
		var ep: int = entry.get("pid", -1)
		if _log_filter_pid != -1 and ep != -1 and ep != _log_filter_pid:
			continue
		_add_log_row(entry["text"], entry["type"], entry.get("details", []))
	await get_tree().process_frame
	log_scroll.scroll_vertical = log_scroll.get_v_scroll_bar().max_value

func _add_log_row(text: String, log_type: int, details: Array) -> PanelContainer:
	var colors: Array = LOG_COLORS[log_type]
	var row := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(colors[0],.47)
	s.border_color = Color(colors[2],.64)
	s.border_width_left = 2
	s.set_corner_radius_all(3)
	s.content_margin_left = 8.0; s.content_margin_right = 8.0
	s.content_margin_top  = 4.0; s.content_margin_bottom = 4.0
	row.add_theme_stylebox_override("panel", s)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	row.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = text
	title_lbl.add_theme_font_override("font",S.font(650))
	title_lbl.add_theme_font_size_override("font_size",13)
	title_lbl.add_theme_color_override("font_color", colors[2])
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title_lbl)

	for det in details:
		var d_lbl := Label.new()
		d_lbl.text = "  " + str(det)
		d_lbl.add_theme_font_override("font",S.font())
		d_lbl.add_theme_font_size_override("font_size",12)
		d_lbl.add_theme_color_override("font_color", colors[3])
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(d_lbl)

	log_vbox.add_child(row)
	_log_rows.append(row)
	return row

func _append_log(text: String, log_type: int = LT_PHASE, pid: int = -1, details: Array[String] = []) -> void:
	_log_entries.append({"text": text, "type": log_type, "pid": pid, "details": details.duplicate()})
	while _log_entries.size() > MAX_LOG_ENTRIES:
		_log_entries.pop_front()
		if _log_rows.size() > 0:
			_log_rows[0].queue_free()
			_log_rows.pop_front()
	if _log_filter_pid != -1 and pid != -1 and pid != _log_filter_pid:
		return
	_add_log_row(text, log_type, details)
	await get_tree().process_frame
	log_scroll.scroll_vertical = log_scroll.get_v_scroll_bar().max_value

func _append_log_detail(text: String) -> void:
	if _log_entries.is_empty():
		_append_log(text, LT_PHASE)
		return
	_log_entries[-1]["details"].append(text)
	var last_pid: int = _log_entries[-1].get("pid", -1)
	if _log_filter_pid != -1 and last_pid != -1 and last_pid != _log_filter_pid:
		return
	if not _log_rows.is_empty():
		var last_row: PanelContainer = _log_rows[-1]
		var vbox := last_row.get_child(0) as VBoxContainer
		if vbox:
			var colors: Array = LOG_COLORS[_log_entries[-1]["type"]]
			var d_lbl := Label.new()
			d_lbl.text = "  " + text
			d_lbl.add_theme_font_override("font",S.font())
			d_lbl.add_theme_font_size_override("font_size",12)
			d_lbl.add_theme_color_override("font_color", colors[3])
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_child(d_lbl)
	await get_tree().process_frame
	log_scroll.scroll_vertical = log_scroll.get_v_scroll_bar().max_value

# ── Skill availability ────────────────────────────────────────────────────────

func _can_use_skill_on_any(player: PlayerState, skill: SkillData) -> bool:
	return ActionRules.available(player, skill, GameManager.get_alive_players(), GameManager._distance_system)

func _make_skill_button(skill: SkillData, idx: int, can_use: bool) -> Button:
	var b := SkillCard.new()
	b.set_skill(skill,GameManager.get_player(_current_action_player_id),can_use)
	b.inspected.connect(_inspect_skill)
	b.pressed.connect(func():
		if not b.held and not _has_modal():
			_on_skill_button_pressed(idx,skill))
	return b

func _inspect_skill(card: SkillCard) -> void:
	if _has_modal() or not action_panel.visible:
		return
	_hide_skill_tooltip()
	_tooltip_fixed = true
	_skill_tooltip = PanelContainer.new()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	_skill_tooltip.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	row.custom_minimum_size.x = 355
	body.add_child(row)
	SkillArt.framed(row,card.art,112)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	var lines := card.tooltip_text.split("\n",false,1)
	var heading := S.label(info,(card.caption if lines.size() == 1 else lines[0]) + "   " + card.price,17,S.GOLD,700)
	heading.clip_text = false
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var desc := S.label(info,lines[-1],14,S.IVORY)
	desc.clip_text = false
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	S.button(body,"关闭").pressed.connect(_hide_skill_tooltip)
	_center_overlay(_skill_tooltip)

func _apply_tiebreak_card_styles(candidate_ids: Array[int]) -> void:
	for pid in _player_cards:
		if _player_cards[pid].player.is_alive:
			_player_cards[pid].modulate = Color.WHITE if pid in candidate_ids else Color(0.65,0.68,0.78,0.56)

func _restore_card_styles() -> void:
	for c: ArenaUnit in _player_cards.values():
		if c.player.is_alive:
			c.modulate = Color.WHITE

func _highlight_action_player(player_id: int) -> void:
	players_container.highlight(player_id)

func _clear_action_highlight() -> void:
	players_container.highlight(-1)

var _aim_index := -1
var _aim_skill: SkillData
var _aim_detail: Label
var _aim_id := -1
var _confirm: Button

func _show_target_panel(skill_index: int, skill: SkillData) -> void:
	_hide_skill_tooltip()
	for child in target_panel.get_children():
		target_panel.remove_child(child)
		child.queue_free()
	_aim_index = skill_index
	_aim_skill = skill
	_aim_id = -1
	var actor := GameManager.get_player(_current_action_player_id)
	var hp_cost := ActionRules.hp_cost(actor, skill)
	var choose := ActionRules.needs_target(skill)
	right_header_label.text = "选择目标" if choose else "确认技能"
	phase_label.text = "点选高亮目标" if choose else "确认技能"
	if _view_size().x >= 940:
		SkillArt.framed(target_panel,SkillArt.icon(actor.character,skill,actor.gate_count>=8),62)
	var summary := VBoxContainer.new()
	summary.custom_minimum_size.x = 148
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	target_panel.add_child(summary)
	var title := S.label(summary,SkillArt.short_name(skill),16,S.GOLD,700)
	title.tooltip_text = skill.skill_name
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.clip_text = false
	var resource_line := SkillArt.cost(actor,skill) + "  ·  " + _skill_range_str(skill)
	S.label(summary,resource_line,13,S.RUBY if hp_cost else S.JADE,600).custom_minimum_size.y = 22
	var effect := VBoxContainer.new()
	effect.size_flags_horizontal = SIZE_EXPAND_FILL
	target_panel.add_child(effect)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	effect.add_child(scroll)
	var desc := S.label(scroll,SkillArt.description(actor,skill),14,S.IVORY)
	desc.size_flags_horizontal = SIZE_EXPAND_FILL
	desc.clip_text = false
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aim_detail = S.label(effect,"点选场上高亮的角色" if choose else "确认后立即生效",13,S.JADE,600)
	_aim_detail.custom_minimum_size.y = 20
	_aim_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aim_detail.clip_text = false
	var ops := VBoxContainer.new()
	ops.custom_minimum_size.x = 104
	ops.alignment = BoxContainer.ALIGNMENT_CENTER
	target_panel.add_child(ops)
	_confirm = S.button(ops,"确认释放",true,15)
	_confirm.name = "ConfirmCast"
	_confirm.custom_minimum_size.y = 41
	_confirm.visible = not choose
	_confirm.pressed.connect(_commit_skill)
	var cancel := S.button(ops,"取消",false,15)
	cancel.name = "CancelTarget"
	cancel.custom_minimum_size.y = 40
	cancel.pressed.connect(_cancel_aim)
	players_container.aim(skill)
	if ActionRules.targets_all(skill):
		var affected := 0
		var allies := 0
		for unit: ArenaUnit in _player_cards.values():
			if unit.valid:
				affected += 1
				if unit.ally: allies += 1
		_aim_detail.text = "影响 %d 人" % affected
		if allies > 0:
			_aim_detail.text += "，含 %d 名队友" % allies
			_aim_detail.add_theme_color_override("font_color", S.RUBY)
	action_panel.hide()
	target_panel.show()
	hud.set_hint()

func _target_hint(pid: int) -> String:
	if not _aim_skill or not ActionRules.needs_target(_aim_skill):
		return ""
	var me := GameManager.get_player(_current_action_player_id)
	var p := GameManager.get_player(pid)
	var reason := ActionRules.target_issue(me, _aim_skill, p, GameManager._distance_system)
	if _aim_id == -1:
		_aim_detail.text = reason if not reason.is_empty() else "%s  ·  距离 %d" % [p.character.character_name,GameManager.get_distance(me.player_id,pid)]
		_aim_detail.add_theme_color_override("font_color", S.RUBY if reason else S.JADE)
	return reason

func _cancel_aim() -> void:
	_hide_skill_tooltip()
	if _aim_index < 0:
		return
	_clear_aim()
	if _current_phase_for_timer == GameManager.GamePhase.ACTION_INPUT:
		var actor := GameManager.get_player(_human_player_id)
		phase_label.text = "夜幕中 · 本回合伤害为 0" if actor and actor.night_curtain_active else "轮到你行动"
		action_panel.show()

func _clear_aim() -> void:
	_aim_index = -1
	_aim_id = -1
	_aim_skill = null
	target_panel.hide()
	players_container.aim(null)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _aim_index >= 0:
		_cancel_aim()
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed)
	if back:
		if _tooltip_fixed:
			_hide_skill_tooltip()
		elif _aim_index >= 0:
			_cancel_aim()
		elif is_instance_valid(_menu_dialog):
			_menu_dialog.queue_free()
		elif is_instance_valid(_mode_dialog):
			_mode_dialog.queue_free()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and not _has_modal():
		if _odd_even_panel.visible and event.keycode in [KEY_1,KEY_2]:
			_submit_palm(event.keycode==KEY_1)
		elif gesture_panel.visible and event.keycode in [KEY_1,KEY_2,KEY_3]:
			_on_gesture_pressed(event.keycode-KEY_1+1)
		elif action_panel.visible and event.keycode == KEY_SPACE:
			_on_charge_pressed()

# ── Turn timer ────────────────────────────────────────────────────────────────

func _start_turn_timer(duration := -1.0) -> void:
	var timeout := float(SettingsManager.gesture_timeout)
	if net_client:
		timeout = duration if duration >= 0 else float(net_client.frame.get("remaining", 0.0))
	if timeout <= 0:
		timer_badge.hide()
		timer_label.hide()
		return
	_timer_total_seconds = float(timeout)
	_turn_seconds_left = _timer_total_seconds
	_timer_start_msec = Time.get_ticks_msec()
	_update_timer_label()
	_turn_timer.start()

func _stop_turn_timer() -> void:
	_turn_timer.stop()
	hud.trim.remaining = 0.0
	timer_badge.hide()
	timer_label.hide()

func _update_timer_label() -> void:
	var secs := int(ceil(_turn_seconds_left))
	timer_label.text = "%d s" % secs
	hud.trim.remaining = _turn_seconds_left
	hud.trim.total = _timer_total_seconds
	timer_label.add_theme_color_override("font_color",S.GOLD if secs > 5 else S.RUBY)
	timer_badge.hide()
	timer_label.show()

var _current_phase_for_timer: int = -1

func _on_turn_timer_tick() -> void:
	# Use real wall-clock time so Engine.time_scale doesn't affect the countdown
	var elapsed_real := float(Time.get_ticks_msec() - _timer_start_msec) / 1000.0
	_turn_seconds_left = maxf(0.0, _timer_total_seconds - elapsed_real)
	if _turn_seconds_left <= 0:
		_turn_seconds_left = 0
		_update_timer_label()
		_turn_timer.stop()
		if not net_client and _human_player_id >= 0 and not is_spectating:
			var human := GameManager.get_player(_human_player_id)
			if human != null and human.is_alive:
				# 黑白配超时 → 随机选手心/手背
				if _current_phase_for_timer == GameManager.GamePhase.ODD_EVEN_INPUT:
					var rng_oe := RandomNumberGenerator.new()
					rng_oe.randomize()
					_submit_palm(rng_oe.randf() < 0.5)
				elif _current_phase_for_timer == GameManager.GamePhase.ACTION_INPUT and _human_player_id == _current_action_player_id:
					GameManager.submit_action(_human_player_id, PlayerState.ActionType.CHARGE, -1, -1)
				else:
					var gestures: Array[PlayerState.Gesture] = [PlayerState.Gesture.ROCK, PlayerState.Gesture.SCISSORS, PlayerState.Gesture.PAPER]
					var rng := RandomNumberGenerator.new()
					rng.randomize()
					var g: PlayerState.Gesture = gestures[rng.randi() % 3]
					if _in_tiebreak:
						GameManager.submit_tiebreak_gesture(_human_player_id, g)
					else:
						GameManager.submit_gesture(_human_player_id, g)
		return
	_update_timer_label()

# ── Phase changes ─────────────────────────────────────────────────────────────

func bind_client(client: NetworkGameClient) -> void:
	net_client = client
	GameManager.phase_id += 1
	GameManager._resolve_timer.stop()
	GameManager._players.clear()
	client.phase_changed.connect(_on_phase_changed)
	client.gesture_decided.connect(_mark_decided)
	client.gestures_revealed.connect(_on_gestures_revealed)
	client.action_result.connect(_on_action_result)
	client.full_state_received.connect(_on_full_state_sync)
	client.state_hash_received.connect(_on_state_hash_received)
	client.game_over_received.connect(_on_game_over_result)
	client.end_phase_bell_received.connect(_on_end_phase_bell_decision_required)
	client.ftg_intercept_received.connect(_on_ftg_intercept_required)
	client.rasengan_counter_received.connect(_on_rasengan_counter_required)
	client.project_skill_received.connect(_on_project_skill_required)
	client.phantom_dodge_received.connect(_on_phantom_dodge_required)
	client.backtrack_received.connect(_on_backtrack_required)
	client.hiroari_received.connect(_on_hiroari_targets_required)
	client.curtain_received.connect(_on_night_curtain_required)
	client.dream_end_received.connect(_on_dream_end_required)
	client.lake_blessing_received.connect(_on_lake_blessing_required)
	client.sword_forge_received.connect(_on_sword_forge_required)
	client.odd_even_received.connect(_on_odd_even_resolved)
	client.glory_received.connect(_on_glory_required)
	client.interrupt_received.connect(_on_hiano_interrupt_required)
	client.takeover_received.connect(_on_takeover_required)
	client.control_received.connect(_on_control_updated)
	client.prompt_received.connect(_on_net_prompt)
	client.cheer_received.connect(_on_cheer)

func _on_control_updated(pid: int, mode: int, delegated: bool) -> void:
	var player := GameManager.get_player(pid)
	if player:
		player.control_mode = mode
		player.is_ai_controlled = delegated
	if pid == _human_player_id:
		_control_changed()

var _gesture_due := false

func _control_changed() -> void:
	_update_auto_rps_btn_style()
	_refresh_gesture_prompt()
	if _current_phase_for_timer==GameManager.GamePhase.ODD_EVEN_INPUT: _refresh_palm_prompt()
	if _current_phase_for_timer==GameManager.GamePhase.ACTION_INPUT and _current_action_player_id==_human_player_id and _aim_index<0:
		_on_action_required(_human_player_id)

func _refresh_gesture_prompt() -> void:
	var extra := _current_phase_for_timer==GameManager.GamePhase.TIEBREAK_INPUT
	if not extra and _current_phase_for_timer!=GameManager.GamePhase.GESTURE_INPUT: return
	var human := GameManager.get_player(_human_player_id)
	var auto := human and (human.is_ai_controlled or human.control_mode!=PlayerState.ControlMode.MANUAL)
	gesture_panel.visible = _gesture_due and not auto
	if not _gesture_due:
		phase_label.text = "加赛进行中" if extra else "等待其他玩家出拳"
	elif auto:
		phase_label.text = "加赛 · 自动出拳" if extra else "自动出拳中"
	else:
		phase_label.text = "加赛 · 请出拳" if extra else "选择你的手势"
	hud.set_hint()

func _on_net_prompt(seconds: float) -> void:
	_clear_decision_dialogs()
	_start_turn_timer(seconds)

func _clear_decision_dialogs() -> void:
	for panel in [_glory_decision_dialog, _bell_decision_dialog, _sword_forge_dialog_step2, _ftg_intercept_dialog,
			_rasengan_counter_dialog, _project_dialog, _phantom_dodge_dialog, _backtrack_dialog,
			_hiroari_dialog, _hiano_dialog, _target_pick_dialog, _sword_forge_dialog]:
		if is_instance_valid(panel):
			panel.hide()
			panel.queue_free()
	_glory_decision_dialog = null
	_bell_decision_dialog = null
	_sword_forge_dialog_step2 = null
	_ftg_intercept_dialog = null
	_rasengan_counter_dialog = null
	_project_dialog = null
	_phantom_dodge_dialog = null
	_backtrack_dialog = null
	_hiroari_dialog = null
	_hiano_dialog = null
	_target_pick_dialog = null
	_sword_forge_dialog = null

func _on_takeover_required(pid: int, target_id: int) -> void:
	if pid != _human_player_id:
		return
	_dismiss_target_pick_dialog()
	_target_pick_dialog = PanelContainer.new()
	var col := VBoxContainer.new()
	_target_pick_dialog.add_child(col)
	BattleChoices.header(col,GameManager.get_player(pid),"别天神·夺舍","别天神   /   夺舍",
		"是否接管 %s 的能力？" % GameManager.get_player(target_id).character.character_name)
	for yes in [true, false]:
		var b := Button.new()
		b.text = "接管" if yes else "放弃"
		b.custom_minimum_size = Vector2(208,42)
		b.pressed.connect(func():
			_dismiss_target_pick_dialog()
			if net_client:
				net_client.submit_takeover(yes)
			else:
				GameManager.kotoamatsukami_made.emit(pid,yes))
		col.add_child(b)
	_center_overlay(_target_pick_dialog)

func _on_phase_changed(phase: GameManager.GamePhase, data: Dictionary = {}) -> void:
	_current_phase_for_timer = phase
	if _aim_index >= 0:
		_clear_aim()
	_hide_skill_tooltip()
	_hide_hover()
	if net_client:
		_clear_decision_dialogs()
		_stop_turn_timer()
		GameManager._current_phase = phase
	_current_round = int(data.get("round", _current_round)) if net_client else GameManager._current_round_number
	round_label.text = "R%d" % _current_round
	round_label.add_theme_font_size_override("font_size",14 if _current_round >= 100 else 16)
	# 每次阶段变化同步自动出拳按钮样式（跨层 setup_game 重置状态后自动纠正显示）
	_update_auto_rps_btn_style()
	if phase in [GameManager.GamePhase.ODD_EVEN_INPUT, GameManager.GamePhase.GESTURE_INPUT] and _last_logged_round != _current_round:
		_last_logged_round = _current_round
		Soundscape.update_pressure()
		if _current_round == 1:
			Soundscape.greet(GameManager.get_player(_human_player_id))
		_append_log("第 %d 回合" % _current_round, LT_PHASE)
	match phase:
		GameManager.GamePhase.ODD_EVEN_INPUT:
			_stop_turn_timer()
			_hide_all_thinking()
			gesture_panel.hide()
			action_panel.hide()
			target_panel.hide()
			_odd_even_panel.hide()
			var participants: Array = data.get("participants",GameManager._odd_even_participants)
			_palm_due = _human_player_id in participants and _human_player_id not in data.get("decided",[]) and not is_spectating
			_refresh_palm_prompt()
			_append_log("── 手心手背（黑白配）──" , LT_PHASE)
			_start_turn_timer()
			_show_all_thinking()

		GameManager.GamePhase.ODD_EVEN_RESOLVING:
			_stop_turn_timer()
			_hide_all_thinking()
			_odd_even_panel.hide()
			phase_label.text = "黑白配结算中..."

		GameManager.GamePhase.GESTURE_INPUT:
			_stop_turn_timer()
			_in_tiebreak = false
			_palm_tie = false
			_odd_even_panel.hide()
			_clear_action_highlight()
			_refresh_all_cards()
			round_label.text = "R%d" % _current_round
			phase_label.text = "选择你的手势"
			phase_label.add_theme_color_override("font_color", Color("#FFFDF5"))
			if is_spectating:
				right_header_label.text = "观战中"
			else:
				right_header_label.text = "选择手势"
			var human   := GameManager.get_player(_human_player_id)
			var alive   := human != null and human.is_alive
			var skipped := human != null and (human.current_gesture == PlayerState.Gesture.SKIP or human.paralyze_turns > 0)
			if net_client:
				skipped = _human_player_id not in data.get("participants", []) or _human_player_id in data.get("decided", [])
			_gesture_due = _human_player_id>=0 and alive and not skipped and not is_spectating
			_refresh_gesture_prompt()
			action_panel.hide()
			target_panel.hide()
			_pending_reveals.clear()
			_start_turn_timer()
			_show_all_thinking()

		GameManager.GamePhase.RESOLVING:
			_stop_turn_timer()
			_hide_all_thinking()
			gesture_panel.hide()
			_odd_even_panel.hide()
			_clear_action_highlight()
			phase_label.text = "结算中..."
			_play_all_gesture_reveals()

		GameManager.GamePhase.TIEBREAK_INPUT:
			_stop_turn_timer()
			_pending_reveals.clear()
			right_header_label.text = "加赛出拳"
			phase_label.add_theme_color_override("font_color", Color("#E24B4A"))
			# 客户端通过 data["candidates"] 获取加赛候选人（主机由 _on_tiebreak_started 直接设置）
			if data.has("candidates") and not (data["candidates"] as Array).is_empty():
				var cands: Array[int] = []
				for c in data["candidates"]:
					cands.append(int(c))
				_in_tiebreak = true
				_tiebreak_candidate_ids = cands
				_apply_tiebreak_card_styles(cands)
			_gesture_due = _human_player_id in _tiebreak_candidate_ids and not is_spectating and _human_player_id not in data.get("decided",[])
			_refresh_gesture_prompt()
			action_panel.hide()
			target_panel.hide()
			_start_turn_timer()
			_show_all_thinking()

		GameManager.GamePhase.TIEBREAK_RESOLVING:
			phase_label.text = "加赛结算中"
			_stop_turn_timer()
			_hide_all_thinking()
			_play_all_gesture_reveals()
			gesture_panel.hide()

		GameManager.GamePhase.ACTION_INPUT:
			_stop_turn_timer()
			right_header_label.text = "选择行动"
			phase_label.text = "行动阶段"
			var wid = data.get("winner_id", -1)
			print("[game_ui] _on_phase_changed ACTION_INPUT wid=%d, _human_player_id=%d, _current_action_player_id=%d" % [wid, _human_player_id, _current_action_player_id])
			if wid >= 0:
				_current_action_player_id = -1
				_on_action_required(wid)

		GameManager.GamePhase.PREPARATION:
			# 准备阶段：有准备技能（投影）的玩家按逆时针轮询释放
			# 无准备技能时 GameManager 会立即进入 ACTION_INPUT，此处仅更新提示
			_stop_turn_timer()
			action_panel.hide()
			target_panel.hide()
			gesture_panel.hide()
			phase_label.text = "准备阶段"
			phase_label.add_theme_color_override("font_color", Color("#185FA5"))
			right_header_label.text = "投影·准备"

		GameManager.GamePhase.APPLYING:
			_stop_turn_timer()
			action_panel.hide()
			target_panel.hide()

		GameManager.GamePhase.ELIMINATION:
			_stop_turn_timer()
			action_panel.hide()
			target_panel.hide()
			var elim_id: int = data.get("player_id", -1)
			if elim_id >= 0 and net_client:
				_on_player_eliminated(elim_id)

		GameManager.GamePhase.END_PHASE:
			phase_label.text = "结束阶段"
			phase_label.add_theme_color_override("font_color", Color("#6B3A2A"))
			_refresh_all_cards()

		GameManager.GamePhase.ROUND_END:
			if net_client:
				ClientStateSync.tick_delayed_damages()

		_:
			pass
	if phase==GameManager.GamePhase.ACTION_INPUT and not action_panel.visible and not target_panel.visible:
		hud.set_hint("等待胜者行动" if phase_label.text=="行动阶段" else "")
	else:
		hud.set_hint()
	if is_spectating and not _tower_theme_active:
		var pick := GameManager.get_player(_prediction)
		phase_label.text = "观战   ·   %d 人存活" % GameManager.get_alive_players().size()
		hud.set_hint(("看好   " + pick.character.character_name) if pick else "观战中   ·   点左下角预测胜者")
	phase_label.add_theme_color_override("font_color",S.IVORY)

var _last_logged_round := -1

# ── Signal handlers ───────────────────────────────────────────────────────────

var _pending_reveals: Array[Dictionary] = []
var _pending_odd_even_reveals: Array[Dictionary] = []
var _odd_even_reveal_results: Dictionary = {}  # pid → {is_winner: bool, choice: bool}

func _on_gesture_submitted(player_id: int, gesture: PlayerState.Gesture) -> void:
	if player_id == _human_player_id:
		gesture_panel.hide()
	var gesture_names: PackedStringArray = ["无", "石头", "剪刀", "布", "跳过"]
	var player := GameManager.get_player(player_id)
	var p_name := player.player_name if player else str(player_id)
	var gname: String = gesture_names[gesture] if gesture < gesture_names.size() else str(gesture)
	var prefix := "[加赛] " if _in_tiebreak else ""
	_pending_reveals.append({"player_id": player_id, "gesture": gesture, "p_name": p_name, "gname": gname, "prefix": prefix})
	_mark_decided(player_id)

func _play_all_gesture_reveals() -> void:
	for entry in _pending_reveals:
		players_container.reveal(entry.player_id,entry.gesture)
	_pending_reveals.clear()

func _on_round_resolved(result: Dictionary) -> void:
	if result["is_draw"]:
		_append_log("── 平局，重新出拳 ──", LT_PHASE)
		return
	var winners: Array = result["winners"] as Array
	if winners.size() == 1:
		var p := GameManager.get_player(int(winners[0]))
		_append_log("获胜方：%s" % (p.player_name if p else str(winners[0])), LT_WIN, int(winners[0]))
	else:
		var names: Array[String] = []
		for wid in winners:
			var p := GameManager.get_player(int(wid))
			names.append(p.player_name if p else str(wid))
		_append_log("多人获胜（%s），进入加赛" % ", ".join(PackedStringArray(names)), LT_WIN)

func _on_action_required(player_id: int) -> void:
	print("[game_ui] _on_action_required called player_id=%d, _human_player_id=%d" % [player_id, _human_player_id])
	# 高亮当前行动角色卡片（AI 也高亮：明确"轮到谁行动"）
	_refresh_all_cards()
	_highlight_action_player(player_id)
	if player_id != _human_player_id:
		hud.set_hint("等待 %s 行动" % GameManager.get_player(player_id).character.character_name)
		print("[game_ui] _on_action_required SKIP: player_id != _human_player_id")
		return
	_current_action_player_id = player_id
	hud.set_hint()
	phase_label.text = "轮到你行动"
	print("[game_ui] _on_action_required OK: showing action panel for player %d" % player_id)
	var player := GameManager.get_player(player_id)
	if player == null:
		return

	if player.control_mode==PlayerState.ControlMode.AUTO or player.is_ai_controlled:
		phase_label.text = "自动行动中"
		action_panel.hide()
		return
	if player.night_curtain_active:
		phase_label.text = "夜幕中 · 本回合伤害为 0"
	$ActionPanel/SkillsScroll.scroll_horizontal = 0
	_more_skills.hide()
	var gain := 1 + player.clone_count + player.charge_bonus
	btn_charge.set_charge(player,gain)
	if player.gate_count == 7:
		hud.set_hint()
		phase_label.text = "开八门 · 回复后持续燃烧"

	for child in skills_container.get_children():
		skills_container.remove_child(child)
		child.queue_free()

	# 击飞状态：只能聚气，隐藏所有技能按钮
	if player.knockdown_turns > 0:
		var kd_hint := Label.new()
		kd_hint.text = "— 击飞中，只能聚气 —"
		kd_hint.add_theme_font_size_override("font_size", 11)
		kd_hint.add_theme_color_override("font_color", Color("#7B4BA0"))
		kd_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skills_container.add_child(kd_hint)
		action_panel.show()
		_start_turn_timer()
		return

	var all_skills := player.get_all_skills()
	for i in range(all_skills.size()):
		var skill := ActionRules.effective(player,all_skills[i])
		if skill.skill_name == "投影":
			continue # 投影只能在准备阶段发动，保留原始技能索引。
		# 飞雷神拔除：仅当自身被飞雷神标记时才显示（水门不会被自己标记）
		if skill.skill_name == "飞雷神拔除" and player.ftg_marked_by.is_empty():
			continue
		var can_use := _can_use_skill_on_any(player, skill)
		skills_container.add_child(_make_skill_button(skill, i, can_use))
	_fit_skill_cards.call_deferred()

	action_panel.show()
	_start_turn_timer()

func _fit_skill_cards() -> void:
	var count := skills_container.get_child_count()
	if not is_inside_tree() or count == 0:
		return
	var w := action_panel.size.x-btn_charge.size.x-8.0
	var gap := 4 if count>=7 else 8
	skills_container.add_theme_constant_override("separation",gap)
	var available := floorf((w-gap*(count-1)-2)/count)
	_more_skills.visible = available < 72 and count > 1
	var side := 88.0 if _more_skills.visible else clampf(available,72,104)
	for b in skills_container.get_children():
		if b is SkillCard:
			b.custom_minimum_size.x = side

func _on_gesture_pressed(gesture: PlayerState.Gesture) -> void:
	gesture_panel.hide()
	if net_client:
		SFXManager.play("gesture")
		net_client.submit_gesture(gesture)
		_mark_decided(_human_player_id)
		_stop_turn_timer()
		return
	if _in_tiebreak:
		GameManager.submit_tiebreak_gesture(_human_player_id, gesture)
	else:
		GameManager.submit_gesture(_human_player_id, gesture)

func _on_charge_pressed() -> void:
	action_panel.hide()
	target_panel.hide()
	print("[game_ui] _on_charge_pressed: net_client=%s" % (net_client != null))
	if net_client:
		net_client.submit_action(PlayerState.ActionType.CHARGE, -1, -1)
		return
	GameManager.submit_action(_current_action_player_id, PlayerState.ActionType.CHARGE, -1, -1)

func _on_skill_button_pressed(skill_index: int, skill: SkillData) -> void:
	if not action_panel.visible:
		return
	var p := GameManager.get_player(_current_action_player_id)
	if not p or not _can_use_skill_on_any(p,skill):
		return
	if ActionRules.needs_target(skill) or ActionRules.targets_all(skill) or ActionRules.needs_confirmation(p,skill):
		_show_target_panel(skill_index,skill)
	else:
		_submit_skill_action(skill_index,skill,-1)

func _on_target_selected(target_id: int, skill_index: int) -> void:
	if not target_panel.visible or skill_index != _aim_index or not _aim_skill or not ActionRules.needs_target(_aim_skill):
		return
	_aim_id = -1
	if not _target_hint(target_id).is_empty():
		_confirm.hide()
		return
	_aim_id = target_id
	var actor := GameManager.get_player(_current_action_player_id)
	if ActionRules.needs_confirmation(actor,_aim_skill):
		players_container.aim(_aim_skill,target_id)
		phase_label.text = "确认技能"
		var target := GameManager.get_player(target_id)
		_aim_detail.text = "目标  ·  %s （可改选）" % target.character.character_name
		_confirm.show()
		return
	_commit_skill()

func _commit_skill() -> void:
	if _aim_index < 0 or not _aim_skill:
		return
	var actor := GameManager.get_player(_current_action_player_id)
	if not actor:
		return
	if ActionRules.needs_target(_aim_skill) and not _target_hint(_aim_id).is_empty():
		_cancel_aim()
		return
	_submit_skill_action(_aim_index,_aim_skill,_aim_id)

func _submit_skill_action(skill_index: int, skill: SkillData, target_id: int) -> void:
	var player := GameManager.get_player(_current_action_player_id)
	if not player:
		return
	var hp_paid := ActionRules.hp_cost(player,skill)
	_clear_aim()
	action_panel.hide()
	if net_client:
		net_client.submit_action(PlayerState.ActionType.USE_SKILL,skill_index,target_id,hp_paid)
	elif not GameManager.submit_action(_current_action_player_id,PlayerState.ActionType.USE_SKILL,skill_index,target_id,hp_paid):
		_on_action_required(_human_player_id)

func _on_skill_applied(logs: Array[Dictionary]) -> void:
	if logs.any(func(entry): return entry.get("result",{}).has("summon_id")):
		_refresh_all_cards()
	_hit_counts.clear()
	players_container.play_skill(logs)
	if net_client:
		SFXManager._on_skill_applied(logs)
	for entry in logs:
		var target := GameManager.get_player(entry["target_id"])
		var t_name := target.player_name if target else str(entry["target_id"])
		var attacker := GameManager.get_player(entry.get("attacker_id", -1))
		var a_name := attacker.player_name if attacker else "?"
		var s_name: String = entry.get("skill_name", "")
		var skill_tag := "【%s】" % s_name if s_name != "" else ""
		var effect_type: int = entry.get("effect_type", -1)
		var res: Dictionary  = entry.get("result", {})
		match effect_type:
			SkillEffect.EffectType.DAMAGE:
				var dealt: float    = res.get("damage_dealt", 0.0)
				var absorbed: float = res.get("shield_absorbed", 0.0)
				var remain: float   = res.get("remaining_hp", 0.0)
				var msg := "%s%s 攻击 %s：护盾吸收%.1f，造成%.1f伤，剩余HP %.1f" % [a_name, skill_tag, t_name, absorbed, dealt, remain] \
							if absorbed > 0 \
							else "%s%s 攻击 %s：造成 %.1f 伤害，剩余HP %.1f" % [a_name, skill_tag, t_name, dealt, remain]
				_append_log(msg, LT_DAMAGE, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_show_damage_popup(entry["target_id"], dealt, "normal")
			SkillEffect.EffectType.SHIELD:
				var sv: float = res.get("shield_value", 0.0)
				_append_log("%s%s 给 %s 施加%s" % [a_name, skill_tag, t_name, "全挡护盾" if sv == -1 else ("护盾 %.1f" % sv)], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
			SkillEffect.EffectType.CLONE_SHIELD:
				_append_log("%s%s 召唤影分身保护 %s（下次受击全挡，聚气+1）" % [a_name, skill_tag, t_name], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
			SkillEffect.EffectType.PARALYZE:
				_append_log("%s%s 麻痹 %s %d 回合" % [a_name, skill_tag, t_name, res.get("turns", 0)], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
			SkillEffect.EffectType.CHANGE_DISTANCE:
				var dir := "拉近" if res.get("delta", 0) < 0 else "拉远"
				_append_log("%s%s 与 %s 距离%s，当前: %d" % [a_name, skill_tag, t_name, dir, res.get("new_distance", 0)], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_all_distances()
			SkillEffect.EffectType.HEAL:
				_append_log("%s%s 治疗 %s：回复 %.1f HP，剩余HP %.1f" % [a_name, skill_tag, t_name, res.get("heal_amount", 0.0), res.get("remaining_hp", 0.0)], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
				_show_damage_popup(entry["target_id"], res.get("heal_amount", 0.0), "heal")
			SkillEffect.EffectType.DELAYED_DAMAGE:
				_append_log("%s%s 对 %s 挂载延迟伤害（%d回合后受 %.1f 伤）" % [a_name, skill_tag, t_name, res.get("delay", 1), res.get("damage", 0.0)], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
			SkillEffect.EffectType.UNLOCK_SKILL:
				var sname: String = res.get("skill_name", "")
				if sname != "":
					_append_log("%s%s 解锁 %s 的新技能【%s】" % [a_name, skill_tag, t_name, sname], LT_WIN, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
			SkillEffect.EffectType.FTG_MARK:
				var dealt: float = res.get("damage_dealt", 0.0)
				_append_log("🌀 %s%s 飞雷神标记 %s！受 %.1f 伤，剩余HP %.1f" % [a_name, skill_tag, t_name, dealt, res.get("remaining_hp", 0.0)], LT_DAMAGE, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)
				_show_damage_popup(entry["target_id"], dealt, "normal")
			SkillEffect.EffectType.FTG_CHARGE:
				_append_log("🌀 %s%s 为 %s 聚飞雷神标记（共%d个）" % [a_name, skill_tag, t_name, res.get("ftg_marks", 0)], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
			SkillEffect.EffectType.FTG_REMOVE:
				_append_log("🌀 %s%s 拔除 %s 的飞雷神标记" % [a_name, skill_tag, t_name], LT_STATUS, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
			SkillEffect.EffectType.NINE_TAILS:
				_append_log("🦊 %s%s 对 %s 释放漂泊九尾！" % [a_name, skill_tag, t_name], LT_WIN, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
			SkillEffect.EffectType.TRUE_DAMAGE:
				var tdealt: float = res.get("damage_dealt", 0.0)
				var tremain: float = res.get("remaining_hp", 0.0)
				_append_log("💫 %s%s 对 %s 造成 %.1f 真实伤害，剩余HP %.1f" % [a_name, skill_tag, t_name, tdealt, tremain], LT_DAMAGE, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_show_damage_popup(entry["target_id"], tdealt, "true")
			SkillEffect.EffectType.PIERCE_DAMAGE:
				var pdealt: float = res.get("damage_dealt", 0.0)
				var premain: float = res.get("remaining_hp", 0.0)
				var pcrit: bool   = res.get("crit", false)
				var pmsg := "⚔️ %s%s 断头台穿透 %s！%s造成 %.1f 伤，剩余HP %.1f" % [a_name, skill_tag, t_name, "暴击!" if pcrit else "", pdealt, premain]
				_append_log(pmsg, LT_DAMAGE, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_show_damage_popup(entry["target_id"], pdealt, "crit" if pcrit else "pierce")
			SkillEffect.EffectType.DEATH_SENTENCE:
				var rounds: Array = res.get("rounds", [])
				var wc: int = res.get("win_count", 0)
				var ik: bool = res.get("instant_kill", false)
				var dmg: float = res.get("damage_dealt", 0.0)
				var heal: float = res.get("total_heal", 0.0)
				var rem: float = res.get("remaining_hp", 0.0)
				# 7次猜拳结果：逐条清晰展示（每次猜拳独立成行，延迟滚动显示）
				_append_log("⚖️ %s%s 对 %s 发动断罪死！7次猜拳开始——" % [a_name, skill_tag, t_name], LT_PHASE, entry.get("attacker_id", -1))
				for i in range(rounds.size()):
					var r: Dictionary = rounds[i]
					var rwin: bool = r.get("win", false)
					var rcrit: bool = r.get("crit", false)
					var line: String
					if rwin:
						line = "  第%d次 ✊ 赢！%s%s" % [i + 1, "暴击×2 " if rcrit else "", "对 %s 造成 %.1f 伤" % [t_name, r.get("dmg", 0.0)]]
					else:
						line = "  第%d次 ✋ 输 — %s 回复 %.1f HP" % [i + 1, a_name, r.get("heal", 0.0)]
					_append_log(line, LT_STATUS if rwin else LT_DAMAGE, entry.get("attacker_id", -1))
					await get_tree().create_timer(0.18).timeout
				var summary := "⚖️ 断罪死结算：赢%d次" % wc
				if ik:
					summary += "，%s 被即死淘汰！" % t_name
				else:
					summary += "，%s 受 %.1f 伤，剩余HP %.1f" % [t_name, dmg, rem]
				if heal > 0:
					summary += "，%s 回复 %.1f HP" % [a_name, heal]
				_append_log(summary, LT_WIN, entry.get("attacker_id", -1))
				_refresh_player_card(entry["target_id"])
				_play_skill_effect(entry["target_id"], effect_type)

func _on_player_charged(player_id: int, new_energy: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.energy = new_energy
	_refresh_player_card(player_id)

func _on_energy_gathered(player_id: int, amount: int) -> void:
	var p := GameManager.get_player(player_id)
	if not p:
		return
	_append_log("%s 聚气 +%d  ·  现有 %d 气" % [p.player_name, amount, p.energy], LT_STATUS, player_id)
	if net_client:
		SFXManager.play("charge")
	players_container.play_effect(player_id,"aura")
	players_container.float_text(player_id,"+%d 气" % amount,S.GOLD,19)

func _on_player_eliminated(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.is_alive = false
	_elim_order += 1
	_elimination_log.append({
		"order":       _elim_order,
		"player_id":   player_id,
		"player_name": player.player_name if player else str(player_id),
		"round":       _current_round,
	})
	_append_log("★ %s 被淘汰！" % (player.player_name if player else str(player_id)), LT_WIN, player_id)
	var card: Control = _player_cards.get(player_id)
	if card:
		card.fall()
	_refresh_all_distances()
	if player_id == _human_player_id and not _tower_theme_active and (net_client or GameManager.allow_watch):
		_hide_skill_tooltip()
		if is_instance_valid(_mode_dialog): _mode_dialog.queue_free()
		is_spectating = true
		_update_auto_rps_btn_style()
		get_tree().create_timer(0.58).timeout.connect(_watch_options,CONNECT_ONE_SHOT)

func _on_cheer(pid: int, message: String) -> void:
	if _player_cards.has(pid):
		players_container.float_text(pid,message,S.GOLD,17)
		_append_log("%s   %s" % [GameManager.get_player(pid).player_name,message],LT_STATUS,pid)

func _watch_options() -> void:
	if not is_spectating or _finished or _has_modal() or GameManager.get_alive_players().size()<=1:
		return
	_watch_panel = PanelContainer.new()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	_watch_panel.add_child(body)
	S.label(body,"已离场   /   剩余 %d 人" % GameManager.get_alive_players().size(),20,S.GOLD,700).custom_minimum_size = Vector2(365,35)
	if _prediction < 0:
		S.button(body,"预测谁能赢").pressed.connect(_choose_prediction)
	else:
		var pick := GameManager.get_player(_prediction)
		S.label(body,"看好   "+pick.character.character_name,15,S.JADE).custom_minimum_size.y = 32
	if net_client:
		var cheers := GridContainer.new()
		cheers.columns = 2
		body.add_child(cheers)
		for text in NetworkProtocol.CHEERS:
			var option := S.button(cheers,text)
			option.size_flags_horizontal = SIZE_EXPAND_FILL
			option.disabled = Time.get_ticks_msec()-_last_cheer < 3000
			option.pressed.connect(func():
				if NetworkManager.is_connected_to_game:
					_last_cheer = Time.get_ticks_msec()
					net_client.client_send_chat.rpc_id(1,text)
				_watch_panel.queue_free())
	else:
		S.button(body,"立即结算").pressed.connect(func():
			_watch_panel.queue_free()
			GameManager.finish_watching(_human_player_id))
		S.button(body,"原阵容重开").pressed.connect(func():
			GameManager.end_session()
			SceneManager.go_to("res://scenes/main.tscn"))
	S.button(body,"继续观战",true).pressed.connect(_watch_panel.queue_free)
	_center_overlay(_watch_panel)

func _choose_prediction() -> void:
	_watch_panel.queue_free()
	_watch_panel = PanelContainer.new()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	_watch_panel.add_child(body)
	S.label(body,"看好谁   /   仅本局记录",17,S.GOLD,700).custom_minimum_size = Vector2(360,33)
	var ids := GameManager.get_alive_players().map(func(p): return p.player_id)
	BattleChoices.targets(body,ids,_human_player_id,func(id):
		var candidate := GameManager.get_player(id)
		if candidate.is_alive:
			_prediction = id
			hud.set_hint("看好   " + candidate.character.character_name)
		_watch_panel.queue_free())
	S.button(body,"取消").pressed.connect(_watch_panel.queue_free)
	_center_overlay(_watch_panel)

## 慈悲尖塔一次性被动祝福触发：刷新卡片图标（免死金牌触发后隐藏）
func _on_tower_blessing_triggered(player_id: int, blessing_name: String) -> void:
	var card: Control = _player_cards.get(player_id)
	if card:
		card.refresh()
		players_container.float_text(player_id, blessing_name + " 生效",S.GOLD,16)

func _on_game_over(winner_id: int, record: MatchRecord) -> void:
	gesture_panel.hide()
	action_panel.hide()
	target_panel.hide()
	# 慈悲尖塔模式：每层结束都触发 game_over，层推进由 TowerManager 处理，
	# 不跳转结算场景（否则与塔流程冲突导致崩溃）
	if GameManager.get("_is_tower_mode"):
		return
	_finish_battle(record,winner_id)

func _finish_battle(record: MatchRecord, winner_id: int) -> void:
	if _finished:
		return
	_finished = true
	_stop_turn_timer()
	if is_instance_valid(_watch_panel):
		_watch_panel.queue_free()
	SceneManager.pending_game_result = {
		"winner_id":winner_id,"elimination_log":_elimination_log.duplicate(true),
		"match_record":record,"round":_current_round,"prediction":_prediction,"local_id":_human_player_id
	}
	if not SettingsManager.reduced_fx and record and not record.stopped_early:
		await get_tree().create_timer(maxf(.68/SettingsManager.anim_speed,players_container.shift_remaining())).timeout
	if is_inside_tree():
		SceneManager.go_to("res://scenes/game_over.tscn")

func _on_tiebreak_started(candidate_ids: Array[int]) -> void:
	var already_in_tiebreak := _in_tiebreak
	_in_tiebreak = true
	_tiebreak_candidate_ids = candidate_ids.duplicate()
	_apply_tiebreak_card_styles(candidate_ids)
	if not already_in_tiebreak:
		var names: Array[String] = []
		for id in candidate_ids:
			var p := GameManager.get_player(id)
			names.append(p.player_name if p else str(id))
		_append_log("── 加赛开始（%s）──" % ", ".join(PackedStringArray(names)), LT_STATUS)

func _on_tiebreak_resolved(winner_id: int) -> void:
	_in_tiebreak = false
	_restore_card_styles()
	# restore phase label color
	phase_label.add_theme_color_override("font_color", Color("#FFFDF5"))
	var p := GameManager.get_player(winner_id)
	_append_log("── 加赛胜出：%s ──" % (p.player_name if p else str(winner_id)), LT_WIN)

# ── 黑白配（手心手背）UI 回调 ──────────────────────────────────
func _on_odd_even_started(participant_ids: Array[int]) -> void:
	_pending_odd_even_reveals.clear()
	_odd_even_reveal_results.clear()
	var names: Array[String] = []
	for id in participant_ids:
		var p := GameManager.get_player(id)
		names.append(p.player_name if p else str(id))
	_append_log("── 黑白配开始（%d人）──" % participant_ids.size(), LT_STATUS)

func _on_odd_even_resolved(choices: Dictionary, winners: Array[int], is_tie: bool) -> void:
	# 记录每个玩家的选择和是否胜出，供动画使用
	for pid in choices:
		var card: ArenaUnit = _player_cards.get(pid)
		if card:
			players_container.reveal(pid,4 if choices[pid] else 5)
			if pid in winners: players_container.float_text(pid,"晋级",S.GOLD,16)
	_palm_tie = is_tie
	if is_tie:
		_append_log("没有少数方，重新黑白配", LT_STATUS)
	elif net_client:
		_on_odd_even_finished(winners)

func _on_odd_even_finished(rps_participants: Array[int]) -> void:
	var names: Array[String] = []
	for id in rps_participants:
		var p := GameManager.get_player(id)
		names.append(p.player_name if p else str(id))
	if names.size() == 1:
		_append_log("── 黑白配结束，%s 单独晋级，无需出拳 ──" % names[0], LT_WIN)
	else:
		_append_log("── 黑白配结束，%d人进入石头剪刀布：%s ──" % [rps_participants.size(), ", ".join(PackedStringArray(names))], LT_WIN)

func _on_player_shielded(player_id: int, shield_value: float) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.shield = shield_value
	_refresh_player_card(player_id)

func _on_player_paralyzed(player_id: int, turns: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.paralyze_turns = turns
	_refresh_player_card(player_id)

func _on_player_knocked_down(player_id: int, turns: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.knockdown_turns = turns
	_refresh_player_card(player_id)

func _on_distance_changed(_from_id: int, _to_id: int, _new_distance: int) -> void:
	_refresh_all_distances()

func _on_player_skipped(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("%s 被麻痹，跳过本回合" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_delayed_damage_triggered(player_id: int, damage: float, remaining_hp: float) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.hp = remaining_hp
	var p_name := player.player_name if player else str(player_id)
	if damage > 0:
		_append_log("⏰ %s 延迟伤害触发，受 %.1f 伤，剩余HP %.1f" % [p_name, damage, remaining_hp], LT_DAMAGE, player_id)
		_play_attack_effect(player_id)
	else:
		_append_log("⏰ %s 延迟伤害被护盾完全抵挡" % p_name, LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_clone_destroyed(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("影分身：%s 的影分身被击破！" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_skill_unlocked(player_id: int, skill_name: String) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("✦ %s 永久解锁技能【%s】" % [player.player_name if player else str(player_id), skill_name], LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_bell_gained(player_id: int, bell_count: int) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("🔔 %s 获得一个钟（共%d个）" % [player.player_name if player else str(player_id), bell_count], LT_WIN, player_id)
	_refresh_player_card(player_id)

# ── 宇智波泉奈专属日志处理 ──
func _on_glory_unlocked_changed(player_id: int, unlocked: bool) -> void:
	var player := GameManager.get_player(player_id)
	if unlocked:
		_append_log("🏮 %s 的【宇智波的荣耀】已解锁！持有4气时可在他人回合夺取行动权" % (player.player_name if player else str(player_id)), LT_WIN, player_id)
	else:
		_append_log("🏮 %s 的【宇智波的荣耀】已消耗，需重新聚满4气解锁" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_glory_takeover(caster_id: int, target_id: int, damage: float, absorbed: float, clone_broken: bool) -> void:
	var caster := GameManager.get_player(caster_id)
	var target := GameManager.get_player(target_id)
	var c_name := caster.player_name if caster else str(caster_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("🏮 %s 触发【宇智波的荣耀】！%s 本回合失去所有技能并受到 %d 伤，本回合行动权归 %s！" % [c_name, t_name, int(damage), c_name], LT_WIN, caster_id)
	_refresh_player_card(caster_id)
	if target:
		_refresh_player_card(target_id)

var _glory_decision_dialog: PanelContainer = null

func _on_glory_required(player_id: int, target_id: int) -> void:
	if player_id != _human_player_id:
		return
	_show_glory_decision_dialog(player_id, target_id)

func _show_glory_decision_dialog(player_id: int, target_id: int) -> void:
	if _glory_decision_dialog != null:
		_glory_decision_dialog.queue_free()
	_glory_decision_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_glory_decision_dialog.add_child(vbox)
	BattleChoices.header(vbox,GameManager.get_player(player_id),"宇智波的荣耀","宇智波的荣耀",
		"夺取 %s 的本回合行动权并造成 2 点伤害。" % GameManager.get_player(target_id).character.character_name)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var btn_yes := Button.new()
	btn_yes.text = "释放荣耀"
	btn_yes.add_theme_font_size_override("font_size", 14)
	btn_yes.pressed.connect(func():
		if net_client:
			net_client.submit_glory_decision(true)
		else:
			GameManager.submit_glory_decision(player_id, true)
		if _glory_decision_dialog:
			_glory_decision_dialog.queue_free()
			_glory_decision_dialog = null
	)
	hbox.add_child(btn_yes)

	var btn_no := Button.new()
	btn_no.text = "跳过"
	btn_no.add_theme_font_size_override("font_size", 14)
	btn_no.pressed.connect(func():
		if net_client:
			net_client.submit_glory_decision(false)
		else:
			GameManager.submit_glory_decision(player_id, false)
		if _glory_decision_dialog:
			_glory_decision_dialog.queue_free()
			_glory_decision_dialog = null
	)
	hbox.add_child(btn_no)

	_center_overlay(_glory_decision_dialog)

func _on_uchiha_stance_entered(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("🌀 %s 进入宇智波流招架状态" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_counter_stance_entered(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("🛡 %s 进入防反状态" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_counter_stance_triggered(target_id: int, attacker_id: int) -> void:
	var target := GameManager.get_player(target_id)
	var attacker := GameManager.get_player(attacker_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("⚔ %s 防反触发！减半伤害+获得1气+反击%s 1伤" % [t_name, attacker.player_name if attacker else str(attacker_id)], LT_DAMAGE, target_id)
	_refresh_player_card(target_id)
	if attacker:
		_refresh_player_card(attacker_id)

func _on_counter_stance_ended(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("🛡 %s 防反状态结束" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_skill_disabled(player_id: int, turns: int) -> void:
	var player := GameManager.get_player(player_id)
	if turns > 0:
		_append_log("🔒 %s 被封技 %d 回合" % [player.player_name if player else str(player_id), turns], LT_STATUS, player_id)
	else:
		_append_log("🔓 %s 封技解除" % (player.player_name if player else str(player_id)), LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_player_invincible(player_id: int, turns: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.invincible_turns = turns
	_append_log("✦ %s 进入无敌状态（%d回合）" % [player.player_name if player else str(player_id), turns], LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_player_burning(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.burning = true
	_append_log("🔥 %s 进入燃烧状态" % (player.player_name if player else str(player_id)), LT_DAMAGE, player_id)
	_refresh_player_card(player_id)

func _on_player_berserker(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.berserker = true
	_append_log("💥 %s 进入狂战士状态" % (player.player_name if player else str(player_id)), LT_DAMAGE, player_id)
	_refresh_player_card(player_id)

func _on_gate_changed(player_id: int, gate_count: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.gate_count = gate_count
	_append_log("🚪 %s 八门开到第%d门" % [player.player_name if player else str(player_id), gate_count], LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_eighth_gate_opened(player_id: int) -> void:
	players_container.show_signature(player_id,"八门遁甲",player_id,S.RUBY)
	var player := GameManager.get_player(player_id)
	_append_log("★ %s 八门全开！回复10HP，获得【夜凯】【夕象】，进入燃烧+狂战士状态！" % (player.player_name if player else str(player_id)), LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_skill_lost(player_id: int, skill_name: String) -> void:
	var player := GameManager.get_player(player_id)
	if player and not player.lost_skills.has(skill_name):
		player.lost_skills.append(skill_name)
	_append_log("✖ %s 永久失去技能【%s】" % [player.player_name if player else str(player_id), skill_name], LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_burn_damage_triggered(player_id: int, damage: float, remaining_hp: float, reason: String) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.hp = remaining_hp
	_append_log("🔥 %s 因%s失去%.1fHP，剩余HP %.1f" % [player.player_name if player else str(player_id), reason, damage, remaining_hp], LT_DAMAGE, player_id)
	_refresh_player_card(player_id)
	_play_attack_effect(player_id)

# ── 波风水门专属信号处理 ────────────────────────────────────────────
func _on_ftg_marks_changed(player_id: int, marks: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.ftg_marks = marks
	_refresh_player_card(player_id)

func _on_ftg_mark_applied(target_id: int, attacker_id: int) -> void:
	var target := GameManager.get_player(target_id)
	var attacker := GameManager.get_player(attacker_id)
	if target:
		if not target.ftg_marked_by.has(attacker_id):
			target.ftg_marked_by.append(attacker_id)
	_refresh_player_card(target_id)

func _on_ftg_mark_removed(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.ftg_marked_by.clear()
	_append_log("🌀 %s 拔除了飞雷神标记" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_ftg_swap_triggered(swapper_id: int, swapped_id: int, original_target_id: int) -> void:
	var swapper := GameManager.get_player(swapper_id)
	var swapped := GameManager.get_player(swapped_id)
	_append_log("🌀 %s 与 %s 换位！%s 替代 %s 成为技能目标" % [
		swapper.player_name if swapper else str(swapper_id),
		swapped.player_name if swapped else str(swapped_id),
		swapped.player_name if swapped else str(swapped_id),
		"原目标"
	], LT_STATUS, swapper_id)
	_refresh_player_card(swapper_id)
	_refresh_player_card(swapped_id)
	_refresh_all_distances()

func _on_ftg_dodge_triggered(player_id: int, attacker_id: int) -> void:
	var player := GameManager.get_player(player_id)
	var attacker := GameManager.get_player(attacker_id)
	_append_log("🌀 %s 闪避 %s 的攻击！" % [
		player.player_name if player else str(player_id),
		attacker.player_name if attacker else str(attacker_id)
	], LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_nine_tails_stage_changed(player_id: int, stage: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.nine_tails_stage = stage
	_refresh_player_card(player_id)

func _on_nine_tails_invincible_started(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.nine_tails_invincible = true
	_append_log("🦊 %s 进入九尾无敌状态！" % (player.player_name if player else str(player_id)), LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_nine_tails_invincible_ended(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	if player:
		player.nine_tails_invincible = false
	_append_log("🦊 %s 九尾无敌结束" % (player.player_name if player else str(player_id)), LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_nine_tails_attack(player_id: int, stage: int, damage: float, target_ids: Array[int]) -> void:
	var player := GameManager.get_player(player_id)
	var stage_names: Array = ["", "咆哮", "大爪", "尾兽玉"]
	var stage_name: String = stage_names[stage] if stage < stage_names.size() else "?"
	var target_names: Array[String] = []
	for tid in target_ids:
		var tp := GameManager.get_player(tid)
		target_names.append(tp.player_name if tp else str(tid))
		_refresh_player_card(tid)
	_append_log("🦊 %s 九尾·%s 对 %s 造成 %.1f 伤害" % [
		player.player_name if player else str(player_id),
		stage_name,
		", ".join(target_names) if target_names.size() > 0 else "无目标",
		damage
	], LT_DAMAGE, player_id)

func _on_end_phase_bell_decision_required(player_id: int, bell_count: int) -> void:
	# 只有人类玩家才弹确认框
	if player_id != _human_player_id:
		return
	# 弹出招架确认对话框
	_show_bell_decision_dialog(player_id, bell_count)

var _bell_decision_dialog: PanelContainer = null

func _show_bell_decision_dialog(player_id: int, bell_count: int) -> void:
	if _bell_decision_dialog != null:
		_bell_decision_dialog.queue_free()
	_bell_decision_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_bell_decision_dialog.add_child(vbox)
	BattleChoices.header(vbox,GameManager.get_player(player_id),"招架","招架   /   消耗 1 钟",
		"本回合结束时进入招架，钟将从 %d 减至 %d。" % [bell_count,bell_count-1])

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox)

	var btn_yes := Button.new()
	btn_yes.text = "招架"
	btn_yes.add_theme_font_size_override("font_size", 14)
	btn_yes.pressed.connect(func():
		if net_client:
			net_client.submit_bell_decision(player_id, true)
		else:
			GameManager.submit_bell_decision(player_id, true)
		if _bell_decision_dialog:
			_bell_decision_dialog.queue_free()
			_bell_decision_dialog = null
	)
	hbox.add_child(btn_yes)

	var btn_no := Button.new()
	btn_no.text = "跳过"
	btn_no.add_theme_font_size_override("font_size", 14)
	btn_no.pressed.connect(func():
		if net_client:
			net_client.submit_bell_decision(player_id, false)
		else:
			GameManager.submit_bell_decision(player_id, false)
		if _bell_decision_dialog:
			_bell_decision_dialog.queue_free()
			_bell_decision_dialog = null
	)
	hbox.add_child(btn_no)

	_center_overlay(_bell_decision_dialog)

## 血付弹窗（回调模式）：玩家选择用多少血支付，确认后携带 hp_paid 提交行动
## 血付完成：刷新玩家卡片并记录日志
func _on_hp_payment_made(player_id: int, hp_paid: float) -> void:
	if hp_paid <= 0:
		return
	var player := GameManager.get_player(player_id)
	var p_name := player.player_name if player else str(player_id)
	_append_log("%s 用 %.1f 点生命值代替气支付" % [p_name, hp_paid], LT_STATUS, player_id)
	_refresh_player_card(player_id)


# ── 飞雷神拦截弹窗 ──────────────────────────────────────────────────

var _ftg_intercept_dialog: PanelContainer = null
## 暂存当前拦截上下文（供换位目标选择用）
var _ftg_intercept_ctx: Dictionary = {}

func _on_ftg_intercept_required(target_id: int, attacker_id: int, marked_player_ids: Array[int], attacker_is_marked: bool) -> void:
	# 只有人类玩家才弹窗
	if target_id != _human_player_id:
		return
	_ftg_intercept_ctx = {
		"target_id": target_id,
		"attacker_id": attacker_id,
		"marked_player_ids": marked_player_ids,
		"attacker_is_marked": attacker_is_marked,
	}
	_show_ftg_intercept_dialog(target_id, attacker_id, marked_player_ids, attacker_is_marked)

func _show_ftg_intercept_dialog(target_id: int, attacker_id: int, marked_player_ids: Array[int], attacker_is_marked: bool) -> void:
	if _ftg_intercept_dialog != null:
		_ftg_intercept_dialog.queue_free()
	_ftg_intercept_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_ftg_intercept_dialog.add_child(vbox)
	var attacker := GameManager.get_player(attacker_id)
	BattleChoices.header(vbox,GameManager.get_player(target_id),"飞雷神","飞雷神   /   迎击",
		"%s 发动了攻击。可与已标记的角色换位，由对方承受本次攻击。" % attacker.character.character_name)
	if not marked_player_ids.is_empty():
		BattleChoices.targets(vbox,marked_player_ids,target_id,func(pid):
			_submit_ftg_intercept_choice(GameManager.FTGChoice.SWAP,pid))

	# ── 闪避按钮 ──
	if attacker_is_marked:
		var minato := GameManager.get_player(target_id)
		var can_dodge := minato != null and minato.energy >= 2
		var btn_dodge := Button.new()
		if can_dodge:
			btn_dodge.text = "闪避此次攻击，可再消耗 2 气反击"
		else:
			btn_dodge.text = "仅闪避此次攻击（反击需 2 气）"
		btn_dodge.add_theme_font_size_override("font_size", 13)
		btn_dodge.pressed.connect(func():
			_submit_ftg_intercept_choice(GameManager.FTGChoice.DODGE, -1)
		)
		vbox.add_child(btn_dodge)

	# ── 跳过按钮 ──
	var btn_skip := Button.new()
	btn_skip.text = "跳过（不使用飞雷神）"
	btn_skip.add_theme_font_size_override("font_size", 13)
	btn_skip.pressed.connect(func():
		_submit_ftg_intercept_choice(GameManager.FTGChoice.SKIP, -1)
	)
	vbox.add_child(btn_skip)

	_center_overlay(_ftg_intercept_dialog)

func _submit_ftg_intercept_choice(choice: int, swap_target_id: int) -> void:
	var target_id: int = _ftg_intercept_ctx.get("target_id", -1)
	_dismiss_ftg_intercept_dialog()
	if target_id < 0:
		return
	if net_client:
		net_client.submit_ftg_intercept(target_id, choice, swap_target_id)
	else:
		GameManager.submit_ftg_intercept(target_id, choice, swap_target_id)

func _dismiss_ftg_intercept_dialog() -> void:
	if _ftg_intercept_dialog:
		_ftg_intercept_dialog.queue_free()
		_ftg_intercept_dialog = null
	_ftg_intercept_ctx.clear()


## ── 闪避后螺旋丸反击二次确认弹窗 ─────────────────────────────────

var _rasengan_counter_dialog: PanelContainer = null
var _rasengan_counter_ctx: Dictionary = {}

## 闪避成功后，征求玩家是否消耗2气释放螺旋丸反击
func _on_rasengan_counter_required(target_id: int, attacker_id: int, minato_energy: int) -> void:
	if target_id != _human_player_id:
		return
	_rasengan_counter_ctx = {
		"target_id": target_id,
		"attacker_id": attacker_id,
		"minato_energy": minato_energy,
	}
	_show_rasengan_counter_dialog(target_id, attacker_id, minato_energy)

func _show_rasengan_counter_dialog(target_id: int, attacker_id: int, minato_energy: int) -> void:
	if _rasengan_counter_dialog != null:
		_rasengan_counter_dialog.queue_free()
	_rasengan_counter_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_rasengan_counter_dialog.add_child(vbox)
	var a_name := GameManager.get_player(attacker_id).character.character_name
	BattleChoices.header(vbox,GameManager.get_player(target_id),"螺旋丸","螺旋丸   /   反击",
		"成功闪避了 %s 的攻击。还剩 %d 气。" % [a_name,minato_energy])

	var btn_yes := Button.new()
	btn_yes.text = "反击：对 %s 释放螺旋丸（3伤，消耗2气）" % a_name
	btn_yes.add_theme_font_size_override("font_size", 13)
	btn_yes.pressed.connect(func():
		_submit_rasengan_counter(true)
	)
	vbox.add_child(btn_yes)

	var btn_no := Button.new()
	btn_no.text = "放弃反击（保留能量）"
	btn_no.add_theme_font_size_override("font_size", 13)
	btn_no.pressed.connect(func():
		_submit_rasengan_counter(false)
	)
	vbox.add_child(btn_no)

	_center_overlay(_rasengan_counter_dialog)

func _submit_rasengan_counter(use_counter: bool) -> void:
	var target_id: int = _rasengan_counter_ctx.get("target_id", -1)
	_dismiss_rasengan_counter_dialog()
	if target_id < 0:
		return
	if net_client:
		net_client.submit_rasengan_counter(target_id, use_counter)
	else:
		GameManager.submit_rasengan_counter(target_id, use_counter)

func _dismiss_rasengan_counter_dialog() -> void:
	if _rasengan_counter_dialog:
		_rasengan_counter_dialog.queue_free()
		_rasengan_counter_dialog = null
	_rasengan_counter_ctx.clear()


# ── 卫宫·投影弹窗 ──────────────────────────────────────────────────
## 投影：准备阶段选择目标玩家与技能（消耗1气，永久保留至用掉为止）
## 弹窗分两步：第一步选目标，第二步选技能（含被动技）
var _project_dialog: PanelContainer = null
var _project_ctx: Dictionary = {}

func _on_project_skill_required(player_id: int, target_ids: Array[int]) -> void:
	# 只有人类玩家才弹窗（AI 由 GameManager 自动决策）
	if player_id != _human_player_id:
		return
	_project_ctx = {"player_id": player_id, "target_ids": target_ids}
	_show_project_target_step(player_id, target_ids)

## 第一步：选择投影目标玩家
func _show_project_target_step(player_id: int, target_ids: Array[int]) -> void:
	_dismiss_project_dialog()
	_project_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_project_dialog.add_child(vbox)
	BattleChoices.header(vbox,GameManager.get_player(player_id),"投影","投影   /   选择角色",
		"先预览对方的技能，确认后消耗 1 气。复制的技能可以使用一次。")
	BattleChoices.targets(vbox,target_ids,player_id,func(tid):
		_project_ctx.target_id = tid
		_show_project_skill_step(player_id,tid))
	S.button(vbox,"跳过投影").pressed.connect(_submit_project_choice.bind(-1,""))
	_center_overlay(_project_dialog)

func _show_project_skill_step(player_id: int, target_id: int) -> void:
	_dismiss_project_dialog()
	var target := GameManager.get_player(target_id)
	if not target:
		_submit_project_choice(-1, "")
		return
	_project_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_project_dialog.add_child(vbox)
	var actor := GameManager.get_player(player_id)
	BattleChoices.header(vbox,actor,"投影","投影   /   " + target.character.character_name,
		"点选技能支付 1 气。卡片上的费用在之后施放时支付。")
	var list := BattleChoices.list(vbox)
	for skill in target.get_all_skills():
		if not GameManager.projection_candidate(target,skill.resource_path):
			continue
		var tag := SkillArt.cost(null,skill) + "   ·   " + _skill_range_str(skill)
		var issue := ActionRules.projection_issue(actor,skill)
		var btn := BattleChoices.option(list,target,skill,issue if issue else tag)
		btn.disabled = not issue.is_empty()
		if btn.disabled:
			btn.modulate = Color(0.72,0.77,0.85)
		btn.pressed.connect(_submit_project_choice.bind(target_id,skill.resource_path))
	if not list.get_child_count():
		S.label(list,"对方暂无可投影技能",14,S.MIST)
	S.button(vbox,"返回选人").pressed.connect(_show_project_target_step.bind(player_id,_project_ctx.target_ids))
	_center_overlay(_project_dialog)

func _submit_project_choice(target_id: int, skill_path: String) -> void:
	var player_id: int = _project_ctx.get("player_id", -1)
	_dismiss_project_dialog()
	if player_id < 0:
		return
	# 网络对局：主机侧由 RPC client_submit_project_skill 转发到 GameManager；
	# 本地对局：直接 emit project_skill_made 信号（GameManager 已连接 _on_project_skill_made）
	if net_client:
		net_client.submit_project_skill(player_id, target_id, skill_path)
	else:
		GameManager.submit_project_skill(player_id, target_id, skill_path)

func _dismiss_project_dialog() -> void:
	if _project_dialog:
		_project_dialog.queue_free()
		_project_dialog = null

## 投影完成（本机回显或网络同步）：刷新卡片并记日志
func _on_project_skill_made(player_id: int, target_id: int, skill_path: String) -> void:
	var player := GameManager.get_player(player_id)
	var target := GameManager.get_player(target_id)
	if skill_path == "" or target_id < 0:
		var p_name := player.player_name if player else str(player_id)
		_append_log("%s 跳过了投影" % p_name, LT_STATUS, player_id)
		return
	var skill_res := load(skill_path) as SkillData
	if skill_res == null:
		return
	var p_name := player.player_name if player else str(player_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("⚔ %s 投影了 %s 的技能【%s】" % [p_name, t_name, skill_res.skill_name], LT_WIN, player_id)
	_refresh_player_card(player_id)

## 投影技能获得（投影成功）
func _on_projected_skill_gained(player_id: int, skill_name: String) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("⚔ %s 获得了投影技能【%s】（本回合可用，使用后消失）" % [
		player.player_name if player else str(player_id), skill_name
	], LT_WIN, player_id)
	_refresh_player_card(player_id)

## 投影技能使用后消失
func _on_projected_skill_lost(player_id: int, skill_name: String) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("⚔ %s 的投影技能【%s】已用完消失" % [
		player.player_name if player else str(player_id), skill_name
	], LT_STATUS, player_id)
	_refresh_player_card(player_id)

# ── 卫宫·无限剑制信号 ───────────────────────────────────────────────

func _on_binding_field_started(player_id: int, turns: int, target_ids: Array[int]) -> void:
	var player := GameManager.get_player(player_id)
	var target_names: Array[String] = []
	for tid in target_ids:
		var tp := GameManager.get_player(tid)
		target_names.append(tp.player_name if tp else str(tid))
		_refresh_player_card(tid)
	var p_name := player.player_name if player else str(player_id)
	_append_log("🗡 %s 展开无限剑制结界（%d回合），锁定敌人：%s" % [
		p_name, turns, ", ".join(target_names) if not target_names.is_empty() else "无"
	], LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_binding_field_ended(player_id: int) -> void:
	var player := GameManager.get_player(player_id)
	var p_name := player.player_name if player else str(player_id)
	_append_log("🗑 %s 的无限剑制结界消散" % p_name, LT_STATUS, player_id)
	_refresh_player_card(player_id)


# ── 联机信号处理 ────────────────────────────────────────────────────────────

func _on_gestures_revealed(gestures: Dictionary, result: Dictionary) -> void:
	SFXManager.play("reveal")
	# 客户端：从网络数据填充 _pending_reveals，确保出拳日志和动画正常显示
	var gesture_names: PackedStringArray = ["无", "石头", "剪刀", "布", "跳过"]
	for pid in gestures:
		var g: int = gestures[pid]
		if g in [PlayerState.Gesture.NONE, PlayerState.Gesture.SKIP]:
			continue
		var player := GameManager.get_player(pid)
		var p_name := player.player_name if player else str(pid)
		var gname: String = gesture_names[g] if g < gesture_names.size() else str(g)
		var prefix := "[加赛] " if _in_tiebreak else ""
		_pending_reveals.append({"player_id": pid, "gesture": g, "p_name": p_name, "gname": gname, "prefix": prefix})
	_play_all_gesture_reveals()
	_on_round_resolved(result)

func _on_action_result(data: Dictionary) -> void:
	print("[game_ui] _on_action_result type=%s" % data.get('type', '?'))
	# 客户端：先将状态写入 GameManager，再渲染 UI（主机端状态由 RoundResolver 直接更新）
	ClientStateSync.apply_action_result(data)
	var action_type: String = data.get('type', '')
	match action_type:
		'eliminated':
			_on_player_eliminated(data.player_id)
		'skill':
			var raw_logs: Array = data.get('logs', [])
			var typed_logs: Array[Dictionary] = []
			for l in raw_logs:
				typed_logs.append(l)
			_on_skill_applied(typed_logs)
		'gather':
			_on_energy_gathered(data.player_id,data.amount)
		'charge':
			_on_player_charged(data.get('player_id', -1), data.get('energy', 0))
		'paralyze':
			var pid: int = data.get('player_id', -1)
			_on_player_paralyzed(pid, data.get('turns', 0))
		'knockdown':
			var pid: int = data.get('player_id', -1)
			_on_player_knocked_down(pid, data.get('turns', 0))
		'shield':
			var pid: int = data.get('player_id', -1)
			_on_player_shielded(pid, data.get('value', 0))
		'clone_destroyed':
			_on_clone_destroyed(data.get('player_id', -1))
		'skill_unlocked':
			var pid: int = data.get('player_id', -1)
			_on_skill_unlocked(pid, data.get('skill', ''))
		'delayed_damage':
			var pid: int = data.get('player_id', -1)
			_on_delayed_damage_triggered(pid, data.get('damage', 0), data.get('hp', 0))
		'distance':
			_on_distance_changed(data.get('from', -1), data.get('to', -1), data.get('dist', 0))
		'tiebreak_winner':
			_in_tiebreak = false
			_tiebreak_candidate_ids.clear()
			_restore_card_styles()
			phase_label.add_theme_color_override("font_color", Color("#FFFDF5"))
			var pid: int = data.get('player_id', -1)
			var p := GameManager.get_player(pid)
			_append_log('── 加赛胜出：%s ──' % (p.player_name if p else str(pid)), LT_WIN)
		'bell_gained':
			_on_bell_gained(data.get('player_id', -1), data.get('bell_count', 0))
		'counter_stance':
			_on_counter_stance_entered(data.get('player_id', -1))
		'counter_triggered':
			_on_counter_stance_triggered(data.get('target_id', -1), data.get('attacker_id', -1))
		'counter_ended':
			_on_counter_stance_ended(data.get('player_id', -1))
		'skill_disabled':
			_on_skill_disabled(data.get('player_id', -1), data.get('turns', 0))
		'invincible':
			_on_player_invincible(data.get('player_id', -1), data.get('turns', 0))
		'burning':
			_on_player_burning(data.get('player_id', -1))
		'berserker':
			_on_player_berserker(data.get('player_id', -1))
		'gate_changed':
			_on_gate_changed(data.get('player_id', -1), data.get('gate_count', 0))
		'eighth_gate':
			_on_eighth_gate_opened(data.get('player_id', -1))
		'skill_lost':
			_on_skill_lost(data.get('player_id', -1), data.get('skill_name', ''))
		'burn_damage':
			_on_burn_damage_triggered(data.get('player_id', -1), data.get('damage', 0.0), data.get('hp', 0.0), data.get('reason', ''))
		'hp_payment':
			var pid: int = data.get('player_id', -1)
			var hp_paid: float = data.get('hp_paid', 0.0)
			if hp_paid > 0:
				var player := GameManager.get_player(pid)
				var p_name := player.player_name if player else str(pid)
				_append_log("%s 用 %.1f 点生命值代替气支付" % [p_name, hp_paid], LT_STATUS, pid)
			_refresh_player_card(pid)
		'ftg_marks_changed':
			_on_ftg_marks_changed(data.get('player_id', -1), data.get('marks', 0))
		'ftg_mark_applied':
			_on_ftg_mark_applied(data.get('target_id', -1), data.get('attacker_id', -1))
		'ftg_mark_removed':
			_on_ftg_mark_removed(data.get('player_id', -1))
		'ftg_swap':
			_on_ftg_swap_triggered(data.get('swapper_id', -1), data.get('swapped_id', -1), data.get('original_target_id', -1))
		'ftg_dodge':
			_on_ftg_dodge_triggered(data.get('player_id', -1), data.get('attacker_id', -1))
		'nine_tails_stage':
			_on_nine_tails_stage_changed(data.get('player_id', -1), data.get('stage', 0))
		'nine_tails_invincible_started':
			_on_nine_tails_invincible_started(data.get('player_id', -1))
		'nine_tails_invincible_ended':
			_on_nine_tails_invincible_ended(data.get('player_id', -1))
		'nine_tails_attack':
			_on_nine_tails_attack(data.get('player_id', -1), data.get('stage', 0), data.get('damage', 0.0), data.get('target_ids', []))
		# ── 卫宫网络事件分发 ──
		'project_skill_made':
			_on_project_skill_made(data.get('player_id', -1), data.get('target_id', -1), data.get('skill_path', ''))
		'projected_skill_gained':
			_on_projected_skill_gained(data.get('player_id', -1), data.get('skill_name', ''))
		'projected_skill_lost':
			_on_projected_skill_lost(data.get('player_id', -1), data.get('skill_name', ''))
		'binding_field_started':
			_on_binding_field_started(data.get('player_id', -1), data.get('turns', 0), data.get('target_ids', []))
		'binding_field_ended':
			_on_binding_field_ended(data.get('player_id', -1))
		# ── 新止水（天劫）网络事件分发 ──
		'phantom_changed':
			_on_phantom_changed(data.get('player_id', -1), data.get('count', 0))
		'hiroari_used':
			_on_hiroari_used(data.get('player_id', -1), data.get('target_ids', []))
		'backtrack_performed':
			_on_backtrack_performed(data.get('player_id', -1), data.get('round', 0))
		# ── 奥伯龙 / 卡斯特 网络事件分发 ──
		'curtain':
			_on_night_curtain(data.player_id)
		'dream_end_used':
			_on_dream_end_used(data.get('caster_id', -1), data.get('target_id', -1))
		'lake_blessing_used':
			_on_lake_blessing_used(data.get('caster_id', -1), data.get('target_id', -1))
		'sword_forge_used':
			_on_sword_forge_used(data.get('caster_id', -1), data.get('target_id', -1), data.get('skill_name', ''))
		'sword_forge_fallback':
			_on_sword_forge_fallback(data.get('caster_id', -1), data.get('target_id', -1))
		'tower_blessing_triggered':
			var pid: int = data.player_id
			var member := GameManager.get_player(pid)
			if member:
				if data.blessing_name=="免死金牌": member.immortal_medal=false
				if data.blessing_name=="涅槃": member.niepan_active=false
				GameManager.tower_blessing_triggered.emit(pid,data.blessing_name)
		'pilgrimage_shield_gained':
			_on_pilgrimage_shield_gained(data.get('player_id', -1))
		'sword_forge_unlocked':
			_on_sword_forge_unlocked(data.get('player_id', -1))
		'caliburn_used':
			_on_caliburn_used(data.get('caster_id', -1), data.get('target_id', -1))

func _on_full_state_sync(players: Array, phase: int, round_no: int) -> void:
	# 召唤只增添座位。留住原玩家节点，避免同步快照打断进退场演出。
	var rebuild := _player_cards.is_empty() or GameManager._players.is_empty()
	for old in GameManager._players:
		var i := players.find_custom(func(entry): return entry.id==old.player_id)
		if i<0 or old.character.source_path()!=players[i].char_id:
			rebuild = true
			break
	if rebuild:
		GameManager._players.clear()
		GameManager._distance_system = DistanceSystem.new()
	for entry in players:
		if GameManager.get_player(entry.id): continue
		var character := load(entry.char_id) as CharacterData
		var p := PlayerState.new(entry.id,entry.name,character,entry.is_human)
		p.team_id = entry.team
		GameManager._players.append(p)
	ClientStateSync.apply_full_sync(players)
	var order: Array[int] = []
	if net_client and net_client.frame.has("seats"):
		order.assign(net_client.frame.seats)
	else:
		for p in GameManager.get_alive_players():
			order.append(p.player_id)
	GameManager._distance_system.setup(order)
	if net_client and net_client.frame.has("offsets"):
		GameManager._distance_system._distance_offsets = net_client.frame.offsets.duplicate()
	if rebuild:
		setup_players(GameManager._players)
	else:
		_refresh_all_cards()
	var local := GameManager.get_player(_human_player_id)
	if local and not _tower_theme_active:
		_reconcile_eliminations()
		is_spectating = not local.is_alive
	_current_round = round_no
	GameManager._current_round_number = round_no
	GameManager._current_phase = phase

func _on_state_hash_received(expected_hash: int) -> void:
	var local_hash := _compute_local_state_hash()
	if local_hash != expected_hash:
		push_warning("[GameUI] 状态不同步（本地: %d，服务器: %d），请求全量同步" % [local_hash, expected_hash])
		if net_client:
			net_client.rpc_id(1, "client_request_sync")

func _compute_local_state_hash() -> int:
	# 与服务器 NetworkGameHost._compute_state_hash 保持字段一致（否则每次都会误报不同步）
	var parts: Array[String] = []
	for p in GameManager._players:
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

func _on_game_over_result(winner_id: int, match_data: Dictionary = {}) -> void:
	var record := MatchRecord.from_dict(match_data) if not match_data.is_empty() else null
	var victory := record != null and record.has_won(_human_player_id)
	SFXManager.play("victory" if victory else "defeat")
	gesture_panel.hide()
	action_panel.hide()
	target_panel.hide()
	_finish_battle(record,winner_id)

# ══════════════════════════════════════════════════════════════════
# ── 新止水（天劫）专属 UI ──────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════

var _phantom_dodge_dialog: PanelContainer = null
var _phantom_dodge_ctx: Dictionary = {}
var _backtrack_dialog: PanelContainer = null
var _hiroari_dialog: PanelContainer = null
var _hiroari_ctx: Dictionary = {}

## 幻影数量变化：刷新玩家卡片徽章
func _on_phantom_changed(player_id: int, _count: int) -> void:
	_refresh_player_card(player_id)

## 回溯完成：刷新全部卡片（全体状态可能已恢复）
func _on_backtrack_performed(_player_id: int, _round: int) -> void:
	_refresh_all_cards()
	if not net_client: _reconcile_eliminations()
	_append_log("别天神 · 回溯    全体状态恢复到上一回合开始前",LT_WIN,_player_id)

func _reconcile_eliminations() -> void:
	for i in range(_elimination_log.size()-1,-1,-1):
		var player := GameManager.get_player(_elimination_log[i].player_id)
		if player and player.is_alive: _elimination_log.remove_at(i)
	_elim_order = _elimination_log.size()
	var local := GameManager.get_player(_human_player_id)
	if is_spectating and local and local.is_alive:
		is_spectating = false
		_prediction = -1
		if is_instance_valid(_watch_panel): _watch_panel.queue_free()
		hud.set_hint()
		_update_auto_rps_btn_style()

## 日影舞释放完成：日志提示
func _on_hiroari_used(player_id: int, target_ids: Array[int]) -> void:
	var player := GameManager.get_player(player_id)
	_append_log("💨 %s 释放日影舞！4段连续打击：%s" % [
		player.player_name if player else str(player_id),
		str(target_ids)], LT_DAMAGE, player_id)
	_refresh_player_card(player_id)

## ── 幻影闪避决策弹窗（受击时：消耗1气+1幻影闪避） ──
func _on_phantom_dodge_required(player_id: int, attacker_id: int) -> void:
	if player_id != _human_player_id:
		return
	_phantom_dodge_ctx = {"player_id": player_id, "attacker_id": attacker_id}
	_show_phantom_dodge_dialog(player_id, attacker_id)

func _show_phantom_dodge_dialog(player_id: int, attacker_id: int) -> void:
	if _phantom_dodge_dialog != null:
		_phantom_dodge_dialog.queue_free()
	_phantom_dodge_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_phantom_dodge_dialog.add_child(vbox)
	var p := GameManager.get_player(player_id)
	BattleChoices.header(vbox,p,"幻影瞬身","幻影瞬身   /   回避",
		"%s 正在攻击你。现有 %d 气、%d 幻影。" % [GameManager.get_player(attacker_id).character.character_name,p.energy,p.phantom_count])

	var btn_yes := Button.new()
	btn_yes.text = "闪避（消耗1气+1幻影）"
	btn_yes.add_theme_font_size_override("font_size", 13)
	btn_yes.pressed.connect(func():
		_submit_phantom_dodge(true)
	)
	vbox.add_child(btn_yes)

	var btn_no := Button.new()
	btn_no.text = "硬抗（承受伤害）"
	btn_no.add_theme_font_size_override("font_size", 13)
	btn_no.pressed.connect(func():
		_submit_phantom_dodge(false)
	)
	vbox.add_child(btn_no)

	_center_overlay(_phantom_dodge_dialog)

func _submit_phantom_dodge(dodge: bool) -> void:
	var player_id: int = _phantom_dodge_ctx.get("player_id", -1)
	if _phantom_dodge_dialog:
		_phantom_dodge_dialog.queue_free()
		_phantom_dodge_dialog = null
	_phantom_dodge_ctx.clear()
	if player_id < 0:
		return
	if net_client:
		net_client.submit_phantom_dodge(player_id, dodge)
	else:
		GameManager.submit_phantom_dodge(player_id, dodge)

## ── 别天神（回溯）决策弹窗：上回合不是自己时准备阶段触发 ──
func _on_backtrack_required(player_id: int) -> void:
	if player_id != _human_player_id:
		return
	_show_backtrack_dialog(player_id)

func _show_backtrack_dialog(player_id: int) -> void:
	if _backtrack_dialog != null:
		_backtrack_dialog.queue_free()
	_backtrack_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_backtrack_dialog.add_child(vbox)
	BattleChoices.header(vbox,GameManager.get_player(player_id),"别天神","别天神   /   回溯","消耗 1 气，将全体玩家的状态恢复至上一回合。")

	var btn_yes := Button.new()
	btn_yes.text = "发动回溯（消耗1气）"
	btn_yes.add_theme_font_size_override("font_size", 13)
	btn_yes.pressed.connect(func():
		if _backtrack_dialog:
			_backtrack_dialog.queue_free()
			_backtrack_dialog = null
		if net_client:
			net_client.submit_backtrack_decision(player_id, true)
		else:
			GameManager.submit_backtrack_decision(player_id, true)
	)
	vbox.add_child(btn_yes)

	var btn_no := Button.new()
	btn_no.text = "跳过（不回溯）"
	btn_no.add_theme_font_size_override("font_size", 13)
	btn_no.pressed.connect(func():
		if _backtrack_dialog:
			_backtrack_dialog.queue_free()
			_backtrack_dialog = null
		if net_client:
			net_client.submit_backtrack_decision(player_id, false)
		else:
			GameManager.submit_backtrack_decision(player_id, false)
	)
	vbox.add_child(btn_no)

	_center_overlay(_backtrack_dialog)

## ── 日影舞目标选择弹窗（4段，可重复选择目标） ──
func _on_hiroari_targets_required(player_id: int, target_ids: Array[int]) -> void:
	if player_id != _human_player_id:
		return
	_hiroari_ctx = {"player_id": player_id, "target_ids": target_ids, "picks": []}
	_show_hiroari_step()

func _show_hiroari_step() -> void:
	if _hiroari_dialog != null:
		_hiroari_dialog.queue_free()
	var ctx: Dictionary = _hiroari_ctx
	var picks: Array = ctx.get("picks", [])
	var target_ids: Array = ctx.get("target_ids", [])
	var player_id: int = ctx.get("player_id", -1)

	_hiroari_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_hiroari_dialog.add_child(vbox)
	BattleChoices.header(vbox,GameManager.get_player(player_id),"日影舞","日影舞   /   第 %d 段" % (picks.size()+1),
		"共 4 段，每段造成 2 点伤害。可重复选择，目标退场时自动顺延。")
	var choose := func(tid):
		picks.append(tid)
		if picks.size() == 4:
			_submit_hiroari()
		else:
			_show_hiroari_step()
	BattleChoices.targets(vbox,target_ids,player_id,choose)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	S.button(row,"跳过本段").pressed.connect(choose.bind(-1))
	if not picks.is_empty():
		S.button(row,"撤回上一段").pressed.connect(func():
			picks.pop_back()
			_show_hiroari_step())
	if not picks.is_empty() and picks.back() != -1:
		S.button(row,"剩余段数攻击同一人").pressed.connect(func():
			while picks.size() < 4:
				picks.append(picks.back())
			_submit_hiroari())
	_center_overlay(_hiroari_dialog)

func _submit_hiroari() -> void:
	if _hiroari_dialog:
		_hiroari_dialog.queue_free()
		_hiroari_dialog = null
	var player_id: int = _hiroari_ctx.get("player_id", -1)
	var picks: Array = _hiroari_ctx.get("picks", [])
	_hiroari_ctx.clear()
	if player_id < 0:
		return
	var targets: Array[int] = []
	for p in picks:
		targets.append(int(p))
	if net_client:
		net_client.submit_hiroari_targets(player_id, targets)
	else:
		GameManager.submit_hiroari_targets(player_id, targets)


## ── 旧止水·日晕舞中断点决策弹窗（人类玩家） ──
var _hiano_dialog: PanelContainer = null

func _on_hiano_interrupt_required(player_id: int, target_id: int, _max_interrupt: int) -> void:
	# 只有人类玩家需要弹窗（AI 在 GameManager 内自动决策）
	if player_id != _human_player_id:
		return
	_show_hiano_dialog(player_id, target_id)

func _show_hiano_dialog(player_id: int, target_id: int) -> void:
	if _hiano_dialog != null:
		_hiano_dialog.queue_free()
	_hiano_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_hiano_dialog.add_child(vbox)
	var target := GameManager.get_player(target_id)
	BattleChoices.header(vbox,GameManager.get_player(player_id),"宇智波流·日晕舞","日晕舞   /   衔接",
		"%s 还剩 %s 血。每段造成 1 伤，提前中断可衔接九十九。" % [target.character.character_name,str(target.hp).trim_suffix(".0")])

	# 三个选项：不中断 / 1段后中断 / 2段后中断
	var options := [
		["打满3段（不中断）", 0],
		["1段后中断 → 接九十九", 1],
		["2段后中断 → 接九十九", 2],
	]
	for opt in options:
		var btn := Button.new()
		btn.text = opt[0]
		btn.custom_minimum_size = Vector2(0, 32)
		S.button_surface(btn,S.Plate.Kind.ROW,false,15)
		btn.set_meta("choice_row",true)
		btn.custom_minimum_size.y = 46
		var interrupt_at: int = opt[1]
		btn.pressed.connect(func():
			_submit_hiano_interrupt(player_id, interrupt_at)
		)
		vbox.add_child(btn)

	_center_overlay(_hiano_dialog)

func _submit_hiano_interrupt(player_id: int, interrupt_at: int) -> void:
	if _hiano_dialog:
		_hiano_dialog.queue_free()
		_hiano_dialog = null
	# 与日影舞提交方式一致：本地直接回调 GameManager，网络走 net_client
	if net_client:
		net_client.submit_hiano_interrupt(player_id, interrupt_at)
	else:
		GameManager.submit_hiano_interrupt(player_id, interrupt_at)


# ══════════════════════════════════════════════════════════════════
# ── 奥伯龙 / 卡斯特 专属 UI ─────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════

# ── 通用目标选择弹窗（梦之终结 / 湖之加护 复用） ──
var _target_pick_dialog: PanelContainer = null
var _target_pick_ctx: Dictionary = {}  # {title, hint, player_id, target_ids, callback}

## 通用的目标选择弹窗。callback 形如 func(target_id: int) -> void
func _show_target_pick_dialog(title: String, hint: String, player_id: int,
		target_ids: Array[int], callback: Callable) -> void:
	if _target_pick_dialog != null:
		_target_pick_dialog.queue_free()
	_target_pick_ctx = {"callback": callback, "player_id": player_id}
	_target_pick_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",9)
	_target_pick_dialog.add_child(vbox)
	BattleChoices.header(vbox,GameManager.get_player(player_id),title,title,hint)
	BattleChoices.targets(vbox,target_ids,player_id,func(id):
		_dismiss_target_pick_dialog()
		callback.call(id))
	_center_overlay(_target_pick_dialog)

func _dismiss_target_pick_dialog() -> void:
	if _target_pick_dialog:
		_target_pick_dialog.queue_free()
		_target_pick_dialog = null
	_target_pick_ctx.clear()


# ── 夜之帷幕与梦之终结（奥伯龙） ──

func _on_night_curtain_required(pid: int) -> void:
	if pid!=_human_player_id: return
	var actor := GameManager.get_player(pid)
	if not actor: return
	_dismiss_target_pick_dialog()
	var panel := PanelContainer.new()
	_target_pick_dialog = panel
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",9)
	panel.add_child(body)
	BattleChoices.header(body,actor,"夜之帷幕","夜之帷幕    ·    准备阶段",
		"开启后获得1气，本回合伤害归零。\n回合结束时，让一人下次伤害翻倍。")
	var status := "当前 %d 气" % actor.energy
	if actor.damage_double_next: status+="    ·    已有下次伤害翻倍"
	S.label(body,status,14,S.JADE,600,HORIZONTAL_ALIGNMENT_CENTER).custom_minimum_size.y=25
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	body.add_child(row)
	for enable in [true,false]:
		var b := S.button(row,"开启夜幕   +1 气" if enable else "保持进攻",enable==(actor.energy==0),16)
		b.set_meta("choice_row",true)
		b.custom_minimum_size=Vector2(168,48)
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.pressed.connect(func():
			if _target_pick_dialog!=panel: return
			_dismiss_target_pick_dialog()
			if net_client:
				net_client.submit_night_curtain(enable)
			else:
				GameManager.submit_night_curtain(pid,enable))
	_center_overlay(panel)

func _on_night_curtain(pid: int) -> void:
	var actor := GameManager.get_player(pid)
	if not actor: return
	_append_log("%s 开启夜幕，获得 1 气，本回合伤害归零。" % actor.player_name,LT_STATUS,pid)
	_refresh_player_card(pid)
	players_container.float_text(pid,"夜幕",Color("#d6b5ff"),16)


func _on_dream_end_required(player_id: int, target_ids: Array[int]) -> void:
	if player_id != _human_player_id:
		return
	_show_target_pick_dialog(
		"梦之终结",
		"令一人下次伤害翻倍，可选择自己。",
		player_id, target_ids,
		func(target_id: int):
			if net_client:
				net_client.submit_dream_end(player_id, target_id)
			else:
				GameManager.submit_dream_end(player_id, target_id))

func _on_dream_end_used(caster_id: int, target_id: int) -> void:
	var caster := GameManager.get_player(caster_id)
	var target := GameManager.get_player(target_id)
	var c_name := caster.player_name if caster else str(caster_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("🌙 %s 梦之终结：%s 下次伤害x2" % [c_name, t_name], LT_STATUS, caster_id)
	_refresh_player_card(caster_id)
	_refresh_player_card(target_id)


# ── 湖之加护（卡斯特） ──

func _on_lake_blessing_required(player_id: int, target_ids: Array[int]) -> void:
	if player_id != _human_player_id:
		return
	_show_target_pick_dialog(
		"湖之加护",
		"回合结束，选择一人获得 1 气。可以选择自己。",
		player_id, target_ids,
		func(target_id: int):
			if net_client:
				net_client.submit_lake_blessing(player_id, target_id)
			else:
				GameManager.submit_lake_blessing(player_id, target_id))

func _on_lake_blessing_used(caster_id: int, target_id: int) -> void:
	var caster := GameManager.get_player(caster_id)
	var target := GameManager.get_player(target_id)
	var c_name := caster.player_name if caster else str(caster_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("💧 %s 湖之加护：%s 获得 1 气" % [c_name, t_name], LT_STATUS, caster_id)
	_refresh_player_card(target_id)


# ── 圣剑锻造（卡斯特）目标决策弹窗 ──

var _sword_forge_dialog: PanelContainer = null
var _sword_forge_dialog_step2: PanelContainer = null
var _sword_forge_ctx: Dictionary = {}  # {player_id, skill_names, attack_target_ids, chosen_index}

## 圣剑锻造弹窗：被锻造的目标人类玩家选择释放哪个技能+攻击谁
## player_id = 被锻造目标（自己选）
## skill_names = 可选技能名列表
## attack_target_ids = 可选攻击目标ID列表
func _on_sword_forge_required(player_id: int, skill_names: Array[String], attack_target_ids: Array[int]) -> void:
	if player_id != _human_player_id:
		return
	_sword_forge_ctx = {
		"player_id": player_id,
		"skill_names": skill_names,
		"attack_target_ids": attack_target_ids,
		"chosen_index": -1,
	}
	_show_sword_forge_skill_select()

## 第一步：选择释放哪个技能
func _show_sword_forge_skill_select() -> void:
	if _sword_forge_dialog != null:
		_sword_forge_dialog.queue_free()
	_sword_forge_dialog = PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation",8)
	_sword_forge_dialog.add_child(vbox)
	var p := GameManager.get_player(_sword_forge_ctx.player_id)
	BattleChoices.header(vbox,GameManager.get_player(GameManager._sole_winner_id),"圣剑锻造",
		"圣剑锻造   /   " + p.character.character_name,"选择一次免费施放。无需消耗气，也不占用限定次数。")
	var list := BattleChoices.list(vbox)
	var names: Array = _sword_forge_ctx.skill_names
	for i in names.size():
		var skill: SkillData
		for opt in p.get_all_skills():
			if opt.skill_name == names[i]:
				skill = opt
				break
		if not skill:
			continue
		var btn := BattleChoices.option(list,p,skill,"免费")
		btn.pressed.connect(_choose_forge_skill.bind(i,skill))
	_center_overlay(_sword_forge_dialog)

func _choose_forge_skill(index: int, skill: SkillData) -> void:
	_sword_forge_ctx.chosen_index = index
	_sword_forge_dialog.queue_free()
	_sword_forge_dialog = null
	if not ActionRules.needs_target(skill):
		_submit_sword_forge_choice()
		return
	var p := GameManager.get_player(_sword_forge_ctx.player_id)
	var ids: Array = _sword_forge_ctx.attack_target_ids.filter(func(id):
		return ActionRules.target_issue(p,skill,GameManager.get_player(id),GameManager._distance_system,true).is_empty())
	_sword_forge_dialog_step2 = PanelContainer.new()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	_sword_forge_dialog_step2.add_child(body)
	BattleChoices.header(body,p,skill.skill_name,SkillArt.short_name(skill)+"   /   选择目标","本次免费，不受距离限制。")
	BattleChoices.targets(body,ids,p.player_id,func(id):
		_sword_forge_ctx.attack_target_id = id
		_sword_forge_dialog_step2.queue_free()
		_sword_forge_dialog_step2 = null
		_submit_sword_forge_choice())
	S.button(body,"返回选择技能").pressed.connect(func():
		_sword_forge_dialog_step2.queue_free()
		_sword_forge_dialog_step2 = null
		_show_sword_forge_skill_select())
	_center_overlay(_sword_forge_dialog_step2)

func _submit_sword_forge_choice() -> void:
	var player_id: int = _sword_forge_ctx.get("player_id", -1)
	var skill_index: int = _sword_forge_ctx.get("chosen_index", -1)
	var attack_target_id: int = _sword_forge_ctx.get("attack_target_id", -1)
	_sword_forge_ctx.clear()
	if player_id < 0 or skill_index < 0:
		return
	if net_client:
		net_client.submit_sword_forge(player_id, skill_index, attack_target_id)
	else:
		GameManager.submit_sword_forge(player_id, skill_index, attack_target_id)


# ── 卡斯特 完成事件日志 ──

func _on_sword_forge_used(caster_id: int, target_id: int, skill_name: String) -> void:
	var caster := GameManager.get_player(caster_id)
	var target := GameManager.get_player(target_id)
	var c_name := caster.player_name if caster else str(caster_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("⚔ %s 圣剑锻造：%s 无消耗释放了 %s" % [c_name, t_name, skill_name], LT_STATUS, caster_id)
	_refresh_player_card(caster_id)
	_refresh_player_card(target_id)

func _on_sword_forge_fallback(caster_id: int, target_id: int) -> void:
	var caster := GameManager.get_player(caster_id)
	var target := GameManager.get_player(target_id)
	var c_name := caster.player_name if caster else str(caster_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("⚔ %s 圣剑锻造：%s 无可用技能，获得 3 气" % [c_name, t_name], LT_STATUS, caster_id)
	_refresh_player_card(target_id)

func _on_pilgrimage_shield_gained(player_id: int) -> void:
	var p := GameManager.get_player(player_id)
	var p_name := p.player_name if p else str(player_id)
	_append_log("🛡 %s 巡礼触发，获得圣盾" % p_name, LT_STATUS, player_id)
	_refresh_player_card(player_id)

func _on_sword_forge_unlocked(player_id: int) -> void:
	var p := GameManager.get_player(player_id)
	var p_name := p.player_name if p else str(player_id)
	_append_log("⚔ %s 巡礼累计4次，解锁圣剑锻造！" % p_name, LT_WIN, player_id)
	_refresh_player_card(player_id)

func _on_caliburn_used(caster_id: int, target_id: int) -> void:
	var caster := GameManager.get_player(caster_id)
	var target := GameManager.get_player(target_id)
	var c_name := caster.player_name if caster else str(caster_id)
	var t_name := target.player_name if target else str(target_id)
	_append_log("⚔ %s Around Caliburn：%s 获得圣盾+下次伤害x2" % [c_name, t_name], LT_STATUS, caster_id)
	_refresh_player_card(caster_id)
	_refresh_player_card(target_id)


# ============================================================
#  慈悲尖塔暗色主题覆盖
# ============================================================
## 在塔模式启动时调用，将暖白纸面风格替换为暗黑塔门风格
func apply_tower_theme() -> void:
	_tower_theme_active = true
	hud.set_tower()

var _tower_theme_active := false
