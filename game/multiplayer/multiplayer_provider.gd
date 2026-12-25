class_name MultiplayerProvider
extends Node

signal connected()
signal room_created(code: String)
signal room_creation_failed(collision: bool, reason: String)
signal room_joined(code: String)
signal members_changed()
signal message_received(sender_id: int, data: PackedByteArray)
signal interrupted(reason: String)

var local_id: int = -1
var host_id: int = -1
var members: Array[int] = []
var room_code: String = ""

## Connects only when online mode is explicitly entered. Implement in the adapter.
func connect_service() -> void:
	pass

## Creates a private two-player room; creation must not imply admission.
func create_room(_code: String) -> void:
	pass

## Joins the named room, including immediately after creator confirmation.
func join_room(_code: String) -> void:
	pass

## Stops admitting participants before the host initializes a match.
func close_admission() -> void:
	pass

## Sends reliable targeted bytes. Receivers must get the service-verified sender ID.
func send_message(_recipient_id: int, _data: PackedByteArray) -> bool:
	return false

## Idempotently leaves the room and releases service resources without freeing this node.
## No host migration is supported.
func close() -> void:
	pass
