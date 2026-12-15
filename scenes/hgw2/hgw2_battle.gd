## 圣杯大逃杀。地形、视野和可选目标均来自 HGW2Game。
extends Control

const M := preload("res://core/hgw2/hgw2_map.gd")
const S = preload("res://ui/sky_theme.gd")
const CELL := 30
const MAP_SIZE := Vector2(M.W*CELL,M.H*CELL)
const LEY_R := HGW2Config.LEY_RADIUS + 0.5
const GRAIL_R := HGW2Config.GRAIL_ATTACK_RADIUS + 0.5
const PLAYER_COLORS := [Color("#FAC775"), Color("#E88A8A"), Color("#8AC4E8"), Color("#A8E88A"),
	Color("#C4A8E8"), Color("#E8D08A"), Color("#8AE8D4")]
const ACTIONS := ["行动","战况","战报"]

var game: HGW2Game
var bot := HGW2Bot.new()
var _awaiting_human := false
var _picked_move: Array = []
var _aim := false
var _aim_cell: Array = []
var _pumping := false
var _auto_demo := false
var _kit := "saber"
var _tab := 0
var _rate := 1.0
var _header := HBoxContainer.new()
var _title_lbl: Label
var _status_lbl: Label
var _speed: Button
var _sky: TextureRect
var _window := Control.new()
var _land := Control.new()
var _board := Control.new()
var _panel: Panel
var _tabs := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _actions_box := VBoxContainer.new()
var _log_lbl := RichTextLabel.new()
var _banner_lbl: Label
var _banner_until := 0
var _overlay: ColorRect
var _party: HBoxContainer
var _kit_info: Label
var _touch := BoardGestures.new()
var _base_zoom := 1.0
var _zoom := 1.0
var _offset := Vector2.ZERO
var _animations := 0.0
var _event_cursor := 0
var _visible: Array = []
var _moves: Array = []
var _faces := {}
var _grail: AtlasTexture

func _ready() -> void:
	_auto_demo = OS.get_cmdline_user_args().has("--auto")
	for key in CityArt.KITS:
		_faces[key] = CityArt.portrait(key)
	_grail = CityArt.portrait("guardian",true)
	_build_ui()
	if _auto_demo:
		_new_game(randi()%100000)
	else:
		_show_picker()

func _process(delta: float) -> void:
	_touch.poll()
	_animations += delta
	if game and _window.visible and _animations>=1.0/24.0:
		_animations=0
		_board.queue_redraw()
	if _banner_lbl.visible and Time.get_ticks_msec()>_banner_until:
		_banner_lbl.hide()

func _new_game(seed_val: int) -> void:
	if is_instance_valid(_overlay): _overlay.queue_free()
	_status_lbl.show()
	_header.show()
	_window.show()
	_panel.show()
	_banner_lbl.hide()
	_log_lbl.clear()
	_event_cursor = 0
	_tab=0
	_picked_move=[]
	_aim_cell=[]
	_aim=false
	game = HGW2Game.new()
	var ps: Array = [{"name":"你","kit_id":_kit}]
	for i in 6:
		ps.append({"name":"AI-%d" % (i+1)})
	game.setup({"seed":seed_val,"players":ps})
	_awaiting_human=false
	_append_log("第十天或剩余三人时，圣杯将降临未远川大桥。")
	_fit()
	_refresh()
	_pump()

func _watching() -> bool:
	return _auto_demo or game.over or not game.get_player(0).alive

func _fit() -> void:
	_zoom = _base_zoom
	_offset = (_window.size-MAP_SIZE*_zoom)*.5
	_position_board()

func _position_board() -> void:
	var room := _window.size-MAP_SIZE*_zoom
	for i in 2:
		_offset[i] = room[i]*.5 if room[i]>0 else clampf(_offset[i],room[i],0)
	_land.position = _offset
	_land.scale = Vector2.ONE*_zoom

func _zoom_at(point: Vector2, factor: float) -> void:
	var pivot := point-_window.position
	var local := (pivot-_offset)/_zoom
	_zoom = clampf(_zoom*factor,_base_zoom,_base_zoom*2.7)
	_offset=pivot-local*_zoom
	_position_board()

