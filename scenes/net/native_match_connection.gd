## 普通局与尖塔使用同一原生客户端挂接顺序。网页在独立的 MultiplayerAPI 下接入。
class_name NativeMatchConnection
extends RefCounted

static func attach(ui: GameUI, config: Dictionary) -> NetworkGameClient:
	var client := NetworkGameClient.for_room(config)
	ui.bind_client(client)
	client.resume_failed.connect(_show_error.bind(ui))
	RoomManager.add_child(client)
	return client

static func detach(client: NetworkGameClient) -> void:
	if is_instance_valid(client):
		client.detach()

static func _show_error(reason: String, ui: GameUI) -> void:
	if not is_instance_valid(ui) or not ui.is_inside_tree():
		return
	var dialog := AcceptDialog.new()
	dialog.title = "无法恢复对局"
	dialog.dialog_text = reason
	ui.add_child(dialog)
	var leave := func():
		NetworkManager.disconnect_from_game()
		SceneManager.last_game_config = {}
		SceneManager.go_to("res://scenes/main_menu.tscn")
	dialog.confirmed.connect(leave)
	dialog.canceled.connect(leave)
	dialog.popup_centered()
