extends MultiplayerProvider
## WebSocket connection to the match server. Counterpart of server/websocket_transport.gd.

const SERVER_ID: int = 1
const HANDSHAKE_SECONDS: float = 10.0

## Empty reads the address from server.cfg.
var url: String = ""

var _peer: WebSocketMultiplayerPeer
var _connected: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	close()


func connect_service() -> void:
	close()
	var address := url
	if address == "":
		var file := ConfigFile.new()
		file.load((get_script() as Script).resource_path.get_base_dir().path_join("server.cfg"))
		address = str(file.get_value("server", "url", ""))
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = HANDSHAKE_SECONDS
	peer.inbound_buffer_size = MatchProtocol.MAX_MESSAGE_BYTES * 2
	peer.outbound_buffer_size = MatchProtocol.MAX_REQUEST_BYTES * 2
	if address == "" or peer.create_client(address) != OK:
		interrupted.emit.call_deferred("The match server address is not valid. Check the online configuration.")
		return
	_peer = peer


func send_message(data: PackedByteArray) -> bool:
	if not _connected or data.is_empty() or data.size() > MatchProtocol.MAX_REQUEST_BYTES:
		return false
	_peer.set_target_peer(SERVER_ID)
	return _peer.put_packet(data) == OK


func close() -> void:
	_connected = false
	if _peer != null:
		_peer.close()
		_peer = null


func _process(_delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	# Every signal below may close this provider, so check before each step.
	while _peer != null and _peer.get_available_packet_count() > 0:
		var sender := _peer.get_packet_peer()
		var data := _peer.get_packet()
		if sender == SERVER_ID:
			message_received.emit(data)
	if _peer == null:
		return
	var status := _peer.get_connection_status()
	if status == MultiplayerPeer.CONNECTION_CONNECTED and not _connected:
		_connected = true
		connected.emit()
	elif status == MultiplayerPeer.CONNECTION_DISCONNECTED:
		var reason := "The connection to the match server was lost." if _connected else "Could not reach the match server."
		close()
		interrupted.emit(reason)