func _center_actor() -> void:
	var pos: Array = game.get_player(game.await_pid() if _watching() else 0).pos
	_zoom=_base_zoom*1.75
	_offset=_window.size*.5-_center(pos)*_zoom
	_position_board()

func _layout() -> void:
	var area := S.safe_area(size).grow(-12)
	var sidebar := clampf(area.size.x*.325,303,372)
	var width := area.size.x-sidebar-10
	var height := area.size.y-55
	S.place(_header,area.position.x,area.position.y,area.size.x,43)
	S.place(_window,area.position.x,area.position.y+55,width,height-41)
	S.place(_status_lbl,area.position.x,area.end.y-36,width,36)
	S.place(_panel,area.end.x-sidebar,area.position.y+55,sidebar,height)
	S.place(_tabs,10,10,sidebar-20,40)
	S.place(_scroll,10,61,sidebar-20,height-71)
	S.place(_log_lbl,16,65,sidebar-32,height-80)
	S.place(_banner_lbl,area.position.x+86,area.position.y,area.size.x-326,43)
	_base_zoom=minf(_window.size.x/MAP_SIZE.x,_window.size.y/MAP_SIZE.y)
	_fit()

func _build_ui() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	_sky = S.backdrop(self,"res://assets/sky/river_night.png",Color("#7785a8"))
	add_child(_header)
	_header.add_theme_constant_override("separation",9)
	var back := S.button(_header,"返回")
	back.custom_minimum_size.x=74
	back.pressed.connect(_exit_to_hub)
	_title_lbl=S.label(_header,"圣杯大逃杀",18,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	_title_lbl.size_flags_horizontal=SIZE_EXPAND_FILL
	_title_lbl.add_theme_constant_override("outline_size",5)
	_title_lbl.add_theme_color_override("font_outline_color",S.NIGHT)
	var follow := S.button(_header,"定位")
	follow.custom_minimum_size.x=68
	follow.pressed.connect(_center_actor)
	var fit := S.button(_header,"全图")
	fit.custom_minimum_size.x=68
	fit.pressed.connect(_fit)
	_speed = S.button(_header,"1×")
	_speed.custom_minimum_size.x=69
	_speed.pressed.connect(func():
		_rate=2.0 if _rate==1 else (4.0 if _rate==2 else 1.0)
		_speed.text = "%d×" % int(_rate))
	_status_lbl = S.label(self,"",14,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_status_lbl.add_theme_stylebox_override("normal",S.flat(S.NIGHT,S.LINE,1,6))
	_window.clip_contents = true
	_window.mouse_filter = MOUSE_FILTER_IGNORE
	_window.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_window)
	_window.add_child(_land)
	_land.size=MAP_SIZE
	_land.mouse_filter=MOUSE_FILTER_IGNORE
	_land.draw.connect(_draw_terrain)
	_land.add_child(_board)
	_board.mouse_filter=MOUSE_FILTER_IGNORE
	_board.size=MAP_SIZE
	_board.draw.connect(_draw_board)
	_touch.tapped.connect(_tap)
	_touch.held.connect(_describe)
	_touch.panned.connect(func(delta):
		_offset+=delta
		_position_board())
	_touch.zoomed.connect(_zoom_at)
	_panel = S.panel(self,Color("#0e1c38f8"),S.LINE)
	_panel.add_child(_tabs)
	for i in ACTIONS.size():
		var b := S.button(_tabs,ACTIONS[i],i==0,14)
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.pressed.connect(_select_tab.bind(i))
	_panel.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_actions_box)
	_actions_box.size_flags_horizontal=SIZE_EXPAND_FILL
	_actions_box.add_theme_constant_override("separation",7)
	_panel.add_child(_log_lbl)
	_log_lbl.bbcode_enabled=true
	_log_lbl.scroll_following=true
	_log_lbl.add_theme_font_size_override("normal_font_size",14)
	_log_lbl.add_theme_font_size_override("bold_font_size",14)
	_log_lbl.add_theme_constant_override("line_separation",7)
	_banner_lbl=S.label(self,"",15,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_banner_lbl.add_theme_stylebox_override("normal",S.flat(Color("#07152ee8"),S.GOLD,1,5))
	_banner_lbl.hide()
	resized.connect(_layout)
	_layout()

func _modal(title: String, width: int) -> VBoxContainer:
	_overlay = ColorRect.new()
	_overlay.color = Color("#06132a89")
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_overlay)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var edge := S.flat(Color("#0b1934f5"),S.GOLD,1,12)
	edge.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel",edge)
	center.add_child(panel)
	var body := VBoxContainer.new()
	panel.add_child(body)
	body.add_theme_constant_override("separation",13)
	body.custom_minimum_size.x=width
	S.label(body,title,25,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER).custom_minimum_size.y=42
	return body

