## HGW2Agent — 圣杯大逃杀 agent 基类
## 约定：choose_action 必须返回可由 legal_actions 组合的动作字典；
## 非法动作由 HGW2Game 记 illegal_* 事件并按待机处理，不会崩局。
## 外部进程/LLM agent 经由 HGW2ExternalAgent 桥接，同样落到这个接口。
class_name HGW2Agent
extends RefCounted


func choose_action(_game: HGW2Game, _pid: int) -> Dictionary:
	return {}
