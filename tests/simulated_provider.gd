extends MultiplayerProvider

var rooms: Dictionary = {}
var inbox: Array = []
var sent: Array = []
var drop_messages: bool = false
var creation_attempts: int = 0
var collisions_remaining: int = 0

func connect_service() -> void:
	connected.emit.call_deferred()

func create_room(code: String) -> void:
	creation_attempts += 1
	if rooms.has(code) or collisions_remaining > 0:
		collisions_remaining -= 1
		room_creation_failed.emit.call_deferred(true, "Room code already exists.")
		return
	rooms[code] = {"creator": self, "members": [], "open": true}
	room_created.emit.call_deferred(code)

func join_room(code: String) -> void:
	if not rooms.has(code) or not rooms[code].open or rooms[code].members.size() == 2:
		interrupted.emit.call_deferred("The room is unavailable.")
		return
	room_code = code
	rooms[code].members.append(self)
	for provider in rooms[code].members:
		provider.members.clear()
		for member in rooms[code].members:
			provider.members.append(member.local_id)
		provider.host_id = rooms[code].members[0].local_id
	room_joined.emit.call_deferred(code)
	for provider in rooms[code].members:
		provider.members_changed.emit.call_deferred()

func close_admission() -> void:
	rooms[room_code].open = false

func send_message(recipient_id: int, data: PackedByteArray) -> bool:
	if not rooms.has(room_code):
		return false
	for provider in rooms[room_code].members:
		if provider.local_id == recipient_id:
			sent.append(data.duplicate())
			if not drop_messages:
				provider.inbox.append({"sender": local_id, "data": data.duplicate()})
			return true
	return false

func close() -> void:
	inbox.clear()
	if rooms.has(room_code):
		var remaining: Array = rooms[room_code].members
		remaining.erase(self)
		for provider in remaining:
			provider.members.erase(local_id)
			provider.host_id = remaining[0].local_id
			provider.members_changed.emit.call_deferred()
		if remaining.is_empty():
			rooms.erase(room_code)
	members.clear()
	room_code = ""