func _show_picker() -> void:
	if is_instance_valid(_overlay): _overlay.queue_free()
	for item in [_window,_header,_status_lbl,_panel,_banner_lbl]:
		item.hide()
	var body := _modal("圣杯大逃杀    /    选择职阶",782)
	var intro := S.label(body,"七人争夺圣杯。收集晶石升级，第十天或仅剩三人时，前往大桥击破圣杯。",15,S.MIST,500,HORIZONTAL_ALIGNMENT_CENTER)
	intro.custom_minimum_size.y=27
	_party=HBoxContainer.new()
	body.add_child(_party)
	_party.add_theme_constant_override("separation",8)
	for kit in HGW2Kits.KITS:
		var choice := S.button(_party,"")
		choice.custom_minimum_size=Vector2(101,146)
		choice.size_flags_horizontal=SIZE_EXPAND_FILL
		var img:=SkillArt.thumbnail(choice,_faces[kit.id],91)
		S.place(img,7,8,91,91)
		var name_ := S.label(choice,kit.name,16,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
		S.place(name_,2,103,101,36)
		choice.pressed.connect(_choose_kit.bind(kit))
	_kit_info=S.label(body,"",15,S.IVORY,600,HORIZONTAL_ALIGNMENT_CENTER)
	_kit_info.custom_minimum_size.y=65
	var options := HBoxContainer.new()
	body.add_child(options)
	for text in ["返回主菜单","开始对战"]:
		var b:=S.button(options,text,text=="开始对战",16)
		b.custom_minimum_size.y=48
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		if text=="开始对战":
			b.pressed.connect(func(): _new_game(randi()%100000))
		else: b.pressed.connect(_exit_to_hub)
	_choose_kit(HGW2Kits.get_kit(_kit))

func _choose_kit(kit: Dictionary) -> void:
	_kit = kit.id
	for i in _party.get_child_count():
		var button: Button=_party.get_child(i)
		var chosen: bool=HGW2Kits.KITS[i].id==_kit
		button.add_theme_stylebox_override("normal",S.flat(Color("#263753") if chosen else S.INK,S.GOLD if chosen else S.LINE,3 if chosen else 1,7))
		button.modulate=Color.WHITE if chosen else Color("#b4c5d9")
	var skill: Dictionary=kit.skill
	var feature := "额外伤害 +%d" % int(skill.get("damage_bonus",0))
	if skill.has("stealth"): feature="隐藏行踪，持续至下次行动"
	if skill.has("aoe"): feature="对落点和相邻四格造成 %d 伤害" % skill.damage
	if skill.has("range_bonus"): feature+="   ·   射程 +%d" % skill.range_bonus
	_kit_info.text="生命 %d    魔力 %d    攻击 %d    射程 %d    移动 %d    速度 %d\n%s   /   %d 魔    %s" % [kit.hp,kit.mp,kit.atk,kit.range,kit.mov,kit.speed,skill.name,skill.cost,feature]

func _pump() -> void:
	if _pumping: return
	_pumping=true
	while not game.over:
		var pid := game.await_pid()
		if pid==0 and not _auto_demo:
			_awaiting_human=true
			_picked_move=[]
			_aim=false
			_aim_cell=[]
			_pumping=false
			_tab=0
			_scroll.scroll_vertical=0
			_refresh()
			return
		_refresh()
		await get_tree().create_timer(.33/_rate).timeout
		var decision := bot.choose_action(game,pid)
		game.apply_action(pid,decision)
		_flush_recent_events()
		await get_tree().create_timer(.10/_rate).timeout
	_pumping=false
	_refresh()
	_show_game_over()

func _submit_human(next: Dictionary) -> void:
	if not _awaiting_human or game.over: return
	_awaiting_human=false
	_picked_move=[]
	_aim=false
	_aim_cell=[]
	game.apply_action(0,{"action":next})
	_flush_recent_events()
	_pump()

func _player_name(pid: int) -> String:
	var p:=game.get_player(pid)
	return str(p.name)+" · "+str(p.kit_name)

func _select_tab(tab: int) -> void:
	_tab=tab
	_scroll.scroll_vertical=0
	_refresh_actions()

func _refresh() -> void:
	_visible.clear()
	if _watching():
		for p in game.alive_players():
			_visible.append(p.pid)
	else:
		_visible.append(0)
		for enemy in game.snapshot(0).enemies:
			_visible.append(enemy.pid)
	_moves=game.reachable_cells(0) if _awaiting_human else []
	var day := game.hour()>=6 and game.hour()<18
	_sky.modulate=Color("#b4d5ff") if day else Color("#7384b8")
	_land.self_modulate=Color.WHITE if day else Color("#a6b5db")
	_title_lbl.text = "圣杯大逃杀   /   第 %d 天   %02d:00     存活 %d / 7" % [game.day(),game.hour(),game.alive_players().size()]
	if game.grail.open:
		_title_lbl.text += "    圣杯 %d" % game.grail.hp
	if game.over:
		_status_lbl.text = "本局已结束"
	elif _awaiting_human:
		_status_lbl.text = "已移动，可选择一项行动" if game.moved_this_turn else "点选青色地格移动，也可原地行动。长按查看地格。"
		if _picked_move: _status_lbl.text = "确认后在新位置选择行动，可在移动前改选。"
		if _aim: _status_lbl.text = "选择高亮区域内的落点，确认后命中十字范围。"
	elif _watching():
		_status_lbl.text = "全图观战    /    "+_player_name(game.await_pid())+" 行动中"
	else:
		_status_lbl.text = _player_name(game.await_pid())+" 行动中"
	_refresh_actions()
	_board.queue_redraw()

func _word(msg: String, ink := S.MIST) -> Label:
	var line := S.label(_actions_box,msg,14,ink,500)
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	line.clip_text=false
	return line

func _action(label: String, cb: Callable, primary := false, icon: Texture2D = null) -> Button:
	var b := S.button(_actions_box,label,primary,14)
	b.custom_minimum_size.y=48
	if icon:
		b.icon=icon
		b.expand_icon=true
		b.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.add_theme_constant_override("icon_max_width",40)
	b.pressed.connect(cb)
	return b

func _fighter(p: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	_actions_box.add_child(row)
	SkillArt.thumbnail(row,_faces[p.kit_id],49)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(info)
	var title := _player_name(p.pid)+"   Lv.%d" % p.level
	if not game.over and game.await_pid()==p.pid: title+="   ◀"
	S.label(info,title,14,PLAYER_COLORS[p.pid],700).custom_minimum_size.y=23
	var detail := "生命 %d/%d   魔 %d/%d   晶 %d" % [p.hp,p.hp_max,p.mp,p.mp_max,p.quartz]
	if not p.alive:
		detail="第 %d 轮退场" % p.death_round
	elif p.pid not in _visible:
		detail="视野之外"
	S.label(info,detail,12,S.MIST).custom_minimum_size.y=22

func _refresh_actions() -> void:
	_scroll.visible=_tab!=2
	_log_lbl.visible=_tab==2
	for i in _tabs.get_child_count():
		S.style_button(_tabs.get_child(i),i==_tab,14)
	for child in _actions_box.get_children():
		_actions_box.remove_child(child)
		child.queue_free()
	if _tab==2: return
	if _tab==1:
		for p in game.players: _fighter(p)
		return
	var p:=game.get_player(0)
	if _watching() and not game.over:
		_fighter(game.get_player(game.await_pid()))
		_word("正在全图观战。点击定位跟随行动者，右上角切换播放速度。")
		for player in game.alive_players():
			_word("%s    击败 %d 人" % [_player_name(player.pid),player.kills],PLAYER_COLORS[player.pid])
		return
	_fighter(p)
	_word("攻击 %d   射程 %d   移动 %d   击败 %d" % [game.eff_atk(p),game.eff_range(p),game.eff_mov(p),p.kills])
	if p.buffs or p.talisman:
		var notes := PackedStringArray()
		for id in p.buffs: notes.append(HGW2Kits.get_kit(id).name)
		if p.talisman: notes.append("护符 · "+str(p.talisman.kind))
		_word("增益   "+" / ".join(notes),S.JADE)
	if not _awaiting_human:
		_word("等待其他从者行动…")
		return
	if p.pending_level:
		_word("升级   /   选择一项，可继续本轮行动。",S.GOLD)
		for i in p.pending_level.options.size():
			var option: Dictionary = p.pending_level.options[i]
			var label: String = option.label
			if option.cat=="stat":
				label = str({"atk":"攻击","hp_max":"生命上限","mp_max":"魔力上限","regen":"回魔","speed":"速度","mov":"移动","range":"射程"}.get(option.kind,option.kind))+" +%d" % option.v
			_action(label,func():
				if game.choose_upgrade(0,i):
					_flush_recent_events()
					_refresh())
		return
	if _picked_move:
		_action("确认移动  /  %d, %d" % [_picked_move[0]+1,_picked_move[1]+1],_move,true)
		_action("取消选点",_cancel)
		_word("移动后刷新视野，再选择攻击、技能或结束回合。")
		return
	var legal:=game.legal_actions(0)
	var skill:=game._eff_skill(p)
	var art := CityArt.portrait(_kit,true)
	if _aim:
		var send:=_action("确认释放  /  %d 魔" % skill.cost,func(): _submit_human({"type":"skill","target":{"cell":_aim_cell}}),true,art)
		send.disabled=_aim_cell.is_empty()
		_action("取消瞄准",_cancel)
		return
	if not legal.skill.is_empty():
		if skill.has("stealth"):
			_action("%s  ·  %d 魔" % [skill.name,skill.cost],func(): _submit_human({"type":"skill"}),true,art)
		elif skill.has("aoe"):
			_action("%s  ·  %d 魔" % [skill.name,skill.cost],func():
				_aim=true
				_refresh(),true,art)
		elif legal.skill_targets:
			for t in legal.skill_targets:
				_action("%s  /  %d魔  →  %s" % [skill.name,skill.cost,_target_label(t)],func(): _submit_human({"type":"skill","target":t}),true,art)
		else:
			_action("%s  ·  暂无目标" % skill.name,_cancel,false,art).disabled=true
	else:
		_action("%s  ·  还差 %d 魔" % [skill.name,skill.cost-p.mp],_cancel,false,art).disabled=true
	for t in legal.attacks:
		_action("普攻    →    "+_target_label(t),func(): _submit_human({"type":"attack","target":t}))
	for id in p.items:
		if id=="decoy":
			_word("替死分身  ·  致命伤害时自动触发",S.JADE)
		else:
			_action("使用   "+str(HGW2Config.LOOT_NAMES[id]),func(): _submit_human({"type":"item","item":id}))
	_action("结束回合" if game.moved_this_turn else "原地待机",func(): _submit_human({}))
	if not game.moved_this_turn: _word("点击地图选择移动点。双指放大，拖动查看远处。")

func _target_label(t: Dictionary) -> String:
	if t.has("player"):
		return _player_name(int(t["player"]))
	if t.has("guardian"):
		return "守护怪#%d" % int(t["guardian"])
	if t.has("grail"):
		return "★圣杯"
	return "?"



func _center(cell: Array) -> Vector2:
	return Vector2(cell[0]+.5,cell[1]+.5)*CELL

func _cell(pos: Vector2) -> Array:
	var local := _board.get_global_transform().affine_inverse()*pos
	return [floori(local.x/CELL),floori(local.y/CELL)]

func _draw_terrain() -> void:
	var landmarks := {}
	for key in M.LANDMARKS:
		landmarks[M.LANDMARKS[key]]=CityArt.LANDMARKS[key]
	var font := S.font(700)
	for y in M.H:
		for x in M.W:
			var pos := [x,y]
			var kind := M.terrain_at(pos)
			var tile: int = landmarks.get(pos,CityArt.TILES.get(kind,0))
			if not tile and (x*7+y*3)%13==0: tile=1
			var box:=Rect2(x*CELL,y*CELL,CELL,CELL)
			_land.draw_texture_rect_region(CityArt.TILESET,box,CityArt.region(tile))
			_land.draw_rect(box,Color("#18254191"),false,.84)
	for name_ in M.LANDMARKS:
		var pt := _center(M.LANDMARKS[name_])+Vector2(0,11)
		var width := font.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,9).x+5
		_land.draw_rect(Rect2(pt.x-width*.5,pt.y-7,width,13),Color("#07132edb"))
		_land.draw_string(font,pt+Vector2(-width*.5,3),name_,HORIZONTAL_ALIGNMENT_CENTER,width,9,S.IVORY)

func _draw_board() -> void:
	if not game: return
	var font:=S.font(700)
	var pulse := 0.5 if SettingsManager.reduced_fx else 0.5+0.5*sin(Time.get_ticks_msec()*.005)
	for ley in game.leylines:
		if ley.depleted or not ley.announced: continue
		var center := _center(ley.pos)
		_board.draw_circle(center,CELL*LEY_R,Color(S.JADE,.06+.09*pulse))
		_board.draw_circle(center,CELL*LEY_R,Color(S.JADE,.48+.49*pulse),false,1.6,true)
		var text := "灵脉  %d 轮" % maxi(0,ley.spawn_round-game.round)
		if ley.active: text="采集  %d / %d" % [ley.progress.get(0,0),HGW2Config.LEY_TIER_FILL[ley.tier]]
		_board.draw_rect(Rect2(center-Vector2(33,8),Vector2(66,16)),Color("#092134eb"))
		_board.draw_string(font,center+Vector2(-33,4),text,HORIZONTAL_ALIGNMENT_CENTER,66,10,S.JADE)
	if game.grail.open:
		var holy:=_center(M.GRAIL_POS)
		_board.draw_circle(holy,GRAIL_R*CELL,Color(S.GOLD,.09),true,-1,true)
		_board.draw_circle(holy,GRAIL_R*CELL,Color(S.GOLD,.7),false,2,true)
		_disc(_grail,holy,S.GOLD)
	for guardian in game.guardians:
		_disc(_faces.guardian,_center(guardian.pos),S.RUBY)
		_health(_center(guardian.pos),guardian.hp,HGW2Config.GUARDIAN_HP)
	for crate in game.crates:
		BattleOrb.jewel(_board,_center(crate.pos),9,Color("#db8bff"))
	if _aim:
		var p:=game.get_player(0)
		var reach:=game.eff_range(p)+int(game._eff_skill(p).get("range_bonus",0))
		for y in M.H:
			for x in M.W:
				if M.dist(p.pos,[x,y])<=reach: _highlight([x,y],Color("#d29efa"))
		if _aim_cell:
			for pos in [_aim_cell]+M.neighbors4(_aim_cell):
				if M.in_bounds(pos): _highlight(pos,S.RUBY)
	else:
		for pos in _moves:
			_highlight(pos,S.JADE)
		if _picked_move:
			_highlight(_picked_move,S.GOLD)
			_board.draw_dashed_line(_center(game.get_player(0).pos),_center(_picked_move),S.GOLD,2.0,6)
	for pid in _visible:
		var actor:=game.get_player(pid)
		var pos:=_center(actor.pos)
		if not game.over and pid==game.await_pid():
			_board.draw_circle(pos,17+2*pulse,Color.WHITE,false,1.4,true)
		_disc(_faces[actor.kit_id],pos,PLAYER_COLORS[pid])
		_health(pos,actor.hp,actor.hp_max)
		if pid==0:
			_board.draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,-23),pos+Vector2(5,-23),pos+Vector2(0,-17)]),S.GOLD)
		if actor.stealth: _board.draw_circle(pos,13,Color("#0b1b346f"))
		if _awaiting_human and pid!=0:
			_board.draw_arc(pos,15.5,-PI*.7,PI*.7,24,S.RUBY,1.8,true)

