## HGW2Map — 圣杯大逃杀固定地图：冬木市（方格制，参考 FC 塞尔达式逐格地形 + 冬木市分区图）
## 20 列 × 14 行，西→东为 x:0-19，北→南为 y:0-13。
## 未远川（x=11）南北纵贯，大桥(y6)与南桥(y11)两处渡口；西岸=柳洞寺山地/深山町/郊外，东岸=港区/新都/教会山丘。
## 地形字符：`.`草地 `,`道路 `T`森林（可行） `B`桥（可行） `M`山 `~`水 `H`建筑（后三者阻挡）
class_name HGW2Map

const W := 20
const H := 14

const ROWS := [
	"MMMT.T.....~.....~~~", # y0  西北山地 / 东北海
	"MM....T....~...H....", # y1  柳洞寺(2,1)
	"M..........~.....H..", # y2  港区仓库群(16,2)
	"...........~........", # y3
	".........T.~........", # y4  公园(9,4)
	"...H.H.....~..H.H.H.", # y5  深山町住宅 / 新都高层
	"......,,,,,B,,,,,...", # y6  大桥横贯（圣杯点(11,6)）
	"..H....H,..~........", # y7  学園(5,7) / 新都(16,7)
	"......H.,..~...H.H..", # y8
	"....H...,..~.HH...H.", # y9
	"...T....,..~..T.....", # y10
	"...,,T,T,,,B,,,T,,.M", # y11 南环路（球场(1,11)）
	"..T...T....~......MM", # y12 幽灵洋馆(4,12) / 教会(17,12)
	"...........~....MMMM", # y13
]

## 地标（命名点位，用于战报/灵脉/守护怪语义）
const LANDMARKS := {
	"柳洞寺": [2, 1], "商店街": [4, 4], "公园": [9, 4], "大桥": [11, 6],
	"学園": [5, 7], "港区": [16, 2], "新都": [16, 7], "球场": [1, 11],
	"幽灵洋馆": [4, 12], "教会": [17, 12],
}

const GRAIL_POS := [11, 6]                # 圣杯：未远川大桥正中
const GUARDIAN_SPOTS := [[5, 7], [15, 6]] # 每日守护怪：学園门前 / 新都中央
const SPAWNS := [                         # 7 出生点，环布四方
	[2, 3], [8, 1], [5, 9], [3, 12],      # 西岸：柳洞寺下 / 北郊 / 深山町南 / 洋馆
	[15, 2], [18, 7], [15, 12],           # 东岸：港区 / 新都东 / 教会山
]

const BLOCKING := ["M", "~", "H"]


static func in_bounds(pos: Array) -> bool:
	return pos[0] >= 0 and pos[0] < W and pos[1] >= 0 and pos[1] < H


static func terrain_at(pos: Array) -> String:
	if not in_bounds(pos):
		return "M"
	return ROWS[pos[1]][pos[0]]


static func walkable(pos: Array) -> bool:
	return not BLOCKING.has(terrain_at(pos))


static func manhattan(a: Array, b: Array) -> int:
	return absi(a[0] - b[0]) + absi(a[1] - b[1])


static func neighbors4(pos: Array) -> Array:
	return [[pos[0] + 1, pos[1]], [pos[0] - 1, pos[1]], [pos[0], pos[1] + 1], [pos[0], pos[1] - 1]]


static func dist(a: Array, b: Array) -> int:
	return manhattan(a, b)


## 区域名（快照/战报用）
static func zone_of(pos: Array) -> String:
	var t := terrain_at(pos)
	if t == "~" or t == "B":
		return "未远川"
	if pos[0] <= 10:
		if pos[1] <= 3: return "柳洞寺山地"
		if pos[1] <= 9: return "深山町"
		return "西岸郊外"
	else:
		if pos[1] <= 3: return "港区"
		if pos[1] <= 9: return "新都"
		return "教会山丘"


## 校验：行宽一致、特性点全部落在可行走格（测试 A 组调用）
static func validate() -> String:
	if ROWS.size() != H:
		return "行数 %d != %d" % [ROWS.size(), H]
	for y in ROWS.size():
		if ROWS[y].length() != W:
			return "第 %d 行宽度 %d != %d" % [y, ROWS[y].length(), W]
	for name in LANDMARKS:
		if not walkable(LANDMARKS[name]):
			return "地标 %s 落在阻挡格 %s" % [name, str(LANDMARKS[name])]
	if not walkable(GRAIL_POS):
		return "圣杯点不可行走"
	for s in GUARDIAN_SPOTS + SPAWNS:
		if not walkable(s):
			return "特性点 %s 不可行走" % str(s)
	return ""


## 全图连通性（BFS 从圣杯点出发，所有可行走格应互相可达）
static func connectivity_ok() -> bool:
	var seen := {}
	seen[Vector2i(GRAIL_POS[0], GRAIL_POS[1])] = true
	var queue: Array = [GRAIL_POS]
	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		for n in neighbors4(cur):
			var key := Vector2i(n[0], n[1])
			if in_bounds(n) and walkable(n) and not seen.has(key):
				seen[key] = true
				queue.append(n)
	for y in H:
		for x in W:
			if walkable([x, y]) and not seen.has(Vector2i(x, y)):
				return false
	return true
