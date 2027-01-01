class_name MatchSession
extends Node

signal view_updated()
signal action_rejected(reason: String)
signal match_finished(winner: int)
signal match_interrupted(reason: String)

enum Role { OFFLINE_AI, ONLINE_HOST, ONLINE_CLIENT }

const RESPONSE_TIMEOUT: float = 15.0
const OPENING_DURATION: float = 2.5

## Returns a new RulesEngine; required before starting a match as an authority.
var create_rules: Callable
## Identifies the rules to other players, who must have the same ones.
var rules_id: String = ""

var role: Role = Role.OFFLINE_AI

var local_player: int = 0
var view: Dictionary = {}
var computer_delay: float = 0.6
var revision: int = 0
var input_enabled: bool:
	get:
		return _active and _started and _pending_request == 0 and not view.is_empty() and not view.opening and view.winner == -1
var available_actions: Array:
	get:
		return view.actions if input_enabled else []

var _turn_manager: TurnManager
var _opponent: Opponent
var _projection: MatchProtocol
var _ai_timer: Timer
var _active: bool = false
var _started: bool = false
var _finished_emitted: bool = false
var _provider: MultiplayerProvider
var _remote_projection: MatchProtocol
var _remote_id: int = -1
var _host_id: int = -1
var _match_id: String = ""
var _catalog: Dictionary = {}
var _settings: Dictionary = {}
var _next_request: int = 0
var _last_request: int = 0
var _pending_request: int = 0
var _elapsed: float = 0.0
var _resync_sent: bool = false
var _opening_elapsed: float = 0.0

## Starts a local match without constructing or initializing a network provider.
func start_offline(definitions: Dictionary, match_seed: int, config: MatchConfig, deck: Dictionary, enemy: Opponent, player_id: int = 0) -> bool:
	close()
	var error := enemy.validation_error(definitions, config.starting_hand)
	if error != "":
		action_rejected.emit(error)
		return false
	role = Role.OFFLINE_AI
	process_mode = Node.PROCESS_MODE_PAUSABLE
	local_player = player_id
	revision = 0
	_projection = MatchProtocol.new()
	_turn_manager = TurnManager.new(create_rules.call())
	add_child(_turn_manager)
	_turn_manager.action_resolved.connect(_on_action_resolved)
	_turn_manager.rules.start(definitions, match_seed, config, deck if local_player == 0 else enemy.deck, deck if local_player == 1 else enemy.deck)
	_turn_manager.rules.state.opening = true
	_opponent = enemy
	_ai_timer = Timer.new()
	_ai_timer.one_shot = true
	_ai_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_ai_timer)
	_ai_timer.timeout.connect(_on_ai_timeout)
	_active = true
	_started = true
	_publish()
	_schedule_ai()
	return true

## Starts the authoritative online match after the lobby validates both decks.
func start_host(provider: MultiplayerProvider, definitions: Dictionary, match_seed: int, config: MatchConfig, decks: Array, match_id: String) -> void:
	_start_online(provider, Role.ONLINE_HOST, definitions, config, match_id)
	_turn_manager = TurnManager.new(create_rules.call())
	add_child(_turn_manager)
	_turn_manager.action_resolved.connect(_on_action_resolved)
	_turn_manager.rules.start(definitions, match_seed, config, decks[0], decks[1])
	_turn_manager.rules.state.opening = true
	_projection = MatchProtocol.new()
	_remote_projection = MatchProtocol.new()
	_refresh_view()
	view_updated.emit()
	_send_snapshot("start", 0)

## Starts a client with no rules, complete state, random seed or AI instance.
func start_client(provider: MultiplayerProvider, definitions: Dictionary, config: MatchConfig, match_id: String) -> void:
	_start_online(provider, Role.ONLINE_CLIENT, definitions, config, match_id)

func _start_online(provider: MultiplayerProvider, next_role: Role, definitions: Dictionary, config: MatchConfig, match_id: String) -> void:
	close()
	role = next_role
	process_mode = Node.PROCESS_MODE_ALWAYS
	_provider = provider
	_catalog = definitions
	_settings = MatchProtocol.configuration(config)
	_match_id = match_id
	_host_id = provider.host_id
	local_player = 0 if role == Role.ONLINE_HOST else 1
	for member in provider.members:
		if member != provider.local_id:
			_remote_id = member
	_provider.message_received.connect(_receive_message)
	_provider.interrupted.connect(_interrupt)
	_provider.members_changed.connect(_check_members)
	_active = true

