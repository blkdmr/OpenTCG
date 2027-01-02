class_name GameServer
extends Node
## Admits players, pairs them through the matchmaker and runs their matches.

const LOGIN_TIMEOUT: float = 15.0
const MAX_MESSAGES_PER_SECOND: int = 40

class Player:
	var user_id: String = ""
	var username: String = ""
	var admitted: bool = false
	var verifying: bool = false
	var deck: Dictionary = {}
	var running: ServerMatch
	var age: float = 0.0
	var messages: int = 0

var max_players: int = 200
## Zero disables the limit.
var turn_seconds: float = 120.0
var context := ServerContext.new()

var _transport: ServerTransport
var _matchmaker: Matchmaker
var _library: DeckStore
var _rules: RulesModule
var _definitions: Dictionary
var _config: MatchConfig
var _fingerprint: String
var _players: Dictionary = {}
var _second: float = 0.0
var _crypto := Crypto.new()


## Takes the result of ServerModules.discover() and starts listening. Returns an error
## message or "". The modules become children of this node.
func start(discovered: Dictionary, definitions: Dictionary, config: MatchConfig, port: int) -> String:
	var modules: Dictionary = discovered.modules
	for module in modules.values() + discovered.extras:
		add_child(module)
	if not discovered.errors.is_empty():
		return "Module not loaded. " + "\n".join(PackedStringArray(discovered.errors.values()))
	_rules = modules.rules
	_definitions = definitions
	_config = config
	_fingerprint = MatchProtocol.content_fingerprint(definitions, config, "%s %s" % [_rules.id, _rules.version])
	_library = modules.decks.create_library()
	# An empty path has no saved decks: only the validation is used here.
	_library.save_path = ""
	_library.load_decks(definitions, config.starting_hand)
	_matchmaker = modules.online.create_matchmaker()
	_matchmaker.matched.connect(_start_match)
	context.accounts = modules.get("accounts")
	for module in modules.values() + discovered.extras:
		if module is ServerModule:
			module.setup(context)
	_transport = modules.online.create_transport()
	add_child(_transport)
	_transport.peer_connected.connect(_on_peer_connected)
	_transport.peer_disconnected.connect(_on_peer_disconnected)
	_transport.message_received.connect(_on_message)
	return _transport.listen(port, max_players)


func _process(delta: float) -> void:
	_second += delta
	var new_second := _second >= 1.0
	if new_second:
		_second = 0.0
	for peer_id in _players.keys():
		var player: Player = _players.get(peer_id)
		if player == null:
			continue
		if new_second:
			player.messages = 0
		player.age += delta
		if not player.admitted and player.age >= LOGIN_TIMEOUT:
			_refuse(peer_id, "The login took too long.")


func _on_peer_connected(peer_id: int) -> void:
	_players[peer_id] = Player.new()


func _on_peer_disconnected(peer_id: int) -> void:
	var player: Player = _players.get(peer_id)
	if player == null:
		return
	_players.erase(peer_id)
	_matchmaker.leave(peer_id)
	if player.running != null:
		player.running.leave(peer_id)


func _on_message(peer_id: int, data: PackedByteArray) -> void:
	var player: Player = _players.get(peer_id)
	if player == null:
		return
	player.messages += 1
	if player.messages > MAX_MESSAGES_PER_SECOND or data.size() > MatchProtocol.MAX_REQUEST_BYTES:
		_drop(peer_id)
		return
	var message := MatchProtocol.decode_message(data)
	if message.is_empty():
		if not player.admitted:
			_refuse(peer_id, "The game version does not match the server.")
		return
	if player.running != null:
		if message.match_id == player.running.match_id:
			player.running.receive(peer_id, message)
		return
	if message.match_id != MatchProtocol.LOBBY:
		return
	if message.type == "hello":
		if not player.admitted and not player.verifying:
			_admit(peer_id, player, message.payload)
	elif player.admitted:
		_receive_request(peer_id, player, message)


func _admit(peer_id: int, player: Player, payload: Dictionary) -> void:
	if payload.fingerprint != _fingerprint:
		_refuse(peer_id, "The game version, rules, card catalog or match settings do not match the server.")
		return
	player.verifying = true
	var identity := {"ok": true, "user_id": "guest:%d" % peer_id, "username": "Guest"}
	if context.accounts != null:
		identity = await context.accounts.verify(payload.token)
		if _players.get(peer_id) != player:
			return # Disconnected in the meantime.
	if not identity.ok:
		_refuse(peer_id, identity.error)
		return
	# One connection per account: nobody can play against themselves, and a player whose
	# old connection hangs can come back.
	for other_id in _players.keys():
		if other_id != peer_id and _players[other_id].user_id == identity.user_id:
			_refuse(other_id, "This account connected from another game.")
	player.user_id = identity.user_id
	player.username = identity.username
	player.verifying = false
	player.admitted = true
	_send_lobby(peer_id, "welcome", {"username": player.username})


func _receive_request(peer_id: int, player: Player, message: Dictionary) -> void:
	if message.type not in ["queue", "create_room", "join_room"]:
		return
	_matchmaker.leave(peer_id)
	var error := _library.validation_error(message.payload.cards)
	if error != "":
		_send_lobby(peer_id, "error", {"reason": error})
		return
	player.deck = message.payload.cards
	match message.type:
		"queue":
			_send_lobby(peer_id, "waiting", {"code": ""})
			_matchmaker.join_queue(peer_id)
		"create_room":
			_send_lobby(peer_id, "waiting", {"code": _matchmaker.create_room(peer_id)})
		"join_room":
			error = _matchmaker.join_room(peer_id, message.payload.code)
			if error != "":
				_send_lobby(peer_id, "error", {"reason": error})


func _start_match(first: int, second: int) -> void:
	var peers := [first, second]
	var players := [_players[first], _players[second]]
	var running := ServerMatch.new(_crypto.generate_random_bytes(16).hex_encode(), peers, _transport.send, _rules.create_rules(), turn_seconds)
	running.finished.connect(_on_match_finished.bind(running, players))
	add_child(running)
	for player in players:
		player.running = running
	# The seed decides both decks, so it must not be guessable.
	running.start(_definitions, _crypto.generate_random_bytes(8).decode_s64(0), _config, [players[0].deck, players[1].deck])


func _on_match_finished(winner: int, running: ServerMatch, players: Array) -> void:
	for player in players:
		player.running = null
	running.queue_free()
	if winner != -1:
		context.match_finished.emit(running.match_id, [players[0].user_id, players[1].user_id], winner)


func _send_lobby(peer_id: int, type: String, payload: Dictionary) -> void:
	_transport.send(peer_id, MatchProtocol.encode_message(type, MatchProtocol.LOBBY, 0, 0, payload))


func _refuse(peer_id: int, reason: String) -> void:
	_send_lobby(peer_id, "error", {"reason": reason})
	_drop(peer_id)


func _drop(peer_id: int) -> void:
	_on_peer_disconnected(peer_id)
	_transport.disconnect_peer(peer_id)
