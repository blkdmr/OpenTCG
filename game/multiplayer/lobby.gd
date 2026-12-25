class_name MatchLobby
extends Control

signal match_started()
signal closed()

enum Step { CHOOSE, JOIN, CONNECTING, ROOM, ERROR }

const CODE_ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var ready_players: Array = [false, false]
var can_start: bool:
	get:
		return _provider != null and _provider.local_id == _host_id and _compatible and not _remote_deck.is_empty() and ready_players == [true, true]

var _provider: MultiplayerProvider
var _session: MatchSession
var _library: DeckLibrary
var _config: MatchConfig
var _fingerprint: String
var _local_deck: Dictionary = {}
var _remote_deck: Dictionary = {}
var _remote_id: int = -1
var _host_id: int = -1
var _lobby_id: String = ""
var _compatible: bool = false
var _deck_accepted: bool = false
var _hello_sent: bool = false
var _creating: bool = false
var _join_code: String = ""
var _attempts: int = 0
var _request_id: int = 0
var _last_request: int = 0
var _revision: int = 0
var _rng := RandomNumberGenerator.new()
var _step: Step = Step.CHOOSE

func _ready() -> void:
	_rng.randomize()
	%CreateRoom.pressed.connect(create_room)
	%ChooseJoin.pressed.connect(func() -> void:
		_step = Step.JOIN
		%Status.text = "Enter the eight-character code shared by the host."
		_refresh()
		%CodeInput.grab_focus()
	)
	%CodeInput.text_changed.connect(func(_text: String) -> void: _refresh())
	%CodeInput.text_submitted.connect(func(code: String) -> void:
		if not %JoinRoom.disabled:
			join_room(code)
	)
	%JoinRoom.pressed.connect(func() -> void: join_room(%CodeInput.text))
	%Ready.pressed.connect(toggle_ready)
	%StartMatch.pressed.connect(start_match)
	%DeckChoice.item_selected.connect(select_deck)
	%Back.pressed.connect(leave)

## Shares local decks and the board's existing session without starting the provider.
func setup(provider: MultiplayerProvider, session: MatchSession, library: DeckLibrary, config: MatchConfig) -> void:
	close()
	_provider = provider
	_session = session
	_library = library
	_config = config
	_fingerprint = MatchProtocol.content_fingerprint(library.definitions, config)
	_provider.connected.connect(_on_connected)
	_provider.room_created.connect(_on_created)
	_provider.room_creation_failed.connect(_on_creation_failed)
	_provider.room_joined.connect(_on_joined)
	_provider.members_changed.connect(_on_members_changed)
	_provider.message_received.connect(_receive_message)
	_provider.interrupted.connect(_fail)
	%DeckChoice.clear()
	for deck in library.decks:
		%DeckChoice.add_item(deck.name)
	%DeckChoice.select(library.active_deck)
	%CodeInput.clear()
	%Status.text = "Host a new match or join a friend's room."
	select_deck(library.active_deck)
	show()
	%CreateRoom.grab_focus()

## Creates at most three candidate room codes, joining after confirmation.
func create_room() -> void:
	_creating = true
	_attempts = 0
	_step = Step.CONNECTING
	%Status.text = "Connecting to create your room…"
	_refresh()
	_provider.connect_service()

## Normalizes and validates a private eight-character code before connecting.
func join_room(code: String) -> void:
	_join_code = code.strip_edges().to_upper()
	if _join_code.length() != 8:
		%Status.text = "Enter an eight-character room code."
		return
	for letter in _join_code:
		if not CODE_ALPHABET.contains(letter):
			%Status.text = "The room code contains an invalid character."
			return
	_creating = false
	_step = Step.CONNECTING
	%Status.text = "Connecting to join the room…"
	_refresh()
	_provider.connect_service()

## Updates the chosen deck and cancels this participant's Ready confirmation.
func select_deck(index: int) -> void:
	_local_deck = _library.decks[index].cards.duplicate()
	var save_error := ""
	if _library.validation_error(_local_deck) == "" and index != _library.active_deck:
		_library.active_deck = index
		save_error = _library.save_decks()
	ready_players[0 if _provider.local_id == _host_id else 1] = false
	if _compatible:
		if _provider.local_id == _host_id:
			_publish_state()
		else:
			_deck_accepted = false
			_send("deck", {"cards": _local_deck})
	_refresh()
	if save_error != "":
		%Status.text = save_error

func toggle_ready() -> void:
	if not _compatible or _library.validation_error(_local_deck) != "" or (_provider.local_id != _host_id and not _deck_accepted):
		return
	var seat := 0 if _provider.local_id == _host_id else 1
	ready_players[seat] = not ready_players[seat]
	if seat == 0:
		_publish_state()
	else:
		_send("ready", {"ready": ready_players[seat]})
	_refresh()