func _process(delta: float) -> void:
	if _active and _started and role != Role.ONLINE_CLIENT and view.opening:
		_opening_elapsed += delta
		if _opening_elapsed >= OPENING_DURATION:
			_turn_manager.rules.state.opening = false
			_on_action_resolved([])
	if not _active or role == Role.OFFLINE_AI or (_started and _pending_request == 0):
		return
	_elapsed += delta
	if _elapsed < RESPONSE_TIMEOUT:
		return
	if _resync_sent:
		_interrupt("The opponent did not respond after resynchronization.")
		return
	_elapsed = 0.0
	_resync_sent = true
	if role == Role.ONLINE_CLIENT:
		_send("resync_request", _pending_request, {})
	else:
		_send_snapshot("start", 0)

## Accepts only actions in the local view, translating opaque tokens at the boundary.
func submit_action(action: Dictionary) -> bool:
	if not input_enabled or (role == Role.OFFLINE_AI and get_tree().paused) or not available_actions.has(action):
		action_rejected.emit("Invalid action: check the phase, energy, and target.")
		return false
	if role == Role.ONLINE_CLIENT:
		return _request("action", {"action": action})
	return _apply_action(local_player, _projection.internal_action(action))

## Concedes through the same authority used for ordinary actions.
func surrender() -> void:
	if input_enabled:
		if role == Role.ONLINE_CLIENT:
			_request("surrender", {})
		else:
			_apply_action(local_player, {}, true)

## Cancels pending AI work before releasing the match and its observations.
func close() -> void:
	_active = false
	_started = false
	_finished_emitted = false
	_pending_request = 0
	_next_request = 0
	_last_request = 0
	_elapsed = 0.0
	_resync_sent = false
	_opening_elapsed = 0.0
	revision = 0
	if _provider != null:
		_provider.message_received.disconnect(_receive_message)
		_provider.interrupted.disconnect(_interrupt)
		_provider.members_changed.disconnect(_check_members)
		_provider.close()
		_provider = null
	_remote_id = -1
	_host_id = -1
	_match_id = ""
	_catalog = {}
	_settings = {}
	if _ai_timer != null:
		_ai_timer.stop()
		_ai_timer.queue_free()
		_ai_timer = null
	if _turn_manager != null:
		_turn_manager.action_resolved.disconnect(_on_action_resolved)
		_turn_manager.queue_free()
		_turn_manager = null
	_opponent = null
	_projection = null
	_remote_projection = null
	view = {}

func _apply_action(player_id: int, action: Dictionary, concession: bool = false) -> bool:
	if not _active or _turn_manager.rules.state.opening or _turn_manager.rules.state.winner != -1:
		return false
	if concession:
		_turn_manager.surrender(player_id)
		return true
	return _turn_manager.submit(player_id, action)

func _on_action_resolved(_events: Array) -> void:
	revision += 1
	_publish()
	_schedule_ai()

func _refresh_view() -> void:
	view = _projection.build_view(_turn_manager.rules, local_player, revision)

func _publish() -> void:
	_refresh_view()
	_notify_view()
	if role == Role.ONLINE_HOST:
		_send_snapshot("finished" if view.winner != -1 else "update", _last_request)

func _notify_view() -> void:
	view_updated.emit()
	if view.winner != -1 and not _finished_emitted:
		_finished_emitted = true
		if _ai_timer != null:
			_ai_timer.stop()
		match_finished.emit(view.winner)

func _schedule_ai() -> void:
	if role == Role.OFFLINE_AI and _active and not view.opening and view.winner == -1 and view.active_player != local_player and _ai_timer.is_stopped():
		_ai_timer.start(maxf(0.001, computer_delay))

func _on_ai_timeout() -> void:
	if not _active or view.winner != -1 or view.active_player == local_player:
		return
	var rules := _turn_manager.rules
	var player_id := 1 - local_player
	var legal := rules.get_legal_actions()
	var action := _opponent.choose_action(rules.get_observation(player_id), legal)
	if not legal.has(action):
		# Never let a faulty AI module freeze the match.
		push_warning("%s chose an illegal action: %s" % [_opponent.display_name, action])
		action = {"type": "end"} if legal.has({"type": "end"}) else legal.back()
	_apply_action(player_id, action)

