class_name MultiplayerProvider
extends Node
## The client's connection to the match server.

signal connected()
signal message_received(data: PackedByteArray)
## The connection failed or was lost. Not emitted after close().
signal interrupted(reason: String)


## Connects. Called only when the player asks to play online.
func connect_service() -> void:
	pass


## Sends reliable, ordered bytes to the server. Returns whether they were accepted.
func send_message(_data: PackedByteArray) -> bool:
	return false


## Idempotently disconnects and releases resources without freeing this node.
func close() -> void:
	pass
