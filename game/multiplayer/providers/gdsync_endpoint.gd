extends Node

signal received(sender_id: int, data: PackedByteArray)

@onready var _sync: Node = get_node("/root/GDSync")

## The only application function exposed to GD-Sync peers.
func receive(data: Variant) -> void:
	if not data is PackedByteArray or data.is_empty() or data.size() > MatchProtocol.MAX_MESSAGE_BYTES:
		return
	received.emit(_sync.get_sender_id(), data)
