## Characters — 角色数据表（Autoload）
## 数据统一来自 CharacterRegistry（唯一数据源），本单例仅保留旧 API（LIST / get_by_id）兼容
extends Node

var LIST: Array[Dictionary] = CharacterRegistry.list()

func get_by_id(char_id: String) -> Dictionary:
	for data in LIST:
		if data.get("id") == char_id:
			return data
	return {}
