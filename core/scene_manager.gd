## SceneManager（自动加载）— 跨场景数据传递与场景导航
extends Node

## 游戏结果，由 game_ui.gd 写入，game_over.gd 读取
var pending_game_result: Dictionary = {}
## 最近一次游戏配置，支持"再来一局"功能
var last_game_config: Dictionary = {}
## HGW 模式最后一次配置（由角色选择场景写入，battle 场景读取）
var last_hgw_config: Dictionary = {}
## 慈悲尖塔模式最后一次配置（由选人场景写入，battle 场景读取）
var last_tower_config: Dictionary = {}
## 慈悲尖塔累计死亡次数（死亡对话用，神官会记住你死了几次）
var tower_death_count: int = 0
## 仅在本次启动内保留，设置预览和返回主菜单共用。与对局和存档无关。
var cover_pair: Array[String] = []
var _mounted := {}
var _loading := false

func _ready() -> void:
	if DisplayServer.get_name() != "headless" and not OS.has_feature("dedicated_server") and not OS.get_cmdline_user_args().has("--server"):
		get_tree().scene_changed.connect(_reveal_scene)

## 场景已就绪再淡入，计时器、网络同步和点按均不等待过渡结束。
func _reveal_scene() -> void:
	if SettingsManager.reduced_fx: return
	var scene := get_tree().current_scene
	if scene and scene.has_node("BootTicket"): return
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var veil := ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://ui/scene_veil.gdshader")
	veil.material = sky
	var tween := layer.create_tween().set_ignore_time_scale(true)
	tween.tween_method(func(value): sky.set_shader_parameter("progress",value),0.0,1.0,.24)
	tween.tween_callback(layer.queue_free)

## 切换场景到指定文件路径
func go_to(path: String) -> void:
	if OS.has_feature("web") and OS.has_feature("web_packs"):
		if _loading:
			return
		var tower := path.begins_with("res://scenes/tower/")
		if tower or path in ["res://scenes/character_select.tscn", "res://scenes/net/room.tscn"]:
			_loading = true
			var loader = JavaScriptBridge.get_interface("window").ajoke
			for pack in (["battle", "tower"] if tower else ["battle"]):
				if _mounted.has(pack):
					continue
				loader.loadPack(pack)
				while loader.busy:
					await get_tree().process_frame
				if not loader.ok or not ProjectSettings.load_resource_pack("/tmp/" + pack + ".zip"):
					loader.failed()
					_loading = false
					return
				_mounted[pack] = true
			loader.finish()
			_loading = false
	get_tree().change_scene_to_file(path)
