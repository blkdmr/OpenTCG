@abstract
class_name ServerTransport
extends Node
## Accepts players and exchanges reliable, ordered messages with them.

@warning_ignore("unused_signal")
signal peer_connected(peer_id: int)
@warning_ignore("unused_signal")
signal peer_disconnected(peer_id: int)
## The sender must be established by the transport, never read from the message.
@warning_ignore("unused_signal")
signal message_received(peer_id: int, data: PackedByteArray)


## Starts listening. Returns an error message or "".
@abstract func listen(port: int, max_peers: int) -> String


@abstract func send(peer_id: int, data: PackedByteArray) -> bool


## Delivers what was already sent, then closes the connection. Emits peer_disconnected.
@abstract func disconnect_peer(peer_id: int) -> void


## Stops listening and drops every player.
@abstract func close() -> void
