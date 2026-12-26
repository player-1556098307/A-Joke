## 每局一份，只在揭晓时学习。手势内部按石、剪、布编码为 0、1、2。
extends RefCounted

const HISTORY := 32
const UNIFORM := Vector3.ONE / 3.0

class Habit:
	var history: Array[int] = []
	var normal := UNIFORM
	var pattern := UNIFORM
	# 样本少时，先防对方克制自己最明显的习惯。实战证据会覆盖这项先验。
	var reaction := Vector3(.2,.2,.6)
	var answers: Array[int] = []
	var expected := -1

	func reveal(hand: int, advanced: bool) -> void:
		history.append(hand)
		if history.size() > HISTORY:
			history.pop_front()
		# 近期频率及上次出相同手势之后的转移。
		var n := history.size()
		var counts := Vector3.ONE
		for i in range(maxi(0,n-10),n):
			counts[history[i]] += (1.0 if i >= n-4 else .5)
			if i and history[i-1] == hand:
				counts[history[i]] += 2.0
		normal = counts / (counts.x + counts.y + counts.z)
		if not advanced:
			return
		# 查找最近序列的历史续手，长序列比单步转移更可信。
		var next := normal * 2.0
		for i in range(1,n):
			var length := 0
			while length < mini(6,i) and history[i-1-length] == history[n-1-length]:
				length += 1
			if length:
				next[history[i]] += length * length
		pattern = next / (next.x + next.y + next.z)

	# 单挑中，记录对方是否在反制我方的公开出拳习惯。
	func observe_answer(hand: int, forecast: int) -> void:
		if forecast < 0:
			return
		answers.append(posmod(hand-forecast,3))
		if answers.size() > 12:
			answers.pop_front()
		var counts := Vector3(.5,.5,1.5)
		for answer in answers:
			counts[answer] += 1.0
		reaction = counts / (answers.size()+2.5)

static func _likely(p: Vector3) -> int:
	# 对手若根据我们的历史追求胜率，最可能针对哪一种手势？
	var edge := Vector3(p.x-p.y,p.y-p.z,p.z-p.x)
	return edge.max_axis_index() if edge[edge.max_axis_index()]>.04 else -1

var _habits := {}
var _palms := {}
var _picked := {}
var _advanced: bool

func _init(advanced: bool) -> void:
	_advanced = advanced

func reveal(gestures: Dictionary) -> void:
	_picked.clear()
	var active: Array[int] = []
	for pid: int in gestures:
		var hand := int(gestures[pid])-1
		if hand < 0 or hand > 2:
			continue
		if not _habits.has(pid):
			_habits[pid] = Habit.new()
		var habit: Habit = _habits[pid]
		habit.expected = _likely(habit.normal)
		habit.reveal(hand,_advanced)
		active.append(pid)
	if _advanced and active.size()==2:
		for i in 2:
			var other: Habit = _habits[active[1-i]]
			_habits[active[i]].observe_answer(gestures[active[i]]-1,other.expected)

func choose(pid: int, participants: Array[int]) -> PlayerState.Gesture:
	# 定时提交和玩家提前提交触发的刷新必须返回同一手。
	if _picked.has(pid):
		return _picked[pid]
	var win := Vector3.ONE
	var loss := Vector3.ONE
	for other in participants:
		if other == pid:
			continue
		var habit: Habit = _habits.get(other)
		var p := UNIFORM
		if habit:
			p = habit.pattern if _advanced else habit.normal
			if _advanced and participants.size()==2 and _habits.has(pid):
				var guess := _likely(_habits[pid].normal)
				if guess >= 0:
					var response := habit.reaction
					if response[response.max_axis_index()] >= p[p.max_axis_index()]:
						for g in 3:
							p[g] = response[posmod(g-guess,3)]
		# 多人同行、三种齐出均平局，胜负概率中的全同项相消。
		for g in 3:
			win[g] *= 1.0-p[(g+2)%3]
			loss[g] *= 1.0-p[(g+1)%3]
	var utility := win-loss
	var best := utility.max_axis_index()
	var edge := utility[best]
	var explore := .04 if _advanced else .30
	if edge < .001 or randf() < explore:
		best = randi_range(0,2)
	elif is_equal_approx(edge,utility[(best+1)%3]) and randf()<.5:
		best = (best+1)%3
	elif is_equal_approx(edge,utility[(best+2)%3]) and randf()<.5:
		best = (best+2)%3
	_picked[pid] = best+1
	return _picked[pid]

func reveal_palms(choices: Dictionary) -> void:
	_picked.clear()
	for pid in choices:
		_palms[pid] = .75*_palms.get(pid,0.0) + (1.0 if choices[pid] else -1.0)

func choose_palm(pid: int, participants: Array[int]) -> bool:
	if not _picked.has(pid):
		var bias := 0.0
		for other in participants:
			if other != pid:
				bias += _palms.get(other,0.0)
		# 少数方晋级，保留随机分流，防止所有机器人同时倒向一边。
		var limit := .33 if _advanced else .19
		_picked[pid] = randf() < .5-clampf(bias*.07,-limit,limit)
	return _picked[pid]
