extends MultiplayerProvider
## In-memory client side for tests, connected to a simulated_transport.gd.

var transport: ServerTransport
var local_id: int = 0
var inbox: Array = []
var sent: Array = []
var drop_messages: bool = false
var dropped: bool = false

func connect_service() -> void:
	dropped = false
	transport.peers[local_id] = self
	transport.peer_connected.emit(local_id)
	connected.emit()

func is_open() -> bool:
	return transport != null and transport.peers.get(local_id) == self

func send_message(data: PackedByteArray) -> bool:
	if not is_open():
		return false
	sent.append(data)
	if not drop_messages:
		transport.inbox.append({"peer": local_id, "data": data})
	return true

## Stands for a connection closed by the server or by the network.
func lose() -> void:
	close()
	interrupted.emit("The connection to the match server was lost.")

func close() -> void:
	inbox.clear()
	if is_open():
		transport.peers.erase(local_id)
		transport.peer_disconnected.emit(local_id)
