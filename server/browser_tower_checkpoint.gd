## 网页单人存档在当前服务进程中只有一个写入者。读档和队伍检查完成后才调用 claim。
class_name BrowserTowerCheckpoint
extends TowerCheckpoint

signal superseded
static var _writers := {}
var key: String

func _init(requested: String) -> void:
	key = requested
	if key.length() != 32 or not key.is_valid_hex_number():
		key = Crypto.new().generate_random_bytes(16).hex_encode()
	path = "user://tower-" + key + ".run"

func claim() -> String:
	var previous: BrowserTowerCheckpoint = _writers.get(key)
	_writers[key] = self
	if previous and previous != self:
		previous.superseded.emit()
	return Crypto.new().generate_random_bytes(16).hex_encode()

func release() -> void:
	if _writers.get(key) == self:
		_writers.erase(key)

func _store(data: Dictionary) -> Error:
	if _writers.get(key) != self:
		return ERR_UNAUTHORIZED
	return super._store(data)
