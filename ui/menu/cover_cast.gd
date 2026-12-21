## 每次启动抽两位，不消耗对局随机数。设置、预览和返回主菜单复用同一对。
extends Node2D

const Actor = preload("res://ui/menu/cover_actor.gd")
const POOL := ["emiya","gai","naruto","sasuke","sakura","oberon","minato","herta"]

var _left := Actor.new()
var _right := Actor.new()
var _time := 0.0

static func draw_pair() -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var first := rng.randi_range(0,POOL.size()-1)
	var second := rng.randi_range(0,POOL.size()-2)
	if second>=first: second+=1
	return [POOL[first],POOL[second]]

func _ready() -> void:
	if SceneManager.cover_pair.is_empty():
		SceneManager.cover_pair = draw_pair()
	_left.configure(SceneManager.cover_pair[0])
	_right.configure(SceneManager.cover_pair[1])
	add_child(_left)
	add_child(_right)
	set_process(not SettingsManager.reduced_fx)

func fit(area: Rect2) -> void:
	_left.fit(area,true)
	_right.fit(area,false)

func _process(delta: float) -> void:
	_time += minf(.1,delta)
	_left.pose(_time,true)
	_right.pose(_time,false)
