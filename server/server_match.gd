class_name ServerMatch
extends Node
## One match between two remote players. Owns the complete state and sends each player
## only their own view.

## Emitted once. `winner` is a seat, or -1 when the match was cancelled.
signal finished(winner: int)

const RESPONSE_TIMEOUT: float = 15.0
const OPENING_DURATION: float = 2.5

class Seat:
	var peer_id: int
	var projection := MatchProtocol.new()
	var acknowledged: bool = false
	var last_request: int = 0

var match_id: String
## Connection IDs by seat.
var peers: Array = []
var revision: int = 0

var _send: Callable
var _turn_manager: TurnManager
var _seats: Array[Seat] = []
var _turn_seconds: float = 0.0
var _turn: int = 0
var _elapsed: float = 0.0
var _started: bool = false
var _resent: bool = false
var _over: bool = false


## `send` takes a connection ID and bytes. A turn that lasts `turn_seconds` is ended by
## the server; zero means no limit.
func _init(id: String, peer_ids: Array, send: Callable, rules: RulesEngine, turn_seconds: float) -> void:
	match_id = id
	peers = peer_ids
	_send = send
	_turn_seconds = turn_seconds
	for peer_id in peer_ids:
		var seat := Seat.new()
		seat.peer_id = peer_id
		_seats.append(seat)
	_turn_manager = TurnManager.new(rules)
	add_child(_turn_manager)
	_turn_manager.action_resolved.connect(_on_action_resolved)


func start(definitions: Dictionary, match_seed: int, config: MatchConfig, decks: Array) -> void:
	_turn_manager.rules.start(definitions, match_seed, config, decks[0], decks[1])
	_turn_manager.rules.state.opening = true
	for player in range(2):
		_send_view(player, "start", 0)


func _process(delta: float) -> void:
	if _over:
		return
	_elapsed += delta
	var state := _turn_manager.rules.state
	if not _started:
		if _elapsed < RESPONSE_TIMEOUT:
			return
		if _resent:
			cancel("The opponent did not respond.")
			return
		_elapsed = 0.0
		_resent = true
		for player in range(2):
			if not _seats[player].acknowledged:
				_send_view(player, "start", 0)
	elif state.opening:
		if _elapsed >= OPENING_DURATION:
			state.opening = false
			_on_action_resolved([])
	elif _turn_seconds > 0.0 and _elapsed >= _turn_seconds:
		_elapsed = 0.0
		var legal := _turn_manager.rules.get_legal_actions()
		_turn_manager.submit(state.active_player, {"type": "end"} if legal.has({"type": "end"}) else legal.back())


## Handles a decoded message that carries this match's ID.
func receive(peer_id: int, message: Dictionary) -> void:
	var player := peers.find(peer_id)
	if player == -1 or _over:
		return
	var seat := _seats[player]
	var state := _turn_manager.rules.state
	if message.type == "start" and message.payload.get("ack") == true:
		if message.request_id == 0 and message.revision == 0 and not seat.acknowledged:
			seat.acknowledged = true
			if _seats[1 - player].acknowledged:
				_started = true
				_elapsed = 0.0
				_publish()
		return
	if message.type == "resync_request":
		seat.last_request = maxi(seat.last_request, message.request_id)
		_send_view(player, "update" if _started else "start", message.request_id)
		return
	if message.type not in ["action", "surrender"] or message.request_id == 0:
		return
	if message.request_id <= seat.last_request:
		_send_view(player, "update", message.request_id)
		return
	seat.last_request = message.request_id
	# Conceding does not depend on the current view, so a stale one is no obstacle.
	if message.type == "surrender" and _started:
		_concede(player)
		return
	if not _started or state.opening or message.revision != revision:
		_send_view(player, "reject", message.request_id, "The match changed. The current view has been restored.")
		return
	var view := seat.projection.build_view(_turn_manager.rules, player, revision)
	if not view.actions.has(message.payload.action) or not _turn_manager.submit(player, seat.projection.internal_action(message.payload.action)):
		_send_view(player, "reject", message.request_id, "Invalid action: check the phase, energy, and target.")


## Leaving a match that started loses it.
func leave(peer_id: int) -> void:
	var player := peers.find(peer_id)
	if player == -1 or _over:
		return
	if _started:
		_concede(player)
	else:
		cancel("The opponent disconnected.")


## Ends the match without a result.
func cancel(reason: String) -> void:
	if _over:
		return
	_over = true
	for seat in _seats:
		_send.call(seat.peer_id, MatchProtocol.encode_message("cancelled", match_id, 0, revision, {"reason": reason}))
	finished.emit(-1)


func _concede(player: int) -> void:
	_turn_manager.rules.state.opening = false
	_turn_manager.surrender(player)


func _on_action_resolved(_events: Array) -> void:
	revision += 1
	var state := _turn_manager.rules.state
	if state.turn != _turn:
		_turn = state.turn
		_elapsed = 0.0
	_publish()
	if state.winner != -1 and not _over:
		_over = true
		finished.emit(state.winner)


func _publish() -> void:
	var type := "finished" if _turn_manager.rules.state.winner != -1 else "update"
	for player in range(2):
		_send_view(player, type, _seats[player].last_request)


func _send_view(player: int, type: String, request_id: int, reason: String = "") -> void:
	var seat := _seats[player]
	var payload := {"view": seat.projection.build_view(_turn_manager.rules, player, revision)}
	if type == "reject":
		payload.reason = reason
	var data := MatchProtocol.encode_message(type, match_id, request_id, revision, payload)
	if data.is_empty():
		push_error("A view could not be encoded in match " + match_id)
		cancel("The match could not continue.")
		return
	_send.call(seat.peer_id, data)