## Closes admission and hands the provider to the shared authoritative session.
func start_match() -> void:
	if not can_start:
		return
	var provider := _provider
	provider.close_admission()
	var match_id := "%s-%d-%d" % [provider.room_code, Time.get_ticks_usec(), _rng.randi()]
	_handoff()
	_session.start_host(provider, _library.definitions, _rng.randi(), _config, [_local_deck, _remote_deck], match_id)
	match_started.emit()

func leave() -> void:
	if _step == Step.JOIN:
		_step = Step.CHOOSE
		%Status.text = "Host a new match or join a friend's room."
		_refresh()
		%CreateRoom.grab_focus()
		return
	close()
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		leave()
		get_viewport().set_input_as_handled()

## Releases lobby admission and service resources unless handed to a live session.
func close() -> void:
	if _provider != null:
		var provider := _provider
		_handoff()
		provider.close()
	ready_players = [false, false]
	_remote_deck = {}
	_compatible = false
	_deck_accepted = false
	_hello_sent = false
	_remote_id = -1
	_host_id = -1
	_lobby_id = ""
	_request_id = 0
	_last_request = 0
	_revision = 0
	_step = Step.CHOOSE
	hide()

func _handoff() -> void:
	_provider.connected.disconnect(_on_connected)
	_provider.room_created.disconnect(_on_created)
	_provider.room_creation_failed.disconnect(_on_creation_failed)
	_provider.room_joined.disconnect(_on_joined)
	_provider.members_changed.disconnect(_on_members_changed)
	_provider.message_received.disconnect(_receive_message)
	_provider.interrupted.disconnect(_fail)
	_provider = null
	hide()

func _on_connected() -> void:
	if _creating:
		%Status.text = "Creating your room…"
		_create_candidate()
	else:
		%Status.text = "Joining the room…"
		_provider.join_room(_join_code)

func _create_candidate() -> void:
	_attempts += 1
	var code := ""
	for index in range(8):
		code += CODE_ALPHABET[_rng.randi_range(0, CODE_ALPHABET.length() - 1)]
	_provider.create_room(code)

func _on_created(code: String) -> void:
	_provider.join_room(code)

func _on_creation_failed(collision: bool, reason: String) -> void:
	if collision and _attempts < 3:
		_create_candidate()
	else:
		_fail(reason)

func _on_joined(code: String) -> void:
	_host_id = _provider.host_id
	if _creating and _host_id != _provider.local_id:
		_fail("The room host changed before admission completed.")
		return
	_lobby_id = "lobby:" + code
	_step = Step.ROOM
	%RoomCode.text = code
	_on_members_changed()
	if _step == Step.ROOM:
		%DeckChoice.grab_focus()

func _on_members_changed() -> void:
	if _lobby_id.is_empty():
		return
	if _provider.host_id != _host_id or _provider.members.size() > 2:
		_fail("The room host changed or the room is invalid.")
		return
	var remote := -1
	for member in _provider.members:
		if member != _provider.local_id:
			remote = member
	if remote != _remote_id:
		_remote_id = remote
		ready_players = [false, false]
		_remote_deck = {}
		_compatible = false
		_deck_accepted = false
		_hello_sent = false
		_last_request = 0
	if remote != -1 and not _hello_sent:
		_hello_sent = true
		_send("hello", {"fingerprint": _fingerprint})
	_refresh()

func _send(type: String, payload: Dictionary) -> void:
	_request_id += 1
	var data := MatchProtocol.encode_message(type, _lobby_id, _request_id, _revision, payload)
	if data.is_empty() or not _provider.send_message(_remote_id, data):
		_fail("The room could not deliver a message.")

func _receive_message(sender_id: int, data: PackedByteArray) -> void:
	if sender_id != _remote_id or not _provider.members.has(sender_id):
		return
	var message := MatchProtocol.decode_message(data)
	if message.is_empty():
		return
	if message.type == "start" and message.payload.has("view") and _provider.local_id != _host_id and ready_players == [true, true] and _compatible and not message.match_id.begins_with("lobby:"):
		var provider := _provider
		_handoff()
		_session.start_client(provider, _library.definitions, _config, message.match_id)
		_session._receive_message(sender_id, data)
		match_started.emit()
		return
	if message.match_id != _lobby_id or message.request_id <= _last_request:
		return
	_last_request = message.request_id
	if message.type == "hello":
		if message.payload.fingerprint != _fingerprint:
			_fail("The game version, card catalog or match settings do not match.")
			return
		_compatible = true
		if _provider.local_id != _host_id:
			_send("deck", {"cards": _local_deck})
	elif _compatible and _provider.local_id == _host_id and message.type in ["deck", "ready"]:
		if message.type == "deck":
			if _library.validation_error(message.payload.cards) != "":
				_remote_deck = {}
				ready_players[1] = false
				_publish_state()
				%Status.text = "The opponent must choose a playable deck."
				return
			_remote_deck = message.payload.cards.duplicate()
			ready_players[1] = false
		elif message.type == "ready" and not _remote_deck.is_empty():
			ready_players[1] = message.payload.ready
		_publish_state()
	elif _compatible and message.type == "lobby_state":
		ready_players = message.payload.ready.duplicate()
		_deck_accepted = message.payload.compatible
	_refresh()

