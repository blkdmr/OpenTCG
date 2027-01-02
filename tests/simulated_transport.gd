extends ServerTransport
## In-memory server side for tests. Messages wait in inboxes until deliver() is called.

var peers: Dictionary = {}
var inbox: Array = []
var sent: Array = []
var drop_messages: bool = false

func listen(_port: int, _max_peers: int) -> String:
	return ""

func send(peer_id: int, data: PackedByteArray) -> bool:
	if not peers.has(peer_id) or data.is_empty():
		return false
	sent.append({"peer": peer_id, "data": data})
	if not drop_messages:
		peers[peer_id].inbox.append(data)
	return true

func disconnect_peer(peer_id: int) -> void:
	if peers.has(peer_id):
		peers[peer_id].dropped = true

func close() -> void:
	peers.clear()

## Exchanges every waiting message, including the answers. Returns false if it never ends.
func deliver() -> bool:
	for round in range(50):
		var count := 0
		while not inbox.is_empty():
			count += 1
			var packet: Dictionary = inbox.pop_front()
			if peers.has(packet.peer):
				message_received.emit(packet.peer, packet.data)
		for provider in peers.values():
			while not provider.inbox.is_empty():
				count += 1
				provider.message_received.emit(provider.inbox.pop_front())
			if provider.dropped and provider.is_open():
				provider.lose()
		if count == 0:
			return true
	return false
