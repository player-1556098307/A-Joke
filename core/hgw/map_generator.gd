## HGW Map Generator — 8-player shrinking-ring battle map
## 城镇式不规则地形：有机城墙轮廓 + 中心广场 + 放射大街/环路 + 建筑街区团块，
## 确定性修复与公平性验证沿用既有管线
class_name HGWMapGenerator
extends RefCounted

enum Terrain { VOID, PLAIN, FOREST, HIGHLAND, MOUNTAIN, FORTRESS, GRAIL, DESERT, SNOW }

const PLAYERS_TO_RADIUS := { 3: 8, 4: 10, 5: 12, 6: 14, 7: 16, 8: 18 }

# ── Tweakable parameters（城镇式生成）─────────────────────────────────────────

var TOWN_LOBE_AMP     := 0.24   # 城墙轮廓低频起伏（整体不规则度）
var TOWN_JAG_AMP      := 0.08   # 城墙轮廓高频锯齿（局部毛边）
var TOWN_RING_FRAC    := 0.58   # 环路半径占地图半径比例
var TOWN_BLOB_DENSITY := 0.085  # 建筑团块种子密度（占陆地格比例）
var FORTRESS_COUNT    := 6
var CA_PASSES         := 1
var LAND_THRESHOLD    := 0.38   # 仅被 _fill_small_void_pockets 引用

# ── Cell ──────────────────────────────────────────────────────────────────────

class Cell:
	var q: int
	var r: int
	var land_val: float = 0.0
	var elevation: float = 0.0
	var moisture: float = 0.0
	var temperature: float = 0.5
	var terrain: int = Terrain.PLAIN
	var is_void: bool = false
	var is_grail: bool = false
	var is_city: bool = false
	var is_key: bool = false
	var is_resource: bool = false
	var is_reward: bool = false
	var is_choke: bool = false
	var is_road: bool = false   # 城镇道路（广场/大街/环路/环墙道），渲染为路基色
	var is_leyline: bool = false   # 龙脉格：驻留回合结束 +1 魔力
	var is_landmark: bool = false  # 阵地地标（柳洞寺/城馆等），可降结界占领
	var landmark_name: String = ""
	var is_church: bool = false    # 冬木教会：中立区
	var is_bridge: bool = false    # 未远川大桥
	var res_tier: String = ""

	func _init(pq: int, pr: int) -> void:
		q = pq
		r = pr

# ── Generator state ───────────────────────────────────────────────────────────

var game_radius: int
var church_pos: Vector2i = Vector2i(9999, 9999)  # 冬木教会格（战棋模式用）
var radius: int
var base_seed: int
var num_players: int
var rng: RandomNumberGenerator
var cells: Dictionary = {}
var spawns: Array[Vector2i] = []
var stats: Dictionary = {}

var noise_angle: FastNoiseLite

func _init(p_radius: int, p_seed: int, p_num_players: int = 4) -> void:
	game_radius = p_radius
	radius = p_radius + 2
	base_seed = p_seed
	num_players = p_num_players
	rng = RandomNumberGenerator.new()
	_init_noise()

# ── Noise init（仅城墙轮廓噪声）──────────────────────────────────────────────

func _init_noise() -> void:
	noise_angle = FastNoiseLite.new()
	noise_angle.noise_type = FastNoiseLite.TYPE_PERLIN
	noise_angle.frequency = 0.8
	noise_angle.fractal_octaves = 2
	noise_angle.fractal_lacunarity = 2.0
	noise_angle.fractal_gain = 0.5

# ── Hex grid ──────────────────────────────────────────────────────────────────

static func hex_distance(q1: int, r1: int, q2: int, r2: int) -> int:
	return (abs(q1 - q2) + abs(q1 + r1 - q2 - r2) + abs(r1 - r2)) / 2

static func hex_neighbors(q: int, r: int) -> Array[Vector2i]:
	return [
		Vector2i(q + 1, r),
		Vector2i(q + 1, r - 1),
		Vector2i(q, r - 1),
		Vector2i(q - 1, r),
		Vector2i(q - 1, r + 1),
		Vector2i(q, r + 1),
	]

func make_grid() -> void:
	cells.clear()
	for q in range(-radius, radius + 1):
		for r in range(max(-radius, -q - radius), min(radius, -q + radius) + 1):
			cells[Vector2i(q, r)] = Cell.new(q, r)

# ── Land shape（城镇式不规则轮廓）────────────────────────────────────────────

func _town_land_shape(seed_val: int) -> void:
	noise_angle.seed = seed_val + 44444

	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		var dist: int = hex_distance(cell.q, cell.r, 0, 0)

		if dist > game_radius + 1:
			cell.terrain = Terrain.VOID
			cell.is_void = true
			cell.land_val = 0.0
			continue

		# 有机城墙轮廓：低频瓣状起伏 + 高频毛边，不同方向到达半径不同
		var angle: float = atan2(float(cell.r), float(cell.q))
		var a := angle
		if a < 0.0:
			a += TAU
		var reach: float = 1.0 \
			+ noise_angle.get_noise_1d(a * 1.7) * TOWN_LOBE_AMP \
			+ noise_angle.get_noise_1d(a * 5.3 + 31.7) * TOWN_JAG_AMP
		if float(dist) > float(game_radius) * reach:
			cell.terrain = Terrain.VOID
			cell.is_void = true
			cell.land_val = 0.0
		else:
			cell.land_val = 1.0

	# Force center to land
	var center_cell: Cell = cells[Vector2i(0, 0)]
	center_cell.land_val = 1.0
	center_cell.is_void = false

	# Remove fully isolated land cells (no land neighbors)
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if cell.is_void:
			continue
		var land_nbs: int = 0
		for nb: Vector2i in hex_neighbors(cell.q, cell.r):
			if cells.has(nb) and not (cells[nb] as Cell).is_void:
				land_nbs += 1
		if land_nbs == 0:
			cell.terrain = Terrain.VOID
			cell.is_void = true
# ── Connectivity repair ───────────────────────────────────────────────────────

