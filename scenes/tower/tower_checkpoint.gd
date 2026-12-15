## 单人尖塔仅在楼层入口和祝福选择时存档。文件只含注册表 ID 和统计数值。
class_name TowerCheckpoint
extends RefCounted

const VERSION := 1
var path := "user://tower_2.run"
var deaths := 0

func _store(data: Dictionary) -> Error:
	var temp := ProjectSettings.globalize_path(path + ".tmp")
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	data["version"] = VERSION
	data["deaths"] = deaths
	file.store_var(data,false)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temp,ProjectSettings.globalize_path(path))

func finish(count: int) -> Error:
	deaths = count
	return _store({})

func save_run(config: Dictionary, floor_num: int, run_seed: int, stats: Dictionary, reward_index := -1) -> Error:
	var people := []
	var buffs: Array = config.get("tower_buffs_per_player",[])
	for i in config.players.size():
		var p: Dictionary = config.players[i]
		var id := CharacterRegistry.id_for(p.character)
		if id.is_empty():
			return ERR_INVALID_DATA
		var ids := []
		if i < buffs.size():
			for b in buffs[i]:
				if b.has("id") and not b.get("_consumed",false):
					ids.append(b.id)
		people.append({"id":id,"human":p.is_human,"buffs":ids})
	return _store({"floor":floor_num,"seed":run_seed,"stats":stats,"people":people,"reward":reward_index})

func load_run() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() < 8 or file.get_length() > 262144:
		return {}
	var data = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	deaths = data.get("deaths",0) if data.get("deaths") is int else 0
	if not data.get("floor") is int or data.floor < 1 or data.floor > TowerManager.MAX_FLOORS:
		return {}
	if not data.get("people") is Array or data.people.size() not in [1,2,3] or not data.get("seed") is int:
		return {}
	if not data.get("reward") is int or data.reward < -1 or data.reward >= data.people.size() or not data.get("stats") is Dictionary:
		return {}
	var rewards := {}
	for b in TowerRewardUI.REWARD_POOL:
		rewards[b.id] = b
	var players := []
	var buffs := []
	var humans := 0
	for entry in data.people:
		if not entry is Dictionary or not entry.get("id") is String or not entry.get("human") is bool or not entry.get("buffs") is Array:
			return {}
		var character := CharacterRegistry.get_character(entry.id)
		if not character:
			return {}
		players.append({"character":character,"is_human":entry.human})
		humans += int(entry.human)
		var own := []
		for id in entry.buffs:
			if not rewards.has(id):
				return {}
			own.append(rewards[id].duplicate(true))
		buffs.append(own)
	if humans != 1:
		return {}
	for item in data.stats.values():
		if not item is Dictionary or not item.get("char_name") is String or not item.get("is_human") is bool:
			return {}
		for field in ["damage_dealt","damage_taken","damage_blocked","healing","win_count"]:
			if typeof(item.get(field)) not in [TYPE_INT,TYPE_FLOAT]:
				return {}
	return {"players":players,"checkpoint":true,"tower_buffs_per_player":buffs,
		"floor":data.floor,"run_seed":data.seed,"stats":data.stats,"reward":data.reward}
