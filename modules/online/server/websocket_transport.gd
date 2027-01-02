extends ServerTransport
## Plain WebSocket listener. Put a proxy that handles TLS in front of a public server.

const HANDSHAKE_SECONDS: float = 5.0
const MAX_QUEUED_PACKETS: int = 256

var _peer: WebSocketMultiplayerPeer
var _max_peers: int = 0
var _connected: Dictionary = {}


func listen(port: int, max_peers: int) -> String:
	_max_peers = max_peers
	_peer = WebSocketMultiplayerPeer.new()
	_peer.handshake_timeout = HANDSHAKE_SECONDS
	_peer.inbound_buffer_size = MatchProtocol.MAX_REQUEST_BYTES * 2
	_peer.outbound_buffer_size = MatchProtocol.MAX_MESSAGE_BYTES * 2
	_peer.max_queued_packets = MAX_QUEUED_PACKETS
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	var error := _peer.create_server(port)
	return "" if error == OK else "Could not listen on port %d: %s." % [port, error_string(error)]


func send(peer_id: int, data: PackedByteArray) -> bool:
	if not _connected.has(peer_id) or data.is_empty():
		return false
	_peer.set_target_peer(peer_id)
	return _peer.put_packet(data) == OK


func disconnect_peer(peer_id: int) -> void:
	if _connected.has(peer_id):
		_peer.disconnect_peer(peer_id)


func close() -> void:
	if _peer != null:
		_peer.close()
	_connected.clear()


func _exit_tree() -> void:
	close()


func _process(_delta: float) -> void:
	if _peer == null or _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_peer.poll()
	while _peer.get_available_packet_count() > 0:
		var sender := _peer.get_packet_peer()
		message_received.emit(sender, _peer.get_packet())


func _on_peer_connected(peer_id: int) -> void:
	_connected[peer_id] = true
	_peer.refuse_new_connections = _connected.size() >= _max_peers
	peer_connected.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if _connected.erase(peer_id):
		_peer.refuse_new_connections = _connected.size() >= _max_peers
		peer_disconnected.emit(peer_id)