func _flood_fill(start: Vector2i) -> Dictionary:
	var visited: Dictionary = {}
	if not cells.has(start) or (cells[start] as Cell).is_void:
		return visited
	var queue: Array[Vector2i] = [start]
	visited[start] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for nb: Vector2i in hex_neighbors(cur.x, cur.y):
			if cells.has(nb) and not visited.has(nb) and not (cells[nb] as Cell).is_void:
				visited[nb] = true
				queue.append(nb)
	return visited

func _get_border_cells(comp: Dictionary) -> Array[Vector2i]:
	# Only cells adjacent to void — avoids O(N²) bridge search on full component
	var border: Array[Vector2i] = []
	for pos: Vector2i in comp:
		for nb: Vector2i in hex_neighbors(pos.x, pos.y):
			if not comp.has(nb):
				border.append(pos)
				break
	return border

func _repair_connectivity() -> void:
	var center := Vector2i(0, 0)
	if not cells.has(center) or (cells[center] as Cell).is_void:
		return

	var main_comp := _flood_fill(center)

	var disconnected: Array[Vector2i] = []
	for pos: Vector2i in cells:
		if not (cells[pos] as Cell).is_void and not main_comp.has(pos):
			disconnected.append(pos)

	if disconnected.is_empty():
		return

	var dc_visited: Dictionary = {}
	var clusters: Array[Array] = []
	for pos: Vector2i in disconnected:
		if dc_visited.has(pos):
			continue
		var cluster: Array[Vector2i] = []
		var queue: Array[Vector2i] = [pos]
		dc_visited[pos] = true
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			cluster.append(cur)
			for nb: Vector2i in hex_neighbors(cur.x, cur.y):
				if cells.has(nb) and not dc_visited.has(nb) and not (cells[nb] as Cell).is_void and not main_comp.has(nb):
					dc_visited[nb] = true
					queue.append(nb)
		clusters.append(cluster)

	for cluster: Array in clusters:
		var best_score := 1e9
		var best_path: Array[Vector2i] = []
		var main_border := _get_border_cells(main_comp)

		for c_pos: Vector2i in cluster:
			for m_pos: Vector2i in main_border:
				var path := _hex_line(c_pos, m_pos)
				var score := 0.0
				var valid := true
				for p: Vector2i in path:
					if not cells.has(p):
						valid = false
						break
					if (cells[p] as Cell).is_void:
						score += 1.0 - (cells[p] as Cell).land_val + 0.3
				if not valid:
					continue
				if score < best_score:
					best_score = score
					best_path = path

		for p: Vector2i in best_path:
			var pcell: Cell = cells[p]
			if pcell.is_void:
				pcell.terrain = Terrain.PLAIN
				pcell.is_void = false
				pcell.land_val = LAND_THRESHOLD + 0.01

		main_comp = _flood_fill(center)

func _hex_line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var n: int = hex_distance(a.x, a.y, b.x, b.y)
	for i in range(n + 1):
		var t: float = float(i) / float(max(n, 1))
		var a_q := float(a.x)
		var a_r := float(a.y)
		var a_s := -a_q - a_r
		var b_q := float(b.x)
		var b_r := float(b.y)
		var b_s := -b_q - b_r
		var cq := a_q + (b_q - a_q) * t
		var cr := a_r + (b_r - a_r) * t
		var cs := a_s + (b_s - a_s) * t
		var rq := roundi(cq)
		var rr := roundi(cr)
		var rs := roundi(cs)
		var q_diff: float = abs(rq - cq)
		var r_diff: float = abs(rr - cr)
		var s_diff: float = abs(rs - cs)
		if q_diff > r_diff and q_diff > s_diff:
			rq = -rr - rs
		elif r_diff > s_diff:
			rr = -rq - rs
		result.append(Vector2i(rq, rr))
	return result

# ── Terrain assignment（城镇街区）────────────────────────────────────────────

func _cellular_automaton_cleanup() -> void:
	var exempt: Array[int] = [Terrain.FORTRESS, Terrain.GRAIL]
	for _pass in range(CA_PASSES):
		var changes: Dictionary = {}
		for pos: Vector2i in cells:
			var cell: Cell = cells[pos]
			if cell.is_void or cell.terrain in exempt or cell.is_road:
				continue
			var type_counts: Dictionary = {}
			for nb: Vector2i in hex_neighbors(cell.q, cell.r):
				if cells.has(nb) and not (cells[nb] as Cell).is_void:
					var nt: int = (cells[nb] as Cell).terrain
					type_counts[nt] = type_counts.get(nt, 0) + 1
			var my_count: int = type_counts.get(cell.terrain, 0)
			if my_count == 0:
				var best_t: int = cell.terrain
				var best_c: int = 0
				for t: int in type_counts:
					if type_counts[t] > best_c:
						best_c = type_counts[t]
						best_t = t
				if best_c > my_count:
					changes[pos] = best_t
		for pos: Vector2i in changes:
			(cells[pos] as Cell).terrain = changes[pos]

## 标记道路格：强制定为平原 + 打路基标记
func _mark_street(pos: Vector2i, street: Dictionary) -> void:
	if not cells.has(pos):
		return
	var c: Cell = cells[pos]
	if c.is_void or c.terrain == Terrain.GRAIL:
		return
	street[pos] = true
	c.is_road = true
	c.terrain = Terrain.PLAIN