func _disc(icon: AtlasTexture, center: Vector2, ink: Color) -> void:
	_board.draw_circle(center,15,S.NIGHT,true,-1,true)
	_board.draw_circle(center,14,ink,true,-1,true)
	var extent := icon.atlas.get_size()
	BattleOrb.round_art(_board,icon.atlas,center,12.4,Rect2(icon.region.position/extent,icon.region.size/extent))

func _health(center: Vector2, hp: int, maximum: int) -> void:
	var at:=center-Vector2(12,16)
	_board.draw_rect(Rect2(at-Vector2.ONE,Vector2(26,5)),S.NIGHT)
	_board.draw_rect(Rect2(at,Vector2(24*float(hp)/maxi(1,maximum),3)),S.JADE if hp*3>maximum else S.RUBY)

func _highlight(cell: Array, color: Color) -> void:
	var patch:=Rect2(_center(cell)-Vector2(14,14),Vector2(28,28))
	_board.draw_rect(patch,Color(color,.24))
	_board.draw_rect(patch,color,false,1.35)

func _tap(point: Vector2) -> void:
	if not _awaiting_human: return
	var cell:=_cell(point)
	if not M.in_bounds(cell): return
	_banner_lbl.hide()
	_tab=0
	if _aim:
		var p:=game.get_player(0)
		if M.dist(cell,p.pos)>game.eff_range(p)+int(game._eff_skill(p).get("range_bonus",0)):
			_status_lbl.text="超出施法范围，请重新选点。"
			return
		_aim_cell=cell
	elif cell in _moves:
		_picked_move=cell if _picked_move!=cell else []
	elif cell==game.get_player(0).pos:
		_picked_move=[]
	else:
		_describe(point)
		return
	_refresh()

