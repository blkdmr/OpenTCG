extends Matchmaker
## First come, first served queue, and private rooms opened by a code.

var _queue: Array[int] = []
var _rooms: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func join_queue(peer_id: int) -> void:
	leave(peer_id)
	if _queue.is_empty():
		_queue.append(peer_id)
	else:
		matched.emit(_queue.pop_front(), peer_id)


func create_room(peer_id: int) -> String:
	leave(peer_id)
	var code := ""
	while code == "" or _rooms.has(code):
		code = ""
		for index in range(MatchProtocol.CODE_LENGTH):
			code += MatchProtocol.CODE_ALPHABET[_rng.randi_range(0, MatchProtocol.CODE_ALPHABET.length() - 1)]
	_rooms[code] = peer_id
	return code


func join_room(peer_id: int, code: String) -> String:
	leave(peer_id)
	if not _rooms.has(code):
		return "There is no room with this code. Check it with the player who created it."
	var creator: int = _rooms[code]
	_rooms.erase(code)
	matched.emit(creator, peer_id)
	return ""


func leave(peer_id: int) -> void:
	_queue.erase(peer_id)
	var code = _rooms.find_key(peer_id)
	if code != null:
		_rooms.erase(code)