func _publish_state() -> void:
	_revision += 1
	_send("lobby_state", {"ready": ready_players, "compatible": _compatible and not _remote_deck.is_empty()})
	_refresh()

func _refresh() -> void:
	var host: bool = _provider != null and _provider.local_id == _host_id
	var seat := 0 if host else 1
	var in_room := _step == Step.ROOM
	var code: String = %CodeInput.text.strip_edges().to_upper()
	var valid_code := code.length() == 8
	for letter in code:
		valid_code = valid_code and CODE_ALPHABET.contains(letter)
	%Choice.visible = _step == Step.CHOOSE
	%CreateRoom.disabled = _step != Step.CHOOSE
	%ChooseJoin.disabled = _step != Step.CHOOSE
	%JoinForm.visible = _step == Step.JOIN
	%CodeInput.editable = _step == Step.JOIN
	%JoinRoom.disabled = _step != Step.JOIN or not valid_code
	%RoomDetails.visible = in_room
	%RoomHint.text = "Share this code with your friend." if host else "You have joined the host's room."
	%DeckSection.visible = in_room
	%DeckChoice.disabled = not in_room or ready_players[seat]
	%MatchActions.visible = in_room
	%Readiness.visible = in_room and _compatible
	%Readiness.text = "You: %s · Opponent: %s" % ["Ready" if ready_players[seat] else "Not ready", "Ready" if ready_players[1 - seat] else "Not ready"]
	%Ready.disabled = not in_room or not _compatible or _library.validation_error(_local_deck) != "" or (not host and not _deck_accepted)
	%Ready.text = "Cancel Ready" if ready_players[seat] else "Ready"
	%StartMatch.visible = in_room and host
	%StartMatch.disabled = not in_room or not can_start
	%Title.text = "Host a match" if _creating else "Join a match"
	%Back.text = "Return to menu"
	match _step:
		Step.CHOOSE:
			%Title.text = "Play online"
		Step.JOIN:
			%Title.text = "Join a match"
			%Back.text = "Back"
		Step.CONNECTING:
			%Back.text = "Cancel"
		Step.ROOM:
			%Back.text = "Leave room"
			var deck_error := _library.validation_error(_local_deck)
			if deck_error != "":
				%Status.text = "Choose a playable deck. " + deck_error
			elif _remote_id == -1:
				%Status.text = "Waiting for your friend to join. You can choose your deck."
			elif not _compatible:
				%Status.text = "Checking game compatibility…"
			elif not host and not _deck_accepted:
				%Status.text = "Waiting for the host to validate your deck."
			elif host and _remote_deck.is_empty():
				%Status.text = "Waiting for your friend to choose a playable deck."
			elif can_start:
				%Status.text = "Both players are ready. You can start the match."
			elif ready_players == [true, true]:
				%Status.text = "Both players are ready. Waiting for the host to start."
			elif ready_players[seat]:
				%Status.text = "You are ready. Waiting for your opponent."
			else:
				%Status.text = "Choose your deck, then confirm Ready."
		Step.ERROR:
			%Title.text = "Unable to connect"
	for button in [%CreateRoom, %ChooseJoin, %JoinRoom, %DeckChoice, %Ready, %StartMatch]:
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	if is_visible_in_tree() and get_viewport().gui_get_focus_owner() == null:
		if _step == Step.CHOOSE:
			%CreateRoom.grab_focus()
		elif _step == Step.JOIN:
			%CodeInput.grab_focus()
		elif in_room and not %DeckChoice.disabled:
			%DeckChoice.grab_focus()
		elif in_room and not %Ready.disabled:
			%Ready.grab_focus()
		else:
			%Back.grab_focus()

func _fail(reason: String) -> void:
	close()
	_step = Step.ERROR
	%Status.text = reason
	show()
	_refresh()
	%Back.grab_focus()
