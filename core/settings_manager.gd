## SettingsManager（自动加载）— 游戏设置持久化管理
## 使用 ConfigFile 存储到 user://settings.cfg，在 _ready 时加载并应用
extends Node

signal animation_speed_changed(rate:float)

## 默认手势超时（秒）
const DEFAULT_GESTURE_TIMEOUT: int = 60
## 默认AI决策速度
const DEFAULT_AI_SPEED: String = "fast"
## 默认动画速度倍率
const DEFAULT_ANIM_SPEED: float = 1.0
## 默认全屏状态
const DEFAULT_FULLSCREEN: bool = false
## 默认音效开关
const DEFAULT_SFX_ENABLED: bool = true

## 手势输入超时时间（秒），0 表示无限制
var gesture_timeout: int = DEFAULT_GESTURE_TIMEOUT
## AI决策速度：fast=0.3s / medium=1.0s / slow=2.0s
var ai_speed: String = DEFAULT_AI_SPEED
var ai_difficulty := "normal"
## 只改变演出，回合时钟保持真实秒数。
var anim_speed: float = DEFAULT_ANIM_SPEED:
	set(value):
		if value==anim_speed:return
		anim_speed=value
		animation_speed_changed.emit(value)
var reduced_fx := false
var menu_theme := 0
const DEFAULT_VOLUMES := {"music":0.60, "effects":0.75, "ambience":0.44, "voice":0.45}
var volumes := DEFAULT_VOLUMES.duplicate()
var short_keeper_voice := false
var sage_voice_ja := false
var server_address := ""
var room_limits := RoomTurns.DEFAULTS.duplicate()
## 是否全屏
var fullscreen: bool = DEFAULT_FULLSCREEN
## 是否启用音效
var sfx_enabled: bool = DEFAULT_SFX_ENABLED

const SAVE_PATH = "user://settings.cfg"

func _ready() -> void:
	load_settings()
	apply_fullscreen()

## 保存当前设置到文件
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gameplay", "gesture_timeout", gesture_timeout)
	cfg.set_value("gameplay", "ai_speed", ai_speed)
	cfg.set_value("gameplay", "ai_difficulty", ai_difficulty)
	cfg.set_value("gameplay", "anim_speed", anim_speed)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("audio", "sfx_enabled", sfx_enabled)
	cfg.set_value("audio", "short_keeper_voice", short_keeper_voice)
	cfg.set_value("audio", "sage_voice_ja", sage_voice_ja)
	cfg.set_value("display","reduced_fx",reduced_fx)
	cfg.set_value("display","menu_theme",menu_theme)
	cfg.set_value("network","server",server_address)
	cfg.set_value("network","limits",room_limits)
	for key in volumes:
		cfg.set_value("audio",key,volumes[key])
	cfg.save(SAVE_PATH)

## 从文件加载设置，文件不存在时使用默认值
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	gesture_timeout = cfg.get_value("gameplay", "gesture_timeout", DEFAULT_GESTURE_TIMEOUT)
	ai_speed        = cfg.get_value("gameplay", "ai_speed",        DEFAULT_AI_SPEED)
	ai_difficulty = "doomsday" if cfg.get_value("gameplay","ai_difficulty","normal") == "doomsday" else "normal"
	anim_speed      = cfg.get_value("gameplay", "anim_speed",      DEFAULT_ANIM_SPEED)
	fullscreen      = cfg.get_value("display",  "fullscreen",      DEFAULT_FULLSCREEN)
	sfx_enabled     = cfg.get_value("audio",    "sfx_enabled",     DEFAULT_SFX_ENABLED)
	short_keeper_voice = cfg.get_value("audio", "short_keeper_voice", false) == true
	sage_voice_ja = cfg.get_value("audio", "sage_voice_ja", false) == true
	reduced_fx      = cfg.get_value("display","reduced_fx",false)
	var theme_id = cfg.get_value("display","menu_theme",0)
	menu_theme = theme_id if theme_id is int and theme_id in range(4) else 0
	server_address  = cfg.get_value("network","server","")
	room_limits = RoomTurns.normalize(cfg.get_value("network","limits",{}))
	for key in volumes:
		volumes[key] = clampf(cfg.get_value("audio",key,DEFAULT_VOLUMES[key]),0.0,1.0)

## 根据设置切换全屏/窗口模式
func apply_fullscreen() -> void:
	if OS.has_feature("mobile") or OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

## 返回AI决策延时（秒）：fast=0.3, medium=1.0, slow=2.0
func get_ai_delay() -> float:
	match ai_speed:
		"fast":   return 0.3
		"medium": return 1.0
		"slow":   return 2.0
	return 0.3
