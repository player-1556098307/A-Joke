## HGW2 回归测试 — 规则核心逐组断言（headless 场景运行，沿用 A-组编号 + 退出码风格）
## 运行：godot --headless --path . res://tests/hgw2_test.tscn
extends Node

var _pass := 0
var _fail := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("PASS: ", msg)
	else:
		_fail += 1
		print("FAIL: ", msg)


func _ready() -> void:
	await get_tree().process_frame
	_group_a_map()
	_group_b_setup()
	_group_c_order()
	_group_d_move()
	_group_e_combat()
	_group_f_guardian()
	_group_g_leyline()
	_group_h_endgame()
	_group_i_determinism()
	_group_j_loot()
	_group_k_level()
	print("==== HGW2 测试: %d 通过 / %d 失败 ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _mk(players: Array, seed_val: int = 1) -> HGW2Game:
	var g := HGW2Game.new()
	g.setup({"seed": seed_val, "players": players})
	return g


func _pass_round(g: HGW2Game) -> void:
	# 全员待机恰好推完当前一轮
	var r := g.round
	while not g.over and g.round == r:
		g.apply_action(g.await_pid(), {})


func _act_when(g: HGW2Game, pid: int, action: Dictionary) -> void:
	# 等到轮到 pid 再执行（其余人待机）
	while not g.over and g.await_pid() != pid:
		g.apply_action(g.await_pid(), {})
	if not g.over:
		g.apply_action(pid, action)


func _teleport(g: HGW2Game, pid: int, pos: Array) -> void:
	g.get_player(pid)["pos"] = pos.duplicate()  # 白盒布置（沿用旧测试风格）


# ══ A 地图与职阶 ═══════════════════════════════════════════════════════════

func _group_a_map() -> void:
	_assert(HGW2Map.validate() == "", "A1: 地图行宽/特性点合法")
	_assert(HGW2Map.connectivity_ok(), "A2: 全图可行走格连通")
	var archer_range: int = HGW2Kits.get_kit("archer")["range"]
	for k in HGW2Kits.KITS:
		if int(k["range"]) <= 2:
			_assert(int(k["mov"]) + int(k["range"]) >= archer_range,
				"A3: %s 威胁圈 ≥ 弓兵射程（风筝红线）" % k["id"])
	_assert(HGW2Kits.KITS.size() == 7, "A4: 七职阶齐备")


# ══ B 初始化 ═══════════════════════════════════════════════════════════════

func _group_b_setup() -> void:
	var ps: Array = []
	for i in 7:
		ps.append({"name": "P%d" % i})
	var g := _mk(ps, 42)
	_assert(g.round == 1, "B1: setup 后进入第 1 轮")
	_assert(g.alive_players().size() == 7, "B2: 7 人存活")
	var kits: Array = g.players.map(func(p): return p["kit_id"])
	var kit_set := {}
	for k in kits:
		kit_set[k] = true
	_assert(kit_set.size() == 7, "B3: 职阶互不重复")
	var g2 := _mk(ps, 42)
	_assert(g2.players[0]["pos"] == g.players[0]["pos"] and g2.players[0]["kit_id"] == g.players[0]["kit_id"],
		"B4: 同 seed 出生点/职阶一致")


# ══ C 行动顺序 ═════════════════════════════════════════════════════════════

func _group_c_order() -> void:
	var g := _mk([{"name": "L", "kit_id": "lancer"}, {"name": "B", "kit_id": "berserker"},
		{"name": "A", "kit_id": "archer"}])
	_assert(g.order[0] == 0, "C1: 速度最高者先手（枪兵 speed8）")
	_assert(g.order.size() == 3, "C2: 顺序包含全部存活玩家")


# ══ D 移动 ═════════════════════════════════════════════════════════════════

func _group_d_move() -> void:
	var g := _mk([{"name": "S", "kit_id": "saber"}, {"name": "A", "kit_id": "archer"}])
	var p0 := g.get_player(0)
	var cells := g.reachable_cells(0)
	_assert(cells.size() > 0, "D1: 有可达格")
	_assert(not cells.has(g.get_player(1)["pos"]), "D2: 他人占格不可进入")
	var dest: Array = cells[0]
	g.apply_action(0, {"move_to": dest})
	_assert(p0["pos"] == dest, "D3: 移动生效")
	var illegal: Array = [0, 13] if dest != [0, 13] else [19, 0]
	_act_when(g, 0, {"move_to": illegal})
	_assert(p0["pos"] == dest, "D4: 非法移动被拒（原地不动）")


# ══ E 战斗/视野/隐身 ═══════════════════════════════════════════════════════

func _group_e_combat() -> void:
	var g := _mk([{"name": "S", "kit_id": "saber"}, {"name": "K", "kit_id": "berserker"}])
	_teleport(g, 0, [8, 8])
	_teleport(g, 1, [9, 8])  # 相邻
	g.apply_action(0, {"action": {"type": "attack", "target": {"player": 1}}})
	_assert(int(g.get_player(1)["hp"]) == 16 - 3, "E1: 普攻伤害=atk（16-3=13）")
	_teleport(g, 0, [8, 8])
	_teleport(g, 1, [9, 2])  # 距离 7
	var hp0: int = g.get_player(0)["hp"]
	_act_when(g, 1, {"action": {"type": "attack", "target": {"player": 0}}})
	_assert(int(g.get_player(0)["hp"]) == hp0, "E2: 射程外攻击被拒（无伤害）")
	# 视野：archer(射程4)看不见5格外敌人；2格内可见
	var g2 := _mk([{"name": "A", "kit_id": "archer"}, {"name": "Z", "kit_id": "assassin"},
		{"name": "S", "kit_id": "saber"}])
	_teleport(g2, 0, [8, 8])
	_teleport(g2, 1, [8, 3])   # 距 archer 5 格 > 视野4 → 不可见
	_teleport(g2, 2, [8, 10])  # 距 archer 2 格 ≤ 视野4 → 可见
	var snap := g2.snapshot(0)
	_assert(snap["enemies"].size() == 1 and snap["enemies"][0]["pid"] == 2, "E3: 视野=射程过滤敌方")
	# 隐身：assassin 技能后从敌方快照消失
	var g3 := _mk([{"name": "Z", "kit_id": "assassin"}, {"name": "A", "kit_id": "archer"}])
	_teleport(g3, 0, [8, 8])
	_teleport(g3, 1, [9, 8])
	g3.apply_action(0, {"action": {"type": "skill", "target": {}}})
	_assert(bool(g3.get_player(0)["stealth"]) == true, "E4: 气配遮断进入隐身")
	_assert(g3.snapshot(1)["enemies"].is_empty(), "E5: 隐身者从敌方视野消失")
	# 击杀：奖励与职阶增益
	var g4 := _mk([{"name": "S", "kit_id": "saber"}, {"name": "K", "kit_id": "berserker"}])
	_teleport(g4, 0, [8, 8])
	_teleport(g4, 1, [9, 8])
	g4.get_player(1)["hp"] = 3
	g4.get_player(0)["hp"] = 5  # 先受伤，验证击杀回血
	g4.apply_action(0, {"action": {"type": "attack", "target": {"player": 1}}})
	_assert(bool(g4.get_player(1)["alive"]) == false, "E6: 致命伤淘汰")
	_assert(int(g4.get_player(0)["hp"]) > 5, "E7: 击杀回血")
	_assert(g4.get_player(0)["buffs"] == ["berserker"], "E8: 获得狂战士职阶增益")
	_assert(g4.eff_atk(g4.get_player(0)) == 4, "E9: 增益后 atk=4")


# ══ F 守护怪与符咒 ═════════════════════════════════════════════════════════

func _group_f_guardian() -> void:
	var g := _mk([{"name": "S", "kit_id": "lancer"}, {"name": "A", "kit_id": "archer"}])
	_assert(g.guardians.is_empty(), "F1: 开局无守护怪")
	while g.round < 12 and not g.over:
		g.apply_action(g.await_pid(), {})
	_assert(g.round == 12, "F1b: 推进到第 1 天 12:00")
	_assert(g.guardians.size() == 2, "F2: 12:00 双点刷新守护怪")
	var gid: int = g.guardians[0]["id"]
	var gpos: Array = g.guardians[0]["pos"]
	var actor := g.await_pid()
	_teleport(g, actor, [gpos[0] + 1, gpos[1]])
	g.apply_action(actor, {"action": {"type": "attack", "target": {"guardian": gid}}})
	var target_g := {}
	for gg in g.guardians:
		if gg["id"] == gid:
			target_g = gg
	_assert(not target_g.is_empty() and int(target_g["hp"]) < HGW2Config.GUARDIAN_HP, "F3: 守护怪可被攻击")
	target_g["hp"] = 1
	_act_when(g, actor, {"action": {"type": "attack", "target": {"guardian": gid}}})
	_assert(not g.get_player(actor)["talisman"].is_empty(), "F4: 最后一刀获得符咒")


# ══ G 灵脉 ═════════════════════════════════════════════════════════════════

func _group_g_leyline() -> void:
	var g := _mk([{"name": "S", "kit_id": "saber"}, {"name": "A", "kit_id": "archer"}])
	var ley: Dictionary = g.leylines[0]
	ley["active"] = true  # 白盒：跳过日程直接测机制
	_teleport(g, 0, ley["pos"])          # saber 站进灵脉
	_teleport(g, 1, [19, 0])             # archer 远离
	ley["progress"][0] = 2               # 已灌 2 轮，tier1 满 3
	_pass_round(g)
	_assert(bool(ley["depleted"]) == true, "G1: 独占采集成功后枯竭")
	var gained: int = HGW2Config.QUARTZ_LEY_BASE + HGW2Config.QUARTZ_LEY_PER_TIER
	_assert(int(g.get_player(0)["level"]) == 2, "G2: 灵脉完成+%d晶石≈恰好一级，到手即升级" % gained)
	# 并立僵持：双方都在圈内，进度照常涨但无人能完成
	var g2 := _mk([{"name": "S", "kit_id": "saber"}, {"name": "A", "kit_id": "archer"}])
	var ley2: Dictionary = g2.leylines[0]
	ley2["active"] = true
	_teleport(g2, 0, ley2["pos"])
	_teleport(g2, 1, [ley2["pos"][0] + 1, ley2["pos"][1]])
	for i in 6:
		_pass_round(g2)
	_assert(bool(ley2["depleted"]) == false and int(ley2["progress"].get(0, 0)) >= 5,
		"G3: 并立时进度照常涨但无人能完成")


# ══ H 终局 ═════════════════════════════════════════════════════════════════

func _group_h_endgame() -> void:
	var g := _mk([{"name": "A", "kit_id": "archer"}, {"name": "Z", "kit_id": "assassin"},
		{"name": "L", "kit_id": "lancer"}, {"name": "S", "kit_id": "saber"}])
	_assert(bool(g.grail["open"]) == false, "H1: 4人局开局圣杯未开")
	g.get_player(3)["alive"] = false  # 白盒减员
	g._check_endgame()
	_assert(bool(g.grail["open"]) == true, "H2: 存活≤3 圣杯开启")
	# 枪兵(8)先手、狂战士(4)次之、剑士(5)第三：order=[0,1,2]
	var g2 := _mk([{"name": "L", "kit_id": "lancer"}, {"name": "B", "kit_id": "berserker"},
		{"name": "S", "kit_id": "saber"}])
	g2.grail["open"] = true
	for p in g2.alive_players():
		p["last_grail_hit"] = g2.round
	_teleport(g2, 0, [11, 6])   # 圣杯点上
	_teleport(g2, 1, [15, 13])  # 圈外 dist 11
	_teleport(g2, 2, [10, 8])   # 圈内 dist 3
	g2.get_player(0)["mp"] = 2
	var hp_grail: int = g2.grail["hp"]
	g2.apply_action(0, {"action": {"type": "attack", "target": {"grail": true}}})
	_assert(int(g2.grail["hp"]) == hp_grail - 3, "H3: 攻击圣杯造成 atk 伤害")
	_assert(int(g2.get_player(0)["mp"]) == 4, "H4: 打圣杯回魔（2+2）")
	var hp1: int = g2.get_player(1)["hp"]
	g2.apply_action(g2.await_pid(), {})
	g2.apply_action(g2.await_pid(), {})
	_assert(int(g2.get_player(1)["hp"]) == hp1 - HGW2Config.GRAIL_DOT_DAMAGE, "H5: 半径5外每轮掉血")
	g2.get_player(2)["last_grail_hit"] = g2.round - 4
	var mpmax_before: int = g2.get_player(2)["mp_max"]
	_pass_round(g2)
	_assert(int(g2.get_player(2)["mp_max"]) == mpmax_before - 1, "H6: 3轮未打圣杯扣魔力上限")
	g2.grail["hp"] = 1
	_act_when(g2, 0, {"action": {"type": "attack", "target": {"grail": true}}})
	_assert(g2.over and g2.winner == 0 and g2.result == "grail_claim", "H7: 最后一击者获胜")


# ══ I 确定性 ═══════════════════════════════════════════════════════════════

func _group_i_determinism() -> void:
	var run := func() -> String:
		var ps: Array = []
		for i in 7:
			ps.append({"name": "P%d" % i})
		var g := HGW2Game.new()
		g.setup({"seed": 7, "players": ps})
		var bot := HGW2Bot.new()
		var guard := 0
		while not g.over and guard < 5000:
			g.apply_action(g.await_pid(), bot.choose_action(g, g.await_pid()))
			guard += 1
		return JSON.stringify(g.events) + "|" + str(g.winner) + "|" + str(g.round)
	var a: String = run.call()
	var b: String = run.call()
	_assert(a == b, "I1: 同 seed 完整对局事件流完全一致（可重放）")
	_assert(a.length() > 100, "I2: 事件流非空")


# ══ J 物资点与道具 ══════════════════════════════════════════════════════════

func _group_j_loot() -> void:
	var g := _mk([{"name": "S", "kit_id": "lancer"}, {"name": "A", "kit_id": "archer"}])
	_assert(g.crates.is_empty(), "J1: 开局无物资")
	while g.round < 12 and not g.over:
		g.apply_action(g.await_pid(), {})
	_assert(g.crates.size() == HGW2Config.LOOT_PER_WAVE, "J2: 半天刷新一波物资（3个）")
	var actor := g.await_pid()
	var crate_pos: Array = g.crates[0]["pos"]
	_teleport(g, actor, crate_pos)
	g.apply_action(actor, {})
	_assert(g.crates.size() == HGW2Config.LOOT_PER_WAVE - 1, "J3: 站上物资格回合结束自动拾取")
	_assert(int(g.get_player(actor)["quartz"]) == HGW2Config.QUARTZ_PER_CRATE, "J4: 拾取获得圣晶石×%d" % HGW2Config.QUARTZ_PER_CRATE)
	# 替死分身
	var g2 := _mk([{"name": "L", "kit_id": "lancer"}, {"name": "B", "kit_id": "berserker"}])
	g2.get_player(0)["items"] = ["decoy"]
	g2.get_player(0)["hp"] = 1
	_teleport(g2, 0, [8, 8])
	_teleport(g2, 1, [9, 8])
	_act_when(g2, 1, {"action": {"type": "attack", "target": {"player": 0}}})
	_assert(bool(g2.get_player(0)["alive"]) and int(g2.get_player(0)["hp"]) == 1, "J5: 替死分身挡下致命伤（留1血）")
	_assert(not g2.get_player(0)["items"].has("decoy"), "J6: 分身已消耗")
	# 全局扫描：无视距离与隐身
	var g3 := _mk([{"name": "Z", "kit_id": "assassin"}, {"name": "A", "kit_id": "archer"}])
	_teleport(g3, 0, [8, 8])
	_teleport(g3, 1, [15, 13])
	g3.apply_action(0, {"action": {"type": "skill", "target": {}}})  # 隐身
	g3.get_player(1)["items"] = ["scan"]
	_act_when(g3, 1, {"action": {"type": "item", "item": "scan"}})
	_assert(g3.snapshot(1)["enemies"].size() == 1, "J7: 全局扫描无视距离与隐身")
	# 拾取不再看背包（晶石恒可拾）；道具只从升级三选一获得
	var g4 := _mk([{"name": "L", "kit_id": "lancer"}, {"name": "A", "kit_id": "archer"}])
	g4.crates = [{"id": 1, "pos": [8, 8]}]
	g4.get_player(0)["items"] = ["heal", "mana"]
	_teleport(g4, 0, [8, 8])
	g4.apply_action(0, {})
	_assert(g4.crates.is_empty() and int(g4.get_player(0)["quartz"]) == HGW2Config.QUARTZ_PER_CRATE,
		"J8: 拾取晶石不受背包限制")


# ══ K 圣晶石与等级 ══════════════════════════════════════════════════════════

func _group_k_level() -> void:
	var g := _mk([{"name": "L", "kit_id": "lancer"}, {"name": "A", "kit_id": "archer"}])
	var p0 := g.get_player(0)
	g._gain_quartz(0, HGW2Config.QUARTZ_LEVEL_BASE_COST + 2)  # 升一级后多出1
	_assert(int(p0["level"]) == 2 and int(p0["quartz"]) == 1, "K1: 晶石够自动升级（扣费5余1）")
	var opts: Array = p0["pending_level"]["options"]
	_assert(opts.size() == 3, "K2: 升级三选一")
	var cats: Array = opts.map(func(o): return o["cat"])
	_assert(cats.has("item") and cats.has("stat") and cats.has("skill"), "K3: 道具/属性/技能强化各一档")
	# 选技能强化档（枪兵：伤害/耗魔/射程三选一随机，此处找到对应断言）
	var skill_idx := 0
	for i in opts.size():
		if opts[i]["cat"] == "skill":
			skill_idx = i
	var kind: String = opts[skill_idx]["kind"]
	var gk := {"skill_dmg": "dmg", "skill_cost": "cost", "skill_range": "range", "stealth_move": "stealth_move"}
	var key: String = gk[kind]
	var sg0: Dictionary = p0["skill_growth"].duplicate(true)
	g._apply_level_pick(0, skill_idx)
	_assert(int(p0["skill_growth"][key]) == int(sg0[key]) + 1 and p0["pending_level"].is_empty(),
		"K4: 技能强化生效（%s）" % kind)
	# 属性档生效
	g._gain_quartz(0, HGW2Config.QUARTZ_LEVEL_BASE_COST + 2)  # 再升一级（L2→3 需 6，现有1+7=8）
	var opts2: Array = p0["pending_level"]["options"]
	var stat_idx := 0
	for i in opts2.size():
		if opts2[i]["cat"] == "stat":
			stat_idx = i
	var stat_kind: String = opts2[stat_idx]["kind"]
	var growth0: Dictionary = p0["growth"].duplicate(true)
	g._apply_level_pick(0, stat_idx)
	_assert(int(p0["growth"][stat_kind]) > int(growth0[stat_kind]), "K5: 属性加成生效（%s）" % stat_kind)
	# 道具档入包
	g._gain_quartz(0, HGW2Config.QUARTZ_LEVEL_BASE_COST + 3)
	var opts3: Array = p0["pending_level"]["options"]
	var item_idx := 0
	for i in opts3.size():
		if opts3[i]["cat"] == "item":
			item_idx = i
	g._apply_level_pick(0, item_idx)
	_assert(p0["items"].size() >= 1, "K6: 道具档进入背包")
	# 技能实际威力：枪兵贯穿突刺（cost2 dmg+2），强化后 _eff_skill 反映成长
	var eff_skill: Dictionary = g._eff_skill(p0)
	_assert(int(eff_skill["cost"]) == 2 - int(p0["skill_growth"]["cost"])
		and int(eff_skill.get("damage_bonus", 0)) == 2 + int(p0["skill_growth"]["dmg"]),
		"K7: _eff_skill 应用技能成长（cost/dmg）")