func _assign_town_terrain(_seed_val: int) -> void:
	# 1) 陆地全reset为街道平面；elevation 仅作兼容字段（越靠中心越高）
	var land_cells: Array[Vector2i] = []
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if cell.is_void or cell.terrain == Terrain.VOID:
			continue
		cell.terrain = Terrain.PLAIN
		var d_norm: float = clampf(float(hex_distance(cell.q, cell.r, 0, 0)) / float(game_radius), 0.0, 1.0)
		cell.elevation = 0.25 + 0.55 * (1.0 - d_norm)
		land_cells.append(pos)

	var street: Dictionary = {}  # pos -> true

	# 2) 中心广场（圣杯台座周边）
	for pos: Vector2i in land_cells:
		if hex_distance(pos.x, pos.y, 0, 0) <= 2:
			_mark_street(pos, street)

	# 3) 环路 + 放射大街（大地图大街加宽到2格）
	var ring_r: int = clampi(int(round(float(game_radius) * TOWN_RING_FRAC)), 3, game_radius - 2)
	for pos: Vector2i in land_cells:
		if hex_distance(pos.x, pos.y, 0, 0) == ring_r:
			_mark_street(pos, street)
	var avenue_count: int = 5 + rng.randi_range(0, 2)
	var wide: bool = game_radius >= 12
	for i in range(avenue_count):
		var ang := TAU * float(i) / float(avenue_count) + rng.randf_range(-0.28, 0.28)
		var target := Vector2i(int(round(cos(ang) * float(ring_r))), int(round(sin(ang) * float(ring_r))))
		for p: Vector2i in _hex_line(Vector2i(0, 0), target):
			_mark_street(p, street)
			if wide:
				for nb: Vector2i in hex_neighbors(p.x, p.y):
					_mark_street(nb, street)

	# 4) 街区团块：先划 3~4 个城区，建筑围绕各自城区中心聚集成" quarters"
	var free: Array[Vector2i] = []
	for pos: Vector2i in land_cells:
		if not street.has(pos) and (cells[pos] as Cell).terrain == Terrain.PLAIN:
			free.append(pos)
	_shuffle_vec2i(free)
	var district_count: int = 3 + rng.randi_range(0, 1)
	var districts: Array[Vector2i] = []
	for pos: Vector2i in free:
		var d: int = hex_distance(pos.x, pos.y, 0, 0)
		var ok := true
		for c: Vector2i in districts:
			if hex_distance(pos.x, pos.y, c.x, c.y) < max(3, game_radius / 3):
				ok = false
				break
		if ok and d >= int(float(game_radius) * 0.3) and d <= int(float(game_radius) * 0.85):
			districts.append(pos)
		if districts.size() >= district_count:
			break
	var seed_count: int = int(float(land_cells.size()) * TOWN_BLOB_DENSITY)
	# 保底配额：至少3个园林团+3个高地团（奖励池/地标依赖），其余多为宅邸(山)
	var types: Array[int] = []
	for i in range(seed_count):
		if i < 3:
			types.append(Terrain.FOREST)
		elif i < 6:
			types.append(Terrain.HIGHLAND)
		else:
			var roll := rng.randf()
			if roll > 0.80:
				types.append(Terrain.FOREST)
			elif roll > 0.64:
				types.append(Terrain.HIGHLAND)
			else:
				types.append(Terrain.MOUNTAIN)
	for i in range(types.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = types[i]
		types[i] = types[j]
		types[j] = tmp
	var taken: Dictionary = {}
	for i in range(seed_count):
		if free.is_empty():
			break
		var origin: Vector2i
		if not districts.is_empty() and rng.randf() < 0.75:
			# 靠近某个城区中心撒种子，形成聚居区
			var dc: Vector2i = districts[rng.randi_range(0, districts.size() - 1)]
			origin = _nearest_free_near(dc, 1 + rng.randi_range(0, 3), free)
			if origin == Vector2i(999, 999):
				origin = free[rng.randi_range(0, free.size() - 1)]
		else:
			origin = free[rng.randi_range(0, free.size() - 1)]
		if taken.has(origin):
			continue
		var grown := _grow_blob(origin, types[i], rng.randi_range(3, 6), street, taken)
		for p: Vector2i in grown:
			taken[p] = true

	# 5) 冬木正史地标：未远川+大桥、龙脉、阵地据点、冬木教会
	_cellular_automaton_cleanup()
	_wall_street()
	_carve_river()
	_fill_small_void_pockets()
	_place_grail_war_sites()

## 未远川：一条弦向虚空河带（宽度1格，带一处折角），道路跨越处自动成桥
func _carve_river() -> void:
	var c: int = rng.randi_range(-int(game_radius * 0.5), int(game_radius * 0.5))
	if abs(c) <= 1:
		c = 2 if c >= 0 else -2
	var jog_r: int = rng.randi_range(-2, 2)  # 折角位置
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		var q_offset: int = c if pos.y <= jog_r else c + (1 if c > 0 else -1)
		if pos.x != q_offset:
			continue
		var dist: int = hex_distance(pos.x, pos.y, 0, 0)
		if dist <= 2 or cell.is_grail:
			continue  # 让开中央广场与台座
		if cell.is_road:
			cell.is_bridge = true  # 道路跨越处成桥
			cell.terrain = Terrain.PLAIN
			cell.is_void = false
		else:
			cell.terrain = Terrain.VOID
			cell.is_void = true
			cell.is_road = false
			cell.terrain = Terrain.VOID

## 冬木正史地标：龙脉 ×3、阵地据点 ×4（柳洞寺兼最强龙脉）、冬木教会 ×1
func _place_grail_war_sites() -> void:
	var land: Array[Vector2i] = []
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if not cell.is_void and not cell.is_bridge and cell.terrain != Terrain.GRAIL:
			land.append(pos)
	var d_of := func(pos: Vector2i) -> int:
		return hex_distance(pos.x, pos.y, 0, 0)

	# 龙脉 ×3：0.3R~0.7R 环带 plain/forest 格，两两间距 >= R/3
	var leylines: Array[Vector2i] = []
	var ley_candidates: Array[Vector2i] = []
	for pos: Vector2i in land:
		var cell: Cell = cells[pos]
		var d: int = d_of.call(pos)
		if cell.terrain in [Terrain.PLAIN, Terrain.FOREST] and d >= int(game_radius * 0.3) and d <= int(game_radius * 0.7):
			ley_candidates.append(pos)
	_shuffle_vec2i(ley_candidates)
	for pos: Vector2i in ley_candidates:
		if leylines.size() >= 3:
			break
		var ok := true
		for p: Vector2i in leylines:
			if hex_distance(pos.x, pos.y, p.x, p.y) < max(3, game_radius / 3):
				ok = false
				break
		if ok:
			leylines.append(pos)
			(cells[pos] as Cell).is_leyline = true

	# 阵地据点 ×4：贴建筑团的 plain 格，间距 >= R/2
	var names := ["柳洞寺", "爱因兹贝伦城", "卫宫宅", "远坂宅"]
	var landmarks: Array[Vector2i] = []
	var lm_candidates: Array[Vector2i] = []
	for pos: Vector2i in land:
		var cell: Cell = cells[pos]
		if cell.terrain != Terrain.PLAIN or cell.is_leyline:
			continue
		var adj_building := false
		for nb: Vector2i in hex_neighbors(pos.x, pos.y):
			if cells.has(nb) and (cells[nb] as Cell).terrain == Terrain.MOUNTAIN:
				adj_building = true
				break
		if adj_building:
			lm_candidates.append(pos)
	_shuffle_vec2i(lm_candidates)
	for i in range(names.size()):
		var placed := false
		for pos: Vector2i in lm_candidates:
			var d: int = d_of.call(pos)
			if d < int(game_radius * 0.25) or d > int(game_radius * 0.85):
				continue
			var ok := true
			for p: Vector2i in landmarks:
				if hex_distance(pos.x, pos.y, p.x, p.y) < max(4, game_radius / 2):
					ok = false
					break
			if not ok:
				continue
			var cell: Cell = cells[pos]
			cell.is_landmark = true
			cell.landmark_name = names[i]
			if names[i] == "柳洞寺":
				cell.is_leyline = true  # 最强龙脉
			landmarks.append(pos)
			placed = true
			break
		if not placed and not lm_candidates.is_empty():
			# 兜底：放宽间距要求随便放一个
			var pos: Vector2i = lm_candidates[0]
			var cell: Cell = cells[pos]
			cell.is_landmark = true
			cell.landmark_name = names[i]
			if names[i] == "柳洞寺":
				cell.is_leyline = true
			landmarks.append(pos)
			lm_candidates.erase(pos)

	# 冬木教会 ×1：外环道路格（贴城墙），距中心 >= 0.6R
	var church_candidates: Array[Vector2i] = []
	for pos: Vector2i in land:
		var cell: Cell = cells[pos]
		if cell.is_road and not cell.is_landmark and d_of.call(pos) >= int(game_radius * 0.6):
			church_candidates.append(pos)
	if not church_candidates.is_empty():
		var cc: Vector2i = church_candidates[rng.randi_range(0, church_candidates.size() - 1)]
		(cells[cc] as Cell).is_church = true
		church_pos = cc

## 从 origin 生长一个 terrain_type 团块（不侵占街道/圣杯/已占用格）
func _grow_blob(origin: Vector2i, terrain_type: int, max_size: int, street: Dictionary, taken: Dictionary) -> Array[Vector2i]:
	var blob: Array[Vector2i] = []
	if not _blob_can_take(origin, street, taken):
		return blob
	blob.append(origin)
	(cells[origin] as Cell).terrain = terrain_type
	var frontier: Array[Vector2i] = [origin]
	while blob.size() < max_size and not frontier.is_empty():
		var cur: Vector2i = frontier[rng.randi_range(0, frontier.size() - 1)]
		var options: Array[Vector2i] = []
		for nb: Vector2i in hex_neighbors(cur.x, cur.y):
			if _blob_can_take(nb, street, taken) and not blob.has(nb):
				options.append(nb)
		if options.is_empty():
			frontier.erase(cur)
			continue
		var pick: Vector2i = options[rng.randi_range(0, options.size() - 1)]
		(cells[pick] as Cell).terrain = terrain_type
		blob.append(pick)
		frontier.append(pick)
	return blob

func _blob_can_take(pos: Vector2i, street: Dictionary, taken: Dictionary) -> bool:
	if not cells.has(pos) or street.has(pos) or taken.has(pos):
		return false
	var cell: Cell = cells[pos]
	return not cell.is_void and cell.terrain == Terrain.PLAIN

## 距 center 半径 radius 内的随机空闲格；无则返回 (999,999)
func _nearest_free_near(center: Vector2i, radius: int, free: Array[Vector2i]) -> Vector2i:
	var options: Array[Vector2i] = []
	for pos: Vector2i in free:
		if hex_distance(pos.x, pos.y, center.x, center.y) <= radius:
			options.append(pos)
	if options.is_empty():
		return Vector2i(999, 999)
	return options[rng.randi_range(0, options.size() - 1)]
func _wall_street() -> void:
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if cell.is_void or cell.terrain == Terrain.GRAIL:
			continue
		for nb: Vector2i in hex_neighbors(pos.x, pos.y):
			if not cells.has(nb) or (cells[nb] as Cell).is_void:
				cell.terrain = Terrain.PLAIN
				cell.is_road = true
				break

## 地标要塞：选建筑团块（山/丘）改造，保持间距分布全图
func _fill_small_void_pockets() -> void:
	# Convert tiny isolated void pockets (≤2 cells) surrounded by land into plain
	var void_set: Array[Vector2i] = []
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if cell.is_void and cell.terrain == Terrain.VOID:
			void_set.append(pos)

	var visited: Dictionary = {}
	for pos: Vector2i in void_set:
		if visited.has(pos):
			continue
		var cluster: Array[Vector2i] = []
		var stack: Array[Vector2i] = [pos]
		visited[pos] = true
		while not stack.is_empty():
			var cur: Vector2i = stack.pop_back()
			cluster.append(cur)
			for nb: Vector2i in hex_neighbors(cur.x, cur.y):
				if cells.has(nb) and not visited.has(nb):
					var nb_cell: Cell = cells[nb]
					if nb_cell.is_void and nb_cell.terrain == Terrain.VOID:
						visited[nb] = true
						stack.append(nb)
		if cluster.size() <= 2:
			for p: Vector2i in cluster:
				var c: Cell = cells[p]
				c.terrain = Terrain.PLAIN
				c.is_void = false
				c.land_val = LAND_THRESHOLD + 0.01

# ── Spawn placement ───────────────────────────────────────────────────────────

func _passable_or_mild(pos: Vector2i) -> bool:
	if not cells.has(pos):
		return false
	var cell: Cell = cells[pos]
	return not cell.is_void and cell.terrain != Terrain.MOUNTAIN

func _is_passable(pos: Vector2i) -> bool:
	if not cells.has(pos):
		return false
	var t: int = (cells[pos] as Cell).terrain
	return t != Terrain.VOID and t != Terrain.MOUNTAIN

func _sector_of(pos: Vector2i) -> int:
	var angle: float = atan2(float(pos.y) * 0.86602540378, float(pos.x) + float(pos.y) * 0.5)
	if angle < 0.0:
		angle += 2.0 * PI
	return int(angle / (2.0 * PI) * num_players) % num_players

func place_spawns() -> void:
	# Spawn ring: between 65% and 85% of game_radius from center
	var inner_min: float = float(game_radius) * 0.65
	var inner_max: float = float(game_radius) * 0.85

	var sectors: Array[Array] = []
	for _i in range(num_players):
		sectors.append([])

	for pos: Vector2i in cells:
		if not _passable_or_mild(pos):
			continue
		var d: int = hex_distance(pos.x, pos.y, 0, 0)
		if float(d) < inner_min or float(d) > inner_max:
			continue
		sectors[_sector_of(pos)].append(pos)

	spawns.clear()

	var _score: Callable = func(pos: Vector2i) -> float:
		# Passable neighbors
		var pass_nb := 0
		for nb: Vector2i in hex_neighbors(pos.x, pos.y):
			if cells.has(nb) and _passable_or_mild(nb):
				pass_nb += 1
		# Nearby resource terrain
		var res_nb := 0
		for nb: Vector2i in hex_neighbors(pos.x, pos.y):
			if cells.has(nb):
				var t: int = (cells[nb] as Cell).terrain
				if t == Terrain.FOREST or t == Terrain.HIGHLAND or t == Terrain.PLAIN:
					res_nb += 1
		# Prefer mid-range of the spawn band
		var ideal: float = float(game_radius) * 0.72
		var d_center: float = float(hex_distance(pos.x, pos.y, 0, 0))
		var dist_score: float = max(0.0, 1.0 - abs(d_center - ideal) / (ideal * 0.3))
		return (pass_nb / 6.0) * 0.4 + min(res_nb / 4.0, 1.0) * 0.3 + dist_score * 0.3

	for sector: Array in sectors:
		if sector.is_empty():
			continue
		var best: Vector2i = sector[0]
		var best_score := -1.0
		for pos: Vector2i in sector:
			var s: float = _score.call(pos)
			if s > best_score:
				best_score = s
				best = pos
		(cells[best] as Cell).is_city = true
		spawns.append(best)

# ── Fix: spawn count ──────────────────────────────────────────────────────────

func _fix_spawn_count() -> void:
	if spawns.size() >= num_players:
		return

	var occupied_sectors: Array[int] = []
	for sp: Vector2i in spawns:
		occupied_sectors.append(_sector_of(sp))

	for si in range(num_players):
		if spawns.size() >= num_players:
			break
		if si in occupied_sectors:
			continue
		# Pick deepest passable cell in the missing sector
		var best: Vector2i = Vector2i(0, 0)
		var best_d: int = -1
		for pos: Vector2i in cells:
			if not _passable_or_mild(pos):
				continue
			if _sector_of(pos) != si:
				continue
			var d: int = hex_distance(pos.x, pos.y, 0, 0)
			if d > best_d:
				best_d = d
				best = pos
		if best_d >= 0:
			(cells[best] as Cell).is_city = true
			spawns.append(best)

# ── Fix: spawn radius balance ─────────────────────────────────────────────────

func _fix_spawn_radius() -> void:
	# Tolerance scales with map size
	var tolerance: int = max(2, game_radius / 6)

	for _iter in range(4):
		var dists: Array[int] = []
		for sp: Vector2i in spawns:
			dists.append(hex_distance(sp.x, sp.y, 0, 0))

		if (dists.max() as int) - (dists.min() as int) <= tolerance:
			return

		var avg := 0.0
		for d: int in dists:
			avg += float(d)
		avg /= float(dists.size())

		# Find most deviant spawn
		var worst_idx: int = 0
		var worst_dev: float = 0.0
		for i: int in range(spawns.size()):
			var dev: float = abs(float(dists[i] as int) - avg)
			if dev > worst_dev:
				worst_dev = dev
				worst_idx = i

		var old_sp: Vector2i = spawns[worst_idx]
		var sector: int = _sector_of(old_sp)

		# Find best replacement in same sector closer to avg distance
		var best: Vector2i = old_sp
		var best_dev: float = worst_dev
		for pos: Vector2i in cells:
			if not _passable_or_mild(pos):
				continue
			if _sector_of(pos) != sector:
				continue
			var d: int = hex_distance(pos.x, pos.y, 0, 0)
			if float(d) < float(game_radius) * 0.50:
				continue
			var dev: float = abs(float(d) - avg)
			if dev < best_dev:
				best_dev = dev
				best = pos

		if best != old_sp:
			(cells[old_sp] as Cell).is_city = false
			(cells[best] as Cell).is_city = true
			spawns[worst_idx] = best

# ── Spawn connectivity ────────────────────────────────────────────────────────

func _bfs_spawn_reachable(spawn: Vector2i) -> bool:
	var center := Vector2i(0, 0)
	var visited: Dictionary = {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == center:
			return true
		for nb: Vector2i in hex_neighbors(cur.x, cur.y):
			if cells.has(nb) and not visited.has(nb) and _is_passable(nb):
				visited[nb] = true
				queue.append(nb)
	return false

func _carve_path_to_center(start: Vector2i) -> void:
	var center := Vector2i(0, 0)
	var dist: Dictionary = {start: 0.0}
	var prev: Dictionary = {}
	var heap := _MinHeap.new()
	heap.push(start, 0.0)
	while not heap.is_empty():
		var cost: float = heap.min_priority()
		var pos: Vector2i = heap.pop()
		if cost > dist.get(pos, 1e9):
			continue
		if pos == center:
			break
		for nb: Vector2i in hex_neighbors(pos.x, pos.y):
			if not cells.has(nb):
				continue
			var move_cost: float = 0.0 if _is_passable(nb) else 3.0
			var nc: float = cost + move_cost
			if nc < dist.get(nb, 1e9):
				dist[nb] = nc
				prev[nb] = pos
				heap.push(nb, nc)

	var cur: Vector2i = center
	while prev.has(cur):
		var cell: Cell = cells[cur]
		if cell.terrain in [Terrain.MOUNTAIN, Terrain.VOID]:
			cell.terrain = Terrain.PLAIN
			cell.is_void = false
		cur = prev[cur]

func _fix_spawn_connectivity() -> void:
	for spawn: Vector2i in spawns:
		if not _bfs_spawn_reachable(spawn):
			_carve_path_to_center(spawn)

# ── Resource placement ────────────────────────────────────────────────────────

func place_resources() -> void:
	var local_radius: int = max(3, game_radius / 5)

	var all_pass: Array[Vector2i] = []
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if _passable_or_mild(pos) and not cell.is_grail and not cell.is_city:
			all_pass.append(pos)

	# Common resources: 3 per player near their spawn, in outer ring
	var sectors: Array[Array] = []
	for _i in range(num_players):
		sectors.append([])
	for pos: Vector2i in all_pass:
		sectors[_sector_of(pos)].append(pos)

	for si in range(sectors.size()):
		var sector: Array = sectors[si]
		var outer: Array[Vector2i] = []
		for p: Vector2i in sector:
			if float(hex_distance(p.x, p.y, 0, 0)) > float(game_radius) * 0.4 and not (cells[p] as Cell).is_resource:
				outer.append(p)
		var sp: Vector2i = spawns[si] if si < spawns.size() else Vector2i(0, 0)
		outer.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return hex_distance(a.x, a.y, sp.x, sp.y) < hex_distance(b.x, b.y, sp.x, sp.y))
		for i in range(min(3, outer.size())):
			var cell: Cell = cells[outer[i]]
			cell.is_resource = true
			cell.res_tier = "common"

	# Rare resources: mid-ring, one per player
	var mid: Array[Vector2i] = []
	for p: Vector2i in all_pass:
		if (cells[p] as Cell).is_resource:
			continue
		var d: int = hex_distance(p.x, p.y, 0, 0)
		if float(d) >= float(game_radius) * 0.3 and float(d) <= float(game_radius) * 0.60:
			mid.append(p)
	_shuffle_vec2i(mid)
	for i in range(min(num_players, mid.size())):
		var cell: Cell = cells[mid[i]]
		cell.is_resource = true
		cell.res_tier = "rare"

	# Core resources: inner ring near center, contested during endgame
	var inner: Array[Vector2i] = []
	for p: Vector2i in all_pass:
		if (cells[p] as Cell).is_resource:
			continue
		if float(hex_distance(p.x, p.y, 0, 0)) <= float(game_radius) * 0.28:
			inner.append(p)
	_shuffle_vec2i(inner)
	for i in range(min(num_players, inner.size())):
		var cell: Cell = cells[inner[i]]
		cell.is_resource = true
		cell.res_tier = "core"

	# Reward pools in forest/highland
	var reward: Array[Vector2i] = []
	for pos: Vector2i in cells:
		var cell: Cell = cells[pos]
		if cell.terrain in [Terrain.FOREST, Terrain.HIGHLAND] and not cell.is_resource and not cell.is_city:
			reward.append(pos)
	_shuffle_vec2i(reward)
	var reward_count: int = rng.randi_range(num_players / 2, num_players)
	for i in range(min(reward_count, reward.size())):
		(cells[reward[i]] as Cell).is_reward = true

	# Keys scattered across passable land
	var keys: Array[Vector2i] = []
	for p: Vector2i in all_pass:
		if (cells[p] as Cell).is_resource or (cells[p] as Cell).is_city:
			continue
		if hex_distance(p.x, p.y, 0, 0) >= 2:
			keys.append(p)
	_shuffle_vec2i(keys)
	var key_count: int = max(3, num_players / 2)
	for i in range(min(key_count, keys.size())):
		(cells[keys[i]] as Cell).is_key = true

# ── Fix: resource balance ─────────────────────────────────────────────────────

func _fix_resource_balance() -> void:
	var local_radius: int = max(3, game_radius / 5)

	for _iter in range(5):
		var local: Array[int] = []
		for sp: Vector2i in spawns:
			var cnt: int = 0
			for pos: Vector2i in cells:
				if (cells[pos] as Cell).is_resource and hex_distance(pos.x, pos.y, sp.x, sp.y) <= local_radius:
					cnt += 1
			local.append(cnt)

		if (local.max() as int) - (local.min() as int) <= 2:
			return

		var rich_idx: int = 0
		var poor_idx: int = 0
		for i: int in range(local.size()):
			if (local[i] as int) > (local[rich_idx] as int):
				rich_idx = i
			if (local[i] as int) < (local[poor_idx] as int):
				poor_idx = i

		var rich_sp: Vector2i = spawns[rich_idx]
		var poor_sp: Vector2i = spawns[poor_idx]

		# Move the resource furthest from the rich spawn
		var move_from: Vector2i = Vector2i(-999, -999)
		var max_dist: int = -1
		for pos: Vector2i in cells:
			if not (cells[pos] as Cell).is_resource:
				continue
			var d: int = hex_distance(pos.x, pos.y, rich_sp.x, rich_sp.y)
			if d <= local_radius and d > max_dist:
				max_dist = d
				move_from = pos

		if move_from == Vector2i(-999, -999):
			return

		# Place in the nearest empty slot near the poor spawn
		var move_to: Vector2i = Vector2i(-999, -999)
		var min_dist: int = 999
		for pos: Vector2i in cells:
			var cell: Cell = cells[pos]
			if cell.is_resource or cell.is_city or cell.is_grail or not _passable_or_mild(pos):
				continue
			var d: int = hex_distance(pos.x, pos.y, poor_sp.x, poor_sp.y)
			if d <= local_radius and d < min_dist:
				min_dist = d
				move_to = pos

		if move_to == Vector2i(-999, -999):
			return

		var from_cell: Cell = cells[move_from]
		var to_cell: Cell = cells[move_to]
		to_cell.is_resource = true
		to_cell.res_tier = from_cell.res_tier
		from_cell.is_resource = false
		from_cell.res_tier = ""

# ── Chokepoints ───────────────────────────────────────────────────────────────

func find_chokepoints() -> void:
	var _cost: Callable = func(t: int) -> float:
		match t:
			Terrain.VOID:
				return 999.0
			Terrain.MOUNTAIN:
				return 5.0
			Terrain.FOREST:
				return 2.0
			Terrain.HIGHLAND:
				return 3.0
			_:
				return 1.0

	var usage: Dictionary = {}
	for spawn: Vector2i in spawns:
		var dist: Dictionary = {spawn: 0.0}
		var prev: Dictionary = {}
		var heap := _MinHeap.new()
		heap.push(spawn, 0.0)
		while not heap.is_empty():
			var d: float = heap.min_priority()
			var pos: Vector2i = heap.pop()
			if d > dist.get(pos, 1e9):
				continue
			if pos == Vector2i(0, 0):
				break
			for nb: Vector2i in hex_neighbors(pos.x, pos.y):
				if not cells.has(nb):
					continue
				var nd: float = d + _cost.call((cells[nb] as Cell).terrain)
				if nd < dist.get(nb, 1e9):
					dist[nb] = nd
					prev[nb] = pos
					heap.push(nb, nd)
		var cur: Vector2i = Vector2i(0, 0)
		while prev.has(cur):
			usage[cur] = usage.get(cur, 0) + 1
			cur = prev[cur]

	# On larger maps with more players, more paths converge so raise threshold
	var choke_threshold: int = max(2, num_players / 3)
	for pos: Vector2i in usage:
		if (usage[pos] as int) >= choke_threshold and cells.has(pos):
			(cells[pos] as Cell).is_choke = true

# ── Validation (record only, fixes already applied) ───────────────────────────

func validate() -> void:
	var issues: Array[String] = []

	if spawns.size() < num_players:
		issues.append("spawn_count=%d < %d" % [spawns.size(), num_players])

	var center_dists: Array[int] = []
	for sp: Vector2i in spawns:
		center_dists.append(hex_distance(sp.x, sp.y, 0, 0))
	if center_dists.size() > 0:
		var mx: int = center_dists.max() as int
		var mn: int = center_dists.min() as int
		var tolerance: int = max(2, game_radius / 6)
		if mx - mn > tolerance:
			issues.append("spawn_radius_var=%d (tolerance=%d)" % [mx - mn, tolerance])

	var local_radius: int = max(3, game_radius / 5)
	var local: Array[int] = []
	for sp: Vector2i in spawns:
		var cnt: int = 0
		for pos: Vector2i in cells:
			if (cells[pos] as Cell).is_resource and hex_distance(pos.x, pos.y, sp.x, sp.y) <= local_radius:
				cnt += 1
		local.append(cnt)
	if local.size() > 0 and (local.max() as int) - (local.min() as int) > 2:
		issues.append("resource_imbalance=%s" % str(local))

	stats["fair"] = issues.is_empty()
	stats["issues"] = issues

# ── Helpers ───────────────────────────────────────────────────────────────────

func _shuffle_vec2i(arr: Array[Vector2i]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2i = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

# ── Main generate ─────────────────────────────────────────────────────────────

func generate() -> Dictionary:
	var seed_val: int = base_seed
	rng.seed = seed_val

	make_grid()
	_town_land_shape(seed_val)
	_repair_connectivity()
	_assign_town_terrain(seed_val)

	# Grail at center
	var center := Vector2i(0, 0)
	if cells.has(center):
		var cc: Cell = cells[center]
		cc.is_grail = true
		cc.terrain = Terrain.GRAIL
		cc.is_void = false

	place_spawns()
	_fix_spawn_count()
	_fix_spawn_radius()
	_fix_spawn_connectivity()
	place_resources()
	_fix_resource_balance()
	find_chokepoints()

	var land_count: int = 0
	var void_count: int = 0
	for cell: Cell in cells.values():
		if cell.is_void:
			void_count += 1
		else:
			land_count += 1

	stats = {
		"seed": seed_val,
		"radius": game_radius,
		"players": num_players,
		"land": land_count,
		"void": void_count,
		"total": cells.size(),
		"spawns": spawns,
	}

	validate()
	return cells

# ── Terrain color lookup ──────────────────────────────────────────────────────

static func terrain_color(t: int) -> Color:
	match t:
		Terrain.VOID:
			return Color(0.03, 0.04, 0.14)
		Terrain.PLAIN:
			return Color(0.40, 0.70, 0.15)
		Terrain.FOREST:
			return Color(0.06, 0.28, 0.06)
		Terrain.HIGHLAND:
			return Color(0.70, 0.55, 0.28)
		Terrain.MOUNTAIN:
			return Color(0.58, 0.56, 0.62)
		Terrain.FORTRESS:
			return Color(0.50, 0.22, 0.72)
		Terrain.GRAIL:
			return Color(1.00, 0.84, 0.18)
		Terrain.DESERT:
			return Color(0.88, 0.75, 0.38)
		Terrain.SNOW:
			return Color(0.86, 0.92, 0.98)
	return Color.GRAY

# ── MinHeap ───────────────────────────────────────────────────────────────────

class _MinHeap:
	var _data: Array[Dictionary] = []

	func is_empty() -> bool:
		return _data.is_empty()

	func push(pos: Vector2i, priority: float) -> void:
		_data.append({"pos": pos, "p": priority})
		var i: int = _data.size() - 1
		while i > 0:
			var parent: int = (i - 1) / 2
			if _data[parent]["p"] <= _data[i]["p"]:
				break
			var tmp: Dictionary = _data[parent]
			_data[parent] = _data[i]
			_data[i] = tmp
			i = parent

	func pop() -> Vector2i:
		var result: Vector2i = _data[0]["pos"]
		_data[0] = _data[_data.size() - 1]
		_data.pop_back()
		if _data.size() > 0:
			var i: int = 0
			while true:
				var left: int = 2 * i + 1
				var right: int = 2 * i + 2
				var smallest: int = i
				if left < _data.size() and _data[left]["p"] < _data[smallest]["p"]:
					smallest = left
				if right < _data.size() and _data[right]["p"] < _data[smallest]["p"]:
					smallest = right
				if smallest == i:
					break
				var tmp: Dictionary = _data[i]
				_data[i] = _data[smallest]
				_data[smallest] = tmp
				i = smallest
		return result

	func min_priority() -> float:
		return _data[0]["p"] if _data.size() > 0 else 1e9

# ═════════════════════════════════════════════════════════════════════════════
# 固定地图预设（2026-09-01）：手作地标/河桥/出生点覆盖生成肌理，保证每局一致

func apply_preset(id: String) -> void:
	match id:
		"fuyuki":
			_apply_fuyuki()

## 冬木市（正史布局）：未远川南北纵贯偏西（q∈{-2,-1}），三桥咽喉连接两岸；
## 西岸=深山旧宅区（柳洞寺/远坂宅/卫宫宅），东岸=新都高层+北部港区，
## 教会位于东岸南部山丘，大圣杯台座居东岸近河处。
func _apply_fuyuki() -> void:
	# 1) 清除生成期特殊标记（森林/高地/街区肌理保留，保证固定 seed 下地形一致）
	for pos: Vector2i in cells:
		var c: Cell = cells[pos]
		c.is_leyline = false
		c.is_landmark = false
		c.landmark_name = ""
		c.is_church = false
		c.is_bridge = false
		c.is_road = false
	# 2) 挖未远川（南北纵贯，偏西两列）
	for pos: Vector2i in cells:
		if pos.x == -2 or pos.x == -1:
			var c: Cell = cells[pos]
			c.terrain = Terrain.VOID
			c.is_void = true
	# 3) 三桥（横跨河带，北/中/南）
	for bp: Vector2i in [
		Vector2i(-2, -4), Vector2i(-1, -4),
		Vector2i(-2, 1), Vector2i(-1, 1),
		Vector2i(-2, 6), Vector2i(-1, 6),
	]:
		_force_cell(bp, Terrain.PLAIN, true)
		(cells[bp] as Cell).is_bridge = true
	# 4) 大圣杯台座（东岸近河）
	_force_cell(Vector2i(0, 0), Terrain.GRAIL, true)
	# 5) 冬木教会（东岸南部山丘，正史位）
	_force_cell(Vector2i(3, 2), Terrain.HIGHLAND, true)
	(cells[Vector2i(3, 2)] as Cell).is_church = true
	church_pos = Vector2i(3, 2)
	# 6) 阵地地标 ×4：柳洞寺（西岸深山·最强龙脉）/卫宫宅（西北住宅街）/远坂宅（西南）/站前（东岸新都）
	_place_landmark(Vector2i(-8, 2), "柳洞寺", true)
	_place_landmark(Vector2i(-7, -2), "卫宫宅", false)
	_place_landmark(Vector2i(-6, 5), "远坂宅", false)
	_place_landmark(Vector2i(6, -2), "站前", false)
	# 7) 龙脉 ×3（含柳洞寺）：河北岸公园 + 东岸北
	_place_leyline(Vector2i(1, -6))
	_place_leyline(Vector2i(4, -4))
	# 8) 高地：教会山 + 台座东西狙击位
	for hp: Vector2i in [Vector2i(4, 2), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-8, 3)]:
		_force_cell(hp, Terrain.HIGHLAND, true)
	# 9) 树丛（西岸深山/郊外 + 东岸零星）
	for fp: Vector2i in [
		Vector2i(-7, 1), Vector2i(-8, 0), Vector2i(-6, -6), Vector2i(-7, -5),
		Vector2i(-6, 7), Vector2i(-5, 8), Vector2i(6, 3), Vector2i(7, 2),
	]:
		_force_cell(fp, Terrain.FOREST, true)
	# 10) 街区建筑：西岸旧宅零星 + 东岸新都群 + 北部港区
	for mp: Vector2i in [
		Vector2i(-5, -4), Vector2i(-6, -3),
		Vector2i(3, -5), Vector2i(4, -5), Vector2i(3, -4), Vector2i(5, -4),
		Vector2i(4, -3), Vector2i(5, -2),
		Vector2i(2, -7), Vector2i(3, -7),
	]:
		_force_cell(mp, Terrain.MOUNTAIN, true)
	# 11) 出生点（8 位：西岸 4 / 东岸 4）
	spawns.clear()
	for sp: Vector2i in [
		Vector2i(-8, -4), Vector2i(-9, 3), Vector2i(-7, 6), Vector2i(-4, -7),
		Vector2i(3, -8), Vector2i(8, -4), Vector2i(8, 1), Vector2i(2, 7),
	]:
		_force_cell(sp, Terrain.PLAIN, true)
		spawns.append(sp)
	_fix_spawn_count()

func _force_cell(pos: Vector2i, terrain: int, passable: bool) -> void:
	if not cells.has(pos):
		cells[pos] = Cell.new(pos.x, pos.y)
	var c: Cell = cells[pos]
	c.terrain = terrain
	c.is_void = (terrain == Terrain.VOID)
	if passable and (terrain == Terrain.MOUNTAIN):
		c.is_void = false

func _place_landmark(pos: Vector2i, lname: String, leyline: bool) -> void:
	_force_cell(pos, Terrain.HIGHLAND, true)
	var c: Cell = cells[pos]
	c.is_landmark = true
	c.landmark_name = lname
	if leyline:
		c.is_leyline = true

func _place_leyline(pos: Vector2i) -> void:
	_force_cell(pos, Terrain.PLAIN, true)
	(cells[pos] as Cell).is_leyline = true
