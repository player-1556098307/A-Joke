## 无头服务器入口 — 仅在 --headless 模式下使用
## RoomManager 已注册为 autoload，由引擎自动创建并管理所有房间
extends Node

const PORT      := NetworkProtocol.PORT
const MAX_PEERS := 64

func _ready() -> void:
	if not OS.has_feature("dedicated_server") and not DisplayServer.get_name() == "headless":
		return
	if OS.get_cmdline_user_args().has("--browser"):
		add_child(load("res://server/browser_service.gd").new())
		return
	if OS.get_cmdline_user_args().has("--web-bridge"):
		add_child(load("res://server/web_bridge.gd").new())
		return
	print("[Server] 启动，监听端口 %d" % PORT)
	var peer = ENetMultiplayerPeer.new()
	if OS.get_cmdline_user_args().has("--loopback"):
		peer.set_bind_ip("127.0.0.1")
	var err = peer.create_server(PORT, MAX_PEERS)
	if err != OK:
		push_error("[Server] 端口绑定失败: %d" % err)
		get_tree().quit(1)
		return
	# 房间消息只经服务器路由，无需在全部客户端之间互相广播连接状态。
	multiplayer.server_relay = false
	multiplayer.multiplayer_peer = peer
	RoomManager.start_server()
	print("[Server] 就绪，等待连接...")