func _request(type: String, payload: Dictionary) -> bool:
	_next_request += 1
	_pending_request = _next_request
	_elapsed = 0.0
	_resync_sent = false
	view_updated.emit()
	return _send(type, _pending_request, payload)

func _send(type: String, request_id: int, payload: Dictionary) -> bool:
	var data := MatchProtocol.encode_message(type, _match_id, request_id, revision, payload)
	if data.is_empty() or not _provider.send_message(_remote_id, data):
		_interrupt("The match connection could not deliver a message.")
		return false
	return true

func _send_snapshot(type: String, request_id: int, reason: String = "") -> void:
	var payload := {"view": _remote_projection.build_view(_turn_manager.rules, 1, revision)}
	if type == "reject":
		payload.reason = reason
	_send(type, request_id, payload)

func _receive_message(sender_id: int, data: PackedByteArray) -> void:
	if not _active or sender_id != _remote_id or not _provider.members.has(sender_id):
		return
	var message := MatchProtocol.decode_message(data)
	if message.is_empty() or message.match_id != _match_id:
		return
	if role == Role.ONLINE_HOST:
		_receive_request(message)
	else:
		_receive_snapshot(message)

func _receive_request(message: Dictionary) -> void:
	if message.type == "start" and message.payload.get("ack") == true:
		if message.request_id == 0 and message.revision == 0 and not _started:
			_started = true
			_elapsed = 0.0
			_resync_sent = false
			_publish()
		return
	if message.type == "resync_request":
		_last_request = maxi(_last_request, message.request_id)
		_send_snapshot(("finished" if view.winner != -1 else "update") if _started else "start", message.request_id)
		return
	if message.type not in ["action", "surrender"] or message.request_id == 0:
		return
	if message.request_id <= _last_request:
		_send_snapshot("finished" if view.winner != -1 else "update", message.request_id)
		return
	_last_request = message.request_id
	if not _started or view.opening or message.revision != revision or view.winner != -1:
		_send_snapshot("reject", message.request_id, "The match changed. The current view has been restored.")
		return
	if message.type == "surrender":
		_apply_action(1, {}, true)
		return
	var remote_view := _remote_projection.build_view(_turn_manager.rules, 1, revision)
	if not remote_view.actions.has(message.payload.action):
		_send_snapshot("reject", message.request_id, "Invalid action: check the phase, energy, and target.")
		return
	_apply_action(1, _remote_projection.internal_action(message.payload.action))

func _receive_snapshot(message: Dictionary) -> void:
	if message.type not in ["start", "update", "reject", "finished"] or not message.payload.has("view"):
		return
	var snapshot: Dictionary = message.payload.view
	if view.is_empty() and message.type != "start":
		return
	if snapshot.local_player != 1 or snapshot.revision != message.revision or snapshot.revision < revision or snapshot.settings != _settings or message.request_id > _next_request:
		return
	if (message.type == "finished") != (snapshot.winner != -1):
		return
	for card in snapshot.cards.values():
		if not _catalog.has(card.name) or _catalog[card.name].type != card.type:
			_interrupt("The received cards do not match the local catalog.")
			return
	if message.type == "start" and (_started or snapshot.revision != 0):
		return
	view = snapshot
	revision = snapshot.revision
	if message.type == "start":
		_send("start", 0, {"ack": true})
	else:
		_started = true
		if message.request_id == _pending_request or snapshot.winner != -1:
			_pending_request = 0
		if _pending_request == 0:
			_elapsed = 0.0
			_resync_sent = false
	_notify_view()
	if message.type == "reject":
		action_rejected.emit(message.payload.reason)

func _check_members() -> void:
	if _provider.host_id != _host_id or _provider.members.size() != 2 or not _provider.members.has(_remote_id):
		_interrupt("The opponent disconnected or the room host changed.")

func _interrupt(reason: String) -> void:
	if not _active or _finished_emitted:
		return
	_active = false
	_started = false
	_pending_request = 0
	_provider.close()
	match_interrupted.emit(reason)
