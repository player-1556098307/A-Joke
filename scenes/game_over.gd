## 对局结算。经典单人、组队和联机共用 MatchRecord 回放。
extends Control

const S = preload("res://ui/sky_theme.gd")
const TABS := ["战斗统计","逐回合回放","技能记录"]
const HANDS := ["未出拳","石头","剪刀","布","跳过"]
var _record: MatchRecord
var _human := 0
var _title: Label
var _summary: Label
var _winner: Label
var _hero := SkyActor.new()
var _stars := Control.new()
var _standings := ScrollContainer.new()
var _names := VBoxContainer.new()
var _pane: Panel
var _tabs := HBoxContainer.new()
var _options := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()
var _nav := HBoxContainer.new()
var _tab := 0
var _active := 0
var _timeline := true
var _by_player := false
var _cursor := 0
var _speed := 1.0
var _clock := Timer.new()
var _play: Button
var _position_label: Label

func _ready() -> void:
	_human = SceneManager.pending_game_result.get("local_id",0)
	S.backdrop(self,"res://assets/sky/atlas_land.png",Color("#4f5f86"))
	var shade := ColorRect.new()
	shade.color = Color("#08163569")
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	_title = S.label(self,"战斗结束",31,S.GOLD,800,HORIZONTAL_ALIGNMENT_CENTER)
	_title.add_theme_font_override("font",S.font(800,true))
	_summary = S.label(self,"",14,S.IVORY,600,HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_stars)
	_stars.mouse_filter = MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	add_child(_hero)
	_winner = S.label(self,"",17,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	for item in [_title,_summary,_winner]:
		item.add_theme_constant_override("outline_size",5)
		item.add_theme_color_override("font_outline_color",S.NIGHT)
	add_child(_standings)
	_standings.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_standings.add_child(_names)
	_names.size_flags_horizontal = SIZE_EXPAND_FILL
	S.scroll_skin(_standings)
	_pane = S.frame(self,true)
	S.reveal(_pane,.23)
	_pane.add_child(_tabs)
	_pane.add_child(_options)
	_pane.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_list)
	S.scroll_skin(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",6)
	for i in TABS.size():
		_option(_tabs,TABS[i],_select_tab.bind(i))
	add_child(_nav)
	_nav.add_theme_constant_override("separation",10)
	var online: bool = SceneManager.last_game_config.get("is_network",false)
	_option(_nav,"主菜单",_leave.bind("main_menu"))
	if not online:
		_option(_nav,"更换角色",_leave.bind("character_select"))
	_option(_nav,"返回大厅" if online else "再战一局",_leave.bind("net/lobby" if online else "main"),true)
	add_child(_clock)
	_clock.timeout.connect(_tick)
	resized.connect(_layout)
	_layout()
	setup(SceneManager.pending_game_result.get("match_record"))

func _option(box: Control, caption: String, fn: Callable, primary := false) -> Button:
	var b := S.button(box,caption,primary,14)
	if box==_options:
		S.button_surface(b,S.Plate.Kind.TAB if primary else S.Plate.Kind.ROW,primary,14)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(fn)
	return b

func _draw_stars() -> void:
	var c := _stars.size*.5
	var radius := _stars.size.y*.45
	_stars.draw_circle(c,radius,Color("#142549bc"),true,-1,true)
	for r in [radius-7,radius,radius+5]:
		_stars.draw_circle(c,r,Color(S.GOLD,.78),false,1.25,true)
	for i in 8:
		S.compass(_stars,c+Vector2.from_angle(i*TAU/8)*radius,6,S.GOLD)

func _layout() -> void:
	var r := S.safe_area(size).grow(-17)
	var w := clampf(r.size.x*.315,268,368)
	var middle := r.position.x+w/2
	var portrait := clampf(r.size.y*.36,166,237)
	S.place(_title,r.position.x,r.position.y,w,42)
	S.place(_summary,r.position.x,r.position.y+44,w,26)
	S.place(_stars,middle-portrait/2,r.position.y+78,portrait,portrait)
	_stars.queue_redraw()
	S.place(_hero,middle-portrait*.48,r.position.y+78,portrait*.96,portrait*.93)
	S.place(_winner,r.position.x,r.position.y+portrait+83,w,31)
	S.place(_standings,r.position.x,r.position.y+portrait+123,w,r.size.y-portrait-123)
	var width := r.size.x-w-15
	var height := r.size.y-60
	S.place(_pane,r.position.x+w+15,r.position.y,width,height)
	S.place(_tabs,14,14,width-28,43)
	S.place(_options,14,68,width-28,39)
	S.place(_scroll,14,118,width-28,height-132)
	S.place(_nav,r.end.x-width,r.end.y-48,width,48)

func setup(record: MatchRecord) -> void:
	_record = record
	if not record or record.player_stats.is_empty():
		_tabs.hide()
		_options.hide()
		_hero.hide()
		_line("未记录本局数据")
		return
	var winners := []
	var seats := record.player_stats.keys()
	for pid in seats:
		if record.has_won(pid):
			winners.append(_short(pid))
	var representative: int = record.winner_id if record.winner_id>=0 else _human
	var star: PlayerMatchStats = record.player_stats.get(representative)
	if star and star.character:
		var last := record.round_snapshots.back() as RoundSnapshot if not record.round_snapshots.is_empty() else null
		var gate := false
		if last:
			for member in last.player_states_after:
				if member.player_id==representative: gate = member.gate_count>=8
		_hero.setup(star.character,false,gate)
		_hero.play("pose")
	else:
		_hero.hide()
	var won := record.has_won(_human)
	_title.text = ("甲队获胜" if record.winning_team_id==1 else "乙队获胜") if record.winning_team_id else ("胜利" if won else "战斗结束")
	if record.stopped_early:
		_title.text = "提前结算"
	elif record.winner_id<0:
		_title.text = "平局" if not star or star.final_hp>0 else "已离场"
	_summary.text = "%d 回合   ·   %d 次加赛" % [record.total_rounds,record.tiebreak_count]
	var pick: int = SceneManager.pending_game_result.get("prediction",-1)
	if pick>=0 and not record.stopped_early:
		_summary.text += "   ·   "+("预测命中" if record.has_won(pick) else "未猜中")
	_winner.text = "胜者   " + "、".join(winners) if winners else "本局未决出胜者"
	seats.sort_custom(_ranked_first)
	_clear(_names)
	for pid in seats:
		var stat: PlayerMatchStats = record.player_stats[pid]
		var outcome := "%s 血" % _num(stat.final_hp) if stat.elimination_round<0 else "第 %d 回合离场" % stat.elimination_round
		var slot := SkyRoster.Seat.new()
		_names.add_child(slot)
		var title := CharacterRegistry.short_name(stat.character) if stat.character else stat.player_name
		slot.show_member("我" if pid==_human else str(pid+1),title,("胜者   ·   " if record.has_won(pid) else "")+outcome,stat.character,record.has_won(pid))
		slot.pressed.connect(_focus.bind(pid))
		slot.custom_minimum_size.y = 45
		slot.tooltip_text = stat.player_name+"   "+stat.elimination_reason
	_active = _human if record.player_stats.has(_human) else int(seats[0])
	_select_tab(0)

func _ranked_first(a: int,b: int) -> bool:
	if _record.has_won(a)!=_record.has_won(b):
		return _record.has_won(a)
	var x: PlayerMatchStats = _record.player_stats[a]
	var y: PlayerMatchStats = _record.player_stats[b]
	if x.elimination_round==y.elimination_round:
		return a<b
	return x.elimination_round<0 or (y.elimination_round>=0 and x.elimination_round>y.elimination_round)

func _short(pid: int) -> String:
	var p: PlayerMatchStats = _record.player_stats.get(pid)
	if not p: return "—"
	var name_ := CharacterRegistry.short_name(p.character) if p.character else p.player_name
	return ("我 · " if pid==_human else str(pid+1)+" · ")+name_

func _num(n: float) -> String:
	return str(n).trim_suffix(".0")

func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _line(text: String, color := S.MIST, points := 14) -> Label:
	var label := S.label(_list,text,points,color,600)
	label.clip_text=false
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.y = 24
	return label

func _focus(pid: int) -> void:
	_active=pid
	_select_tab(0)

func _select_tab(index: int) -> void:
	_clock.stop()
	_tab = index
	_clear(_options)
	_clear(_list)
	_scroll.scroll_vertical=0
	for i in TABS.size():
		S.tab(_tabs.get_child(i),index==i,16)
	S.reveal(_list,.16)
	match index:
		0: _stats()
		1: _replay()
		2: _skills()

func _stats() -> void:
	var stat: PlayerMatchStats = _record.player_stats[_active]
	_option(_options,"上一人",_step_member.bind(-1))
	var tag := S.label(_options,_short(_active)+"  /  "+stat.player_name,14,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	tag.custom_minimum_size.x = minf(310,size.x*.28)
	_option(_options,"下一人",_step_member.bind(1))
	var total := 0
	var shields := 0
	for item in _record.player_stats.values():
		total += item.skill_use_count
		shields += item.shield_blocked_count
	_line("全场施放 %d 次技能   ·   抵挡 %d 次   ·   点左侧成员查看详情" % [total,shields])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",16)
	_list.add_child(grid)
	var fields := {"猜拳胜出":"win_count","加赛胜出":"tiebreak_win_count","造成伤害":"total_damage_dealt",
		"承受伤害":"total_damage_taken","抵挡伤害":"total_damage_blocked","治疗量":"total_healing",
		"施放技能":"skill_use_count","聚气次数":"charge_count","施加麻痹":"paralyze_applied_count",
		"受到麻痹":"paralyze_suffered_count","护盾格挡":"shield_blocked_count","最终生命":"final_hp"}
	for label in fields:
		var key: String = fields[label]
		var value: float = stat.get(key)
		var top := 1.0
		for item in _record.player_stats.values():
			top = maxf(top,item.get(key))
		var row := HBoxContainer.new()
		grid.add_child(row)
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		S.label(row,label,14,S.IVORY).custom_minimum_size=Vector2(73,32)
		var meter := ProgressBar.new()
		meter.max_value = top
		meter.step = .01
		meter.value = value
		meter.show_percentage=false
		meter.custom_minimum_size = Vector2(36,7)
		meter.size_flags_horizontal = SIZE_EXPAND_FILL
		meter.size_flags_vertical = SIZE_SHRINK_CENTER
		meter.add_theme_stylebox_override("background",S.flat(S.LINE,Color.TRANSPARENT,0,3))
		meter.add_theme_stylebox_override("fill",S.flat(S.GOLD if value==top else S.JADE,Color.TRANSPARENT,0,3))
		row.add_child(meter)
		S.label(row,_num(value),14,S.GOLD,700,HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x=56
	if stat.unlocked_skills:
		_line("解锁   " + "、".join(stat.unlocked_skills),S.JADE)
	_line("全员对比    ·    胜出 / 伤害 / 承伤 / 抵挡 / 治疗",S.GOLD)
	for pid in _record.player_stats:
		var p: PlayerMatchStats = _record.player_stats[pid]
		_line("%s     %s  /  %s  /  %s  /  %s  /  %s" % [_short(pid),p.win_count,_num(p.total_damage_dealt),_num(p.total_damage_taken),_num(p.total_damage_blocked),_num(p.total_healing)],S.IVORY if pid==_active else S.MIST)

func _step_member(direction: int) -> void:
	var ids := _record.player_stats.keys()
	_focus(ids[posmod(ids.find(_active)+direction,ids.size())])

func _replay() -> void:
	var count := _record.round_snapshots.size()
	if count==0:
		_line("本局没有猜拳记录")
		return
	_option(_options,"播放" if _timeline else "列表",func():
		_timeline = not _timeline
		_select_tab(1))
	if _timeline:
		for i in count:
			_round_item(i)
		return
	_option(_options,"首回",_jump.bind(0))
	_option(_options,"上一条",_step.bind(-1))
	_position_label = S.label(_options,"",13,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_position_label.custom_minimum_size.x = 68
	_option(_options,"下一条",_step.bind(1))
	_option(_options,"末回",_jump.bind(count-1))
	_play = _option(_options,"自动",_auto_play)
	var speed := _option(_options,_num(_speed)+"×",_cycle_speed)
	speed.name = "Speed"
	_jump(_cursor)

func _jump(index: int) -> void:
	_cursor = clampi(index,0,_record.round_snapshots.size()-1)
	_clear(_list)
	_position_label.text = "%d / %d" % [_cursor+1,_record.round_snapshots.size()]
	_scroll.scroll_vertical=0
	_round_item(_cursor,true)

func _step(amount: int) -> void:
	_jump(_cursor+amount)

func _auto_play() -> void:
	if _clock.is_stopped():
		if _cursor==_record.round_snapshots.size()-1:
			_jump(0)
		_clock.start(1.5/_speed)
		_play.text="暂停"
	else:
		_clock.stop()
		_play.text="自动"

func _cycle_speed() -> void:
	_speed = 2.0 if _speed==1.0 else (0.5 if _speed==2.0 else 1.0)
	_options.get_node("Speed").text = _num(_speed)+"×"
	if not _clock.is_stopped(): _clock.start(1.5/_speed)

func _tick() -> void:
	if _tab!=1 or _timeline:
		_clock.stop()
		return
	_step(1)
	if _cursor >= _record.round_snapshots.size()-1:
		_auto_play()

func _round_item(index: int, detail := false) -> void:
	var snap := _record.round_snapshots[index]
	var result := "平局" if snap.is_draw else ("进入加赛" if snap.winners.size()>1 else "无人胜出")
	if snap.winners.size()==1:
		result = _short(snap.winners[0])+" 获得行动权"
	var label := _line("第 %d 回合%s     %s" % [snap.round_number,"  加赛" if snap.is_tiebreak else "",result],S.GOLD,16)
	label.add_theme_stylebox_override("normal",S.plate(S.Plate.Kind.ROW))
	var hands := PackedStringArray()
	for pid in snap.gestures:
		var choice: int = snap.gestures[pid]
		hands.append("%s  %s" % [_short(int(pid)),HANDS[choice] if choice>=0 and choice<HANDS.size() else "—"])
	_line("    /    ".join(hands),S.MIST,13)
	for action in snap.actions:
		var targets := PackedStringArray()
		for id in action.target_ids:
			if id!=action.actor_id and not _short(id) in targets:
				targets.append(_short(id))
		var target_info := "   →   "+"、".join(targets) if targets else ""
		_line(_short(action.actor_id)+"   "+(action.skill_name if action.skill_name else "聚气")+target_info,S.IVORY)
	if snap.events:
		_line("   ·   ".join(snap.events),S.MIST,13)
	if not detail: return
	for p in snap.player_states_after:
		var status := PackedStringArray()
		if p.has_shield: status.append("护盾")
		if p.gate_count: status.append("%d 门" % p.gate_count)
		if p.paralyze_turns: status.append("麻痹")
		if p.knockdown_turns: status.append("击飞")
		if p.burning: status.append("燃烧")
		if p.invincible_turns: status.append("无敌")
		var choice: int = snap.gestures.get(p.player_id,0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		_list.add_child(row)
		if choice in [1,2,3]:
			SkillArt.thumbnail(row,S.hand(choice),31)
		var text := "%s    %s 血    %d 气    %s" % [_short(p.player_id),_num(p.hp),p.energy," / ".join(status)] if p.is_alive else _short(p.player_id)+"   已退场"
		S.label(row,text,14,S.IVORY if p.is_alive else S.MIST).size_flags_horizontal = SIZE_EXPAND_FILL

func _skills() -> void:
	for i in 2:
		_option(_options,["时间线","按角色"][i],func():
			_by_player = i==1
			_select_tab(2),_by_player==(i==1))
	if not _record.skill_use_logs:
		_line("本局没有技能记录")
	if _by_player:
		for id in _record.player_stats:
			var count := 0
			for log_ in _record.skill_use_logs:
				if log_.actor_id==id:
					if not count: _line(_short(id),S.GOLD,16)
					_skill_entry(log_)
					count += 1
	else:
		for log_ in _record.skill_use_logs:
			_skill_entry(log_)

func _skill_entry(item: SkillUseLog) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	_list.add_child(row)
	var actor: PlayerMatchStats = _record.player_stats.get(item.actor_id)
	if actor and actor.character:
		var source := item.art_owner if not item.art_owner.is_empty() else CharacterRegistry.id_for(actor.character)
		SkillArt.framed(row,SkillArt.named(actor.character,item.skill_name,item.awakened,source),49)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(words)
	var headline := "第 %d 回合    %s    %s" % [item.round_number,_short(item.actor_id),item.skill_name]
	if item.total_damage>0:
		headline += "    ·    "+_num(item.total_damage)+" 伤害"
	S.label(words,headline,14,S.IVORY,700).custom_minimum_size.y = 22
	var desc := S.label(words,"、".join(item.target_names)+"    "+item.effects_summary,13,S.MIST)
	desc.clip_text = false
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _leave(dest: String) -> void:
	if SceneManager.last_game_config.get("is_network",false):
		NetworkManager.disconnect_from_game()
		SceneManager.last_game_config = {}
	GameManager.end_session()
	SceneManager.go_to("res://scenes/"+dest+".tscn")

func _unhandled_input(event: InputEvent) -> void:
	if _tab==1 and not _timeline and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT: _step(-1)
			KEY_RIGHT: _step(1)
			KEY_SPACE: _auto_play()