func _describe(point: Vector2) -> void:
	var cell:=_cell(point)
	if not M.in_bounds(cell): return
	var terrain:=str({".":"草地",",":"道路","T":"森林","B":"桥梁","M":"山地","H":"建筑","~":"水域"}.get(M.terrain_at(cell),""))
	var text: String="%s    %s   /   %d, %d" % [M.zone_of(cell),terrain,cell[0]+1,cell[1]+1]
	if not M.walkable(cell): text += "    不可进入"
	for pid in _visible:
		var p:=game.get_player(pid)
		if p.pos==cell:
			text=" %s    %d 血    %d 魔    射程 %d" % [_player_name(pid),p.hp,p.mp,game.eff_range(p)]
	_status_lbl.text=text

func _move() -> void:
	if not _awaiting_human or not game.commit_move(0,_picked_move): return
	_picked_move=[]
	SFXManager.play("dodge")
	_flush_recent_events()
	_refresh()
	if not _moves:
		_status_lbl.text="已抵达，选择攻击、技能或结束回合。"

func _cancel() -> void:
	_picked_move=[]
	_aim_cell=[]
	_aim=false
	_refresh()

func _exit_to_hub() -> void:
	SceneManager.go_to("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_overlay) or not game: return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed):
		_cancel()
	elif _touch.handle(event,_window.get_global_rect()):
		get_viewport().set_input_as_handled()

func _show_game_over() -> void:
	_flush_recent_events()
	var won := game.winner==0
	var body := _modal("圣杯归属   /   "+_player_name(game.winner) if game.winner>=0 else "圣杯争夺结束   /   平局",485)
	SFXManager.play("victory" if won else "defeat")
	var cup := SkillArt.thumbnail(body,_grail,124)
	cup.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	S.label(body,"第 %d 天   ·   第 %d 轮   ·   你击败了 %d 人" % [game.day(),game.round,game.get_player(0).kills],15,S.IVORY,600,HORIZONTAL_ALIGNMENT_CENTER).custom_minimum_size.y=33
	var replay := S.button(body,"重新选择职阶",true)
	replay.custom_minimum_size.y=46
	replay.pressed.connect(_show_picker)
	var menu := S.button(body,"返回主菜单")
	menu.custom_minimum_size.y=46
	menu.pressed.connect(_exit_to_hub)

func _flush_recent_events() -> void:
	while _event_cursor < game.events.size():
		var e: Dictionary = game.events[_event_cursor]
		_event_cursor += 1
		var txt := _event_text(e)
		if txt != "":
			_append_log(txt)
		if e.t=="damaged" and (e.pid in _visible or e.pid==0):
			SFXManager.play("attack",.6)
			if not SettingsManager.reduced_fx:
				var hit := _center(game.get_player(e.pid).pos)
				_board.add_child(ArenaFX.new(hit,hit,S.GOLD,"strike"))
		var t: String = e["t"]
		if t == "aoe_cast" and (e.pid==0 or e.pid in _visible) and not SettingsManager.reduced_fx:
			var center := _center(e.cell)
			_board.add_child(ArenaFX.new(_center(game.get_player(e.pid).pos),center,Color("#bc7ffa"),"nova"))
		if t == "ley_announced":
			var left := _ley_rounds_left(int(e["id"]))
			_show_banner("⚠ 灵脉涌动 · %s（%d 轮后开启）" % [M.zone_of(e["pos"]), left], 3200)
		elif t == "ley_active":
			_show_banner("灵脉开启 · %s（%d 级）" % [M.zone_of(e["pos"]), int(e["tier"])], 2600)
		elif t == "grail_opened":
			_show_banner("★ 圣杯降临未远川大桥 ★", 3600)
		elif t == "level_up" and int(e.get("pid", -1)) == 0:
			_show_banner("★ 升级！Lv%d — 右侧三选一 ★" % int(e["level"]), 3000)
	_board.queue_redraw()


func _ley_rounds_left(ley_id: int) -> int:
	for l in game.leylines:
		if l["id"] == ley_id:
			return maxi(0, int(l["spawn_round"]) - game.round)
	return 0


func _show_banner(text: String, dur_msec: int = 2600) -> void:
	_banner_lbl.text = text
	_banner_lbl.visible = true
	_banner_until = Time.get_ticks_msec() + dur_msec



func _event_text(e: Dictionary) -> String:
	var pid := int(e.get("pid", -1))
	var by := int(e.get("by", -2))
	match String(e["t"]):
		"damaged":
			return "%s 受到 %d 点伤害" % [_who(pid),int(e.dmg)]
		"killed":
			return "[color=#e24b4a]%s 击杀了 %s[/color]" % [_who(by), _who(pid)]
		"grail_opened":
			return "[color=#fac775]★ 圣杯降临未远川大桥！[/color]"
		"grail_damaged":
			return "%s 攻击圣杯（-%d，剩 %d）" % [_who(pid), int(e["dmg"]), int(e["hp"])]
		"grail_claimed":
			return "[color=#fac775]★ %s 取得圣杯！[/color]" % _who(pid)
		"guardian_killed":
			return "[color=#b5762a]%s 讨伐守护怪，获得%s符[/color]" % [_who(by), String(e["talisman"])]
		"ley_completed":
			return "[color=#4fd8e8]%s 采集灵脉成功（%d 级，+%d圣晶石）[/color]" % [_who(pid), int(e["tier"]), int(e.get("quartz", 0))]
		"ley_announced":
			return "[color=#4fd8e8]公告：灵脉涌动[/color]"
		"level_up":
			return "[color=#c79aec]%s 升到 Lv%d！三选一：道具/属性/技能强化[/color]" % [_who(pid), int(e["level"])]
		"level_pick":
			return "[color=#c79aec]%s 选择了「%s」[/color]" % [_who(pid), String(e.get("label", ""))]
		"kill_reward":
			return "%s 击杀奖励：回血%d" % [_who(pid), int(e["heal"])]
		"mp_drained":
			return "[color=#888780]%s 魔力上限被圣杯抽走（剩 %d）[/color]" % [_who(pid), int(e["mp_max"])]
		"stealth":
			return "%s 消除了气息…" % _who(pid)
		"crate_taken":
			return "[color=#b48ae8]%s 的圣晶石被拾取——这里有人来过[/color]" % [String(e.get("zone", ""))]
		"decoy_used":
			return "[color=#e8d08a]%s 的替死分身挡下了致命一击！[/color]" % [_who(pid)]
		"scan_used":
			return "[color=#8ac4e8]%s 启动了全局扫描[/color]" % [_who(pid)]
		"item_used":
			return "%s 使用了道具" % _who(pid)
		"game_over":
			return "[b]对局结束[/b]"
	return ""


func _who(pid: int) -> String:
	if pid < 0:
		return "圣杯压制"
	return _player_name(pid)


func _append_log(txt: String) -> void:
	_log_lbl.append_text(txt + "\n")
