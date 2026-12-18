## Nginx 终止 TLS。每个 WebSocket 对应一条到本机游戏服的 ENet 连接。
extends Node

const MAX_CLIENTS := 64
const HANDSHAKE_MS := 8000
var listener := TCPServer.new()
var clients: Array[Link] = []

class Link:
	var ws := WebSocketPeer.new()
	var enet := ENetMultiplayerPeer.new()
	var deadline := Time.get_ticks_msec() + HANDSHAKE_MS
	var ready := false

	func relay() -> bool:
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
			return Time.get_ticks_msec() < deadline
		if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return false
		if not ready and enet.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			if enet.create_client("127.0.0.1", NetworkProtocol.PORT) != OK:
				return false
		enet.poll()
		if enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			return Time.get_ticks_msec() < deadline
		if enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
			return false
		if not ready:
			# Godot WebSocketMultiplayerPeer 首包为 32 位 peer ID，沿用 ENet 的座位身份。
			var identity := PackedByteArray()
			identity.resize(4)
			identity.encode_s32(0, enet.get_unique_id())
			if ws.put_packet(identity) != OK:
				return false
			enet.set_target_peer(1)
			ready = true
		while ws.get_available_packet_count() > 0:
			if enet.put_packet(ws.get_packet()) != OK:
				return false
		while enet.get_available_packet_count() > 0:
			if ws.put_packet(enet.get_packet()) != OK:
				return false
		return true

func _ready() -> void:
	if listener.listen(17778, "127.0.0.1") != OK:
		get_tree().quit(1)

func _process(_delta: float) -> void:
	if listener.is_connection_available():
		var tcp := listener.take_connection()
		var link := Link.new()
		link.ws.heartbeat_interval = 20.0
		if clients.size() < MAX_CLIENTS and link.ws.accept_stream(tcp) == OK:
			clients.append(link)
		else:
			tcp.disconnect_from_host()
	for i in range(clients.size() - 1, -1, -1):
		var link := clients[i]
		if not link.relay():
			link.ws.close()
			link.enet.close()
			clients.remove_at(i)
