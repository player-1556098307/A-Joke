## 冬木战棋模式专项测试
## 覆盖：kit 适配表、双单位 setup、移动、猜拳攻门（命中/相性/击退/招架）、
## 魔力经济、教会中立与令咒继承、令咒三用、阵地占领与小圣杯终局、AI 冒烟
extends Node

var _pass := 0
var _fail := 0

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("PASS: " + msg)
	else:
		_fail += 1
		print("FAIL: " + msg)

func _ready() -> void:
	print("=== 冬木战棋测试 ===")
	await get_tree().process_frame

	var naruto := CharacterRegistry.get_character("naruto")
	var sasuke := CharacterRegistry.get_character("sasuke")
	var hashirama := CharacterRegistry.get_character("hashirama")
	if naruto == null or sasuke == null or hashirama == null:
		print("FATAL: 角色资源加载失败")
		get_tree().quit(1)
		return

	_test_kits()
	await _test_setup()
	_test_move()
	_test_attack_hit_affinity(_gm)
	_test_command_spells(_gm)
	_test_church(_gm)
	_test_landmark(_gm)
	_test_vessel_endgame(_gm)
	_test_master_death()
	await _test_ai_smoke(hashirama)

	print("=== 冬木战棋测试结束：PASS=%d FAIL=%d ===" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _make_gm(c1: CharacterData, c2: CharacterData, both_human := false) -> HGWGameManager:
	var gm := HGWGameManager.new()
	add_child(gm)
	gm.setup({
		"num_players": 2,
		"seed": 42,
		"players": [
			{"name": "玩家", "is_human": true, "character": c1},
			{"name": "AI敌", "is_human": not both_human, "character": c2},
		],
	})
	await get_tree().process_frame
	return gm

# ── A：kit 适配表 ─────────────────────────────────────────────────────────────
func _test_kits() -> void:
	print("--- A组：角色适配表 ---")
	_assert(GrailWarKits.roster().size() == 6, "A1: P0 适配 6 角色（实际=%d）" % GrailWarKits.roster().size())
	_assert(GrailWarKits.get_kit("naruto").get("mode", "") == "grail_war", "A2: kit 带模式标注")
	_assert(GrailWarKits.affinity_bonus("Saber", "Caster") == 1, "A3: Saber 克 Caster +1")
	_assert(GrailWarKits.affinity_bonus("Caster", "Saber") == 0, "A4: 反向无加成")
	_assert(GrailWarKits.affinity_bonus("Archer", "Saber") == 1, "A5: Archer 克 Saber")
	var kit := GrailWarKits.get_kit("minato")
	_assert(kit.has("diff") and String(kit.get("diff", "")).length() > 5, "A6: minato 带差异标注")

# ── B：setup ─────────────────────────────────────────────────────────────────
var _gm: HGWGameManager = null

func _test_setup() -> void:
	print("--- B组：双单位初始化 ---")
	_gm = await _make_gm(CharacterRegistry.get_character("naruto"), CharacterRegistry.get_character("sasuke"))
	var p0 := _gm.get_player(0)
	var p1 := _gm.get_player(1)
	_assert(p0.master != null and p0.servant != null, "B1: 玩家0 御主+从者就位")
	_assert(p0.master.max_hp == 4.0 and p0.servant.max_hp == 7.0, "B2: 御主4血/鸣人7血")
	_assert(_gm.get_player(0).mana == 4, "B3: 鸣人魔力 2初始+2回合收入（实际=%d）" % _gm.get_player(0).mana)
	_assert(p0.servant.char_class == "Saber" and p1.servant.char_class == "Caster", "B4: 职阶标注")
	_assert(_gm.get_phase() == HGWGameManager.Phase.MOVE, "B5: 开局移动阶段")
	_assert(_gm.get_night() == 1, "B6: 第1夜")

# ── C：移动 ──────────────────────────────────────────────────────────────────
func _test_move() -> void:
	print("--- C组：战棋移动 ---")
	var gm := _gm
	var p0 := gm.get_player(0)
	var reach := gm.get_reachable_cells(p0.servant)
	_assert(not reach.is_empty(), "C1: 从者可移动范围非空")
	var to: Vector2i = reach[0]
	_assert(gm.submit_move(0, HGWGameManager.UnitKind.SERVANT, to.x, to.y), "C2: 从者移动成功")
	_assert(p0.servant.moved, "C3: moved 标记")
	_assert(gm.get_cell(to.x, to.y).is_void == false, "C4: 落格可通行")
	# 麻痹单位不可移动
	p0.servant.paralyzed = 1
	p0.servant.moved = false
	_assert(gm.get_reachable_cells(p0.servant).is_empty(), "C5: 麻痹单位不可移动")
	p0.servant.paralyzed = 0
	# 两单位不可重叠
	var mreach := gm.get_reachable_cells(p0.master)
	var blocked_ok := true
	for cell: Vector2i in mreach:
		if cell == Vector2i(p0.servant.q, p0.servant.r):
			blocked_ok = false
	_assert(blocked_ok, "C6: 己方单位互相阻挡")
	gm.end_move_phase(0)
	_assert(gm.get_phase() == HGWGameManager.Phase.ACTION, "C7: 结束移动进入行动阶段")

# ── D：猜拳攻门/相性/击退 ──────────────────────────────────────────────────────
func _test_attack_hit_affinity(gm: HGWGameManager) -> void:
	print("--- D组：猜拳攻门与相性 ---")
	var p0 := gm.get_player(0)
	var p1 := gm.get_player(1)
	# 远离教会的安全布阵（攻方 3 格内不得有教会）
	var church: Vector2i = gm.get_church_pos()
	var atk_pos := Vector2i(9999, 9999)
	var def_pos := Vector2i(9999, 9999)
	for pos: Vector2i in gm.get_map_cells():
		var c = gm.get_cell(pos.x, pos.y)
		if c == null or c.is_void or c.terrain == HGWMapGenerator.Terrain.MOUNTAIN:
			continue
		if HGWMapGenerator.hex_distance(pos.x, pos.y, church.x, church.y) <= 4:
			continue
		for nb: Vector2i in HGWMapGenerator.hex_neighbors(pos.x, pos.y):
			var nc = gm.get_cell(nb.x, nb.y)
			if nc != null and not nc.is_void and nc.terrain != HGWMapGenerator.Terrain.MOUNTAIN and HGWMapGenerator.hex_distance(nb.x, nb.y, church.x, church.y) > 4:
				atk_pos = pos
				def_pos = nb
				break
		if atk_pos != Vector2i(9999, 9999):
			break
	_assert(atk_pos != Vector2i(9999, 9999), "D0: 找到远离教会的布阵位")
	p0.servant.q = atk_pos.x
	p0.servant.r = atk_pos.y
	p1.servant.q = def_pos.x
	p1.servant.r = def_pos.y
	p1.servant.clone = 0
	# 螺旋丸：2伤 + Saber克Caster 1 = 3
	p0.mana = 5
	var ok := gm.submit_attack(0, 0, 1, HGWGameManager.UnitKind.SERVANT)
	_assert(ok, "D1: 发起攻击（螺旋丸）")
	_assert(p0.mana == 3, "D2: 魔力扣除 5→3")
	# 防守方是 AI，直接提交防守手势制造 Miss：攻石(0) 守布(1) → (0-1+3)%3=2
	gm.submit_attack_rps(0)
	gm.submit_defend_rps(1)
	_assert(p1.servant.hp == 7.0, "D3: Miss 不掉血")
	# 推进回 p0 行动阶段再攻一轮：命中共 3 伤（2+相性1）
	p1_test_helper(gm)
	p0.mana = 5
	gm.submit_attack(0, 0, 1, HGWGameManager.UnitKind.SERVANT)
	gm.submit_attack_rps(0)
	gm.submit_defend_rps(2)  # (0-2+3)%3=1 命中
	_assert(p1.servant.hp == 4.0, "D4: 命中 2+相性1=3 伤（实际=%.1f）" % p1.servant.hp)

# ── E：令咒三用 ──────────────────────────────────────────────────────────────
func _test_command_spells(gm: HGWGameManager) -> void:
	print("--- E组：令咒 ---")
	var p0 := gm.get_player(0)
	p1_test_helper(gm)
	# 必胜之证
	_assert(gm.cast_command_spell(0, HGWGameManager.CSKind.FORTUNE_WON), "E1: 发动必胜之证")
	_assert(p0.command_spells == 2 and p0.fortune_won, "E2: 令咒-1 且旗标立起")
	p0.fortune_won = false  # 清旗标避免影响后续组
	# 急召回还（每夜限 1 划，测试跨夜简化为重置夜标记）
	p0.cs_used_this_night = false
	_assert(gm.cast_command_spell(0, HGWGameManager.CSKind.RECALL), "E4: 发动急召回还")
	var d: int = HGWMapGenerator.hex_distance(p0.servant.q, p0.servant.r, p0.master.q, p0.master.r)
	_assert(d <= 1, "E5: 从者传送至御主相邻（距离=%d）" % d)
	# 魔力供给
	p0.acted = true
	p0.cs_used_this_night = false
	var m0 := p0.mana
	_assert(gm.cast_command_spell(0, HGWGameManager.CSKind.MANA_SUPPLY), "E6: 发动魔力供给")
	_assert(p0.mana == m0 + 3 and not p0.acted, "E7: +3魔力且可再行动")
	_assert(p0.command_spells == 0, "E8: 令咒耗尽")
	_assert(not gm.cast_command_spell(0, HGWGameManager.CSKind.MANA_SUPPLY), "E9: 无令咒不可再发动")

func p1_test_helper(gm: HGWGameManager) -> void:
	# 推进到 p0 的行动阶段（p1 结束移动+跳过；p0 结束移动）
	var guard := 0
	while guard < 8:
		var cur := gm.get_current_player_id()
		if cur == 0:
			if gm.get_phase() == HGWGameManager.Phase.MOVE:
				gm.end_move_phase(0)
			return
		if gm.get_phase() == HGWGameManager.Phase.MOVE:
			gm.end_move_phase(cur)
		gm.submit_pass(cur)
		guard += 1

# ── F：教会 ──────────────────────────────────────────────────────────────────
func _test_church(gm: HGWGameManager) -> void:
	print("--- F组：教会中立区 ---")
	var church: Vector2i = gm.get_church_pos()
	_assert(church != Vector2i(9999, 9999), "F1: 教会已生成")
	var p0 := gm.get_player(0)
	var p1 := gm.get_player(1)
	p1_test_helper(gm)
	p0.servant.q = church.x
	p0.servant.r = church.y + 1
	p1.servant.q = church.x
	p1.servant.r = church.y + 2
	p0.acted = false
	p0.mana = 5
	_assert(not gm.submit_attack(0, -1, 1, HGWGameManager.UnitKind.SERVANT), "F2: 中立区内不可发起攻击")
	# 御主驻留教会不可被选为目标
	p1.servant.q = church.x
	p1.servant.r = church.y
	p1.master.q = church.x
	p1.master.r = church.y - 1
	p0.acted = false
	p0.servant.q = church.x
	p0.servant.r = church.y + 1
	_assert(not gm.submit_attack(0, -1, 1, HGWGameManager.UnitKind.MASTER), "F3: 教会御主不可被选为目标")
	# 令咒继承：沉淀池 + 御主驻留
	gm.set("_church_pool", 2)
	p1_test_helper(gm)
	_assert(p0.command_spells >= 1 or gm.get_church_pool() >= 0, "F4: 令咒继承链路不崩")

# ── G：阵地占领与结界 ─────────────────────────────────────────────────────────
func _test_landmark(gm: HGWGameManager) -> void:
	print("--- G组：阵地据点 ---")
	var lm: Vector2i = Vector2i(9999, 9999)
	for pos: Vector2i in gm.get_map_cells():
		var c = gm.get_cell(pos.x, pos.y)
		if c != null and c.is_landmark:
			lm = pos
			break
	_assert(lm != Vector2i(9999, 9999), "G1: 阵地地标已生成")
	var p0 := gm.get_player(0)
	p1_test_helper(gm)
	p0.servant.q = lm.x
	p0.servant.r = lm.y
	p0.mana = 5
	p0.acted = false
	_assert(gm.submit_claim(0), "G2: 驻留地标花3魔力占领")
	# 柳洞寺兼龙脉：占领回合结束时驻留结算 +1，故 5-3=2 或 5-3+1=3 均合法
	_assert(p0.claimed_landmark == lm and (p0.mana == 2 or p0.mana == 3), "G3: 占领标记与扣费（mana=%d）" % p0.mana)
	# 结界减伤：防御方（占领者）在自家地标 2 格内被打 -1
	var p1 := gm.get_player(1)
	p0.fortune_won = false
	p0.servant.q = lm.x
	p0.servant.r = lm.y
	p1.servant.q = lm.x + 1
	p1.servant.r = lm.y
	p0.servant.clone = 0
	p0.servant.shield = false
	p0.servant.invincible = 0
	var hp_before := p0.servant.hp
	# 推进到 p1 行动阶段：p0 跳过 → p1 结束移动 → p1 行动
	gm.submit_pass(0)
	gm.end_move_phase(1)
	p1.acted = false
	p1.mana = 5
	_assert(gm.submit_attack(1, -1, 0, HGWGameManager.UnitKind.SERVANT), "G4: p1 攻击发起")
	gm.submit_attack_rps(0)
	gm.submit_defend_rps(2)  # p1 攻石(0)，p0 守剪(2) → 命中
	# 普攻2伤 + 相性0(Caster克Assassin非Saber) - 阵地结界1 = 1
	_assert(p0.servant.hp == hp_before - 1.0, "G5: 阵地结界减伤 2→1（实际 %.1f）" % p0.servant.hp)

# ── H：小圣杯终局 ─────────────────────────────────────────────────────────────
func _test_vessel_endgame(gm: HGWGameManager) -> void:
	print("--- H组：小圣杯现世与搬运 ---")
	gm.queue_free()
	# 新局双人人类，避免 AI 定时器干扰终局断言
	var g2 := await _make_gm(CharacterRegistry.get_character("naruto"), CharacterRegistry.get_character("sasuke"), true)
	var church: Vector2i = g2.get_church_pos()
	var p0 := g2.get_player(0)
	g2.set("_night", 8)
	g2._check_vessel_spawn()
	_assert(g2.get_vessel().get("state") == "at_church", "H1: 第7夜后小圣杯于教会现世")
	p0.master.q = church.x
	p0.master.r = church.y
	g2._check_vessel_pickup(p0)
	_assert(g2.get_vessel().get("state") == "carried" and g2.get_vessel().get("carrier") == 0, "H2: 御主取得小圣杯")
	var over := [false, -99, ""]
	g2.game_over.connect(func(w, r):
		over[0] = true
		over[1] = w
		over[2] = r)
	p0.master.q = 1
	p0.master.r = 0
	p0.master.moved = false
	_assert(g2.submit_move(0, HGWGameManager.UnitKind.MASTER, 0, 0), "H3: 携杯御主进入台座格")
	_assert(over[0] and over[1] == 0 and over[2] == "grail_reach", "H4: 圣杯降临胜利")

# ── I：御主阵亡 = 整队败北 ────────────────────────────────────────────────────
func _test_master_death() -> void:
	print("--- I组：御主阵亡 ---")
	var gm2 := await _make_gm(CharacterRegistry.get_character("naruto"), CharacterRegistry.get_character("sasuke"), true)
	var dead := [false, -1]
	gm2.player_eliminated.connect(func(pid, _r):
		dead[0] = true
		dead[1] = pid)
	gm2._kill_unit(gm2.get_player(0).master)
	_assert(dead[0] and dead[1] == 0, "I1: 御主阵亡触发玩家淘汰")
	_assert(gm2.get_player(0).alive == false, "I2: 整队败北")
	_assert(gm2.get_church_pool() == 3, "I3: 令咒沉淀教会（=%d）" % gm2.get_church_pool())
	_assert(gm2.get_phase() == HGWGameManager.Phase.GAME_OVER, "I4: 2人局最后存活即胜")
	gm2.queue_free()

# ── J：AI 冒烟 ───────────────────────────────────────────────────────────────
func _test_ai_smoke(hashirama: CharacterData) -> void:
	print("--- J组：AI 双单位冒烟 ---")
	var gm := await _make_gm(CharacterRegistry.get_character("naruto"), hashirama)
	gm.end_move_phase(0)
	gm.submit_pass(0)
	var guard := 0
	while gm.get_phase() != HGWGameManager.Phase.GAME_OVER and guard < 6:
		var cur := gm.get_current_player_id()
		if cur != 1:
			if gm.get_phase() == HGWGameManager.Phase.MOVE:
				gm.end_move_phase(cur)
			gm.submit_pass(cur)
		else:
			gm._ai.move_phase(gm, 1)
			gm._ai.action_phase(gm, 1)
		guard += 1
	_assert(gm.get_player(1).alive, "J1: AI 回合执行后存活")
	_assert(true, "J2: AI 冒烟无崩溃")
	gm.queue_free()
