## 只接收同机 HTTPS 反向代理的 WebSocket。每个浏览器使用独立的房间连接。
extends Node

const Session = preload("res://server/browser_session.gd")
var listener := TCPServer.new()

func _ready() -> void:
	if listener.listen(17779, "127.0.0.1") != OK:
		get_tree().quit(1)
		return
	print("[Browser] ready")

func _process(_delta: float) -> void:
	if listener.is_connection_available():
		var tcp := listener.take_connection()
		if get_child_count() >= 64:
			tcp.disconnect_from_host()
			return
		var session := Session.new()
		add_child(session)
		session.open(tcp)
