extends OnlineLobby

enum Step { CHOOSE, JOIN, CONNECTING, WAITING, ERROR }

const INTRODUCTION: String = "Play against anyone, or share a room code with a friend."

var _provider: MultiplayerProvider
var _session: MatchSession
var _library: DeckStore
var _config: MatchConfig
var _accounts: AccountsModule
var _fingerprint: String
var _deck: Dictionary = {}
var _request: Dictionary = {}
var _token: String = ""
## Identifies the current attempt, so an answer that arrives after leaving is ignored.
var _attempt: int = 0
var _step: Step = Step.CHOOSE

func _ready() -> void:
	%FindMatch.pressed.connect(func() -> void: _connect("queue"))
	%CreateRoom.pressed.connect(func() -> void: _connect("create_room"))
	%ChooseJoin.pressed.connect(func() -> void:
		_step = Step.JOIN
		%Status.text = "Enter the eight-character code shared by your friend."
		_refresh()
		%CodeInput.grab_focus()
	)
	%CodeInput.text_changed.connect(func(_text: String) -> void: _refresh())
	%CodeInput.text_submitted.connect(func(_text: String) -> void: join_room())
	%JoinRoom.pressed.connect(join_room)
	%DeckChoice.item_selected.connect(select_deck)
	%Back.pressed.connect(leave)

## Shares local decks and the board's existing session without connecting.
func setup(provider: MultiplayerProvider, session: MatchSession, library: DeckStore, config: MatchConfig, accounts: AccountsModule) -> void:
	close()
	_provider = provider
	_session = session
	_library = library
	_config = config
	_accounts = accounts
	_fingerprint = MatchProtocol.content_fingerprint(library.definitions, config, session.rules_id)
	_provider.connected.connect(_on_connected)
	_provider.message_received.connect(_receive_message)
	_provider.interrupted.connect(_fail)
	%DeckChoice.clear()
	for deck in library.decks:
		%DeckChoice.add_item(deck.name)
	%DeckChoice.select(library.active_deck)
	%CodeInput.clear()
	show()
	select_deck(library.active_deck)
	_focus_choice()

func join_room() -> void:
	if not %JoinRoom.disabled:
		_connect("join_room")

func select_deck(index: int) -> void:
	_deck = _library.decks[index].cards.duplicate()
	%Status.text = INTRODUCTION
	var error := _deck_error()
	if error != "":
		%Status.text = "Choose a playable deck. " + error
	elif index != _library.active_deck:
		_library.active_deck = index
		error = _library.save_decks()
		if error != "":
			%Status.text = error
	_refresh()

func leave() -> void:
	if _step == Step.JOIN:
		_step = Step.CHOOSE
		%Status.text = INTRODUCTION
		_refresh()
		_focus_choice()
		return
	close()
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		leave()
		get_viewport().set_input_as_handled()

## Leaves the server unless a live session took the connection over.
func close() -> void:
	_attempt += 1
	if _provider != null:
		var provider := _provider
		_handoff()
		provider.close()
	_request = {}
	_token = ""
	_step = Step.CHOOSE
	hide()

func _handoff() -> void:
	_provider.connected.disconnect(_on_connected)
	_provider.message_received.disconnect(_receive_message)
	_provider.interrupted.disconnect(_fail)
	_provider = null
	hide()

func _deck_error() -> String:
	var error := _library.validation_error(_deck)
	if error == "" and not MatchProtocol.is_valid_deck(_deck):
		error = "Online decks can have at most %d cards." % MatchProtocol.MAX_DECK_CARDS
	return error

func _connect(type: String) -> void:
	if _provider == null or _deck_error() != "" or _step not in [Step.CHOOSE, Step.JOIN]:
		return
	var payload := {"cards": _deck}
	if type == "join_room":
		payload.code = _code()
	_request = {"type": type, "payload": payload}
	_step = Step.CONNECTING
	%Status.text = "Connecting to the server…"
	_refresh()
	if _accounts != null:
		var attempt := _attempt
		var token: String = await _accounts.session_token()
		if attempt != _attempt:
			return
		if token == "":
			_fail("Log in from the main menu to play online.")
			return
		_token = token
	_provider.connect_service()

func _on_connected() -> void:
	_send("hello", {"fingerprint": _fingerprint, "token": _token})

func _send(type: String, payload: Dictionary) -> void:
	var data := MatchProtocol.encode_message(type, MatchProtocol.LOBBY, 0, 0, payload)
	if data.is_empty() or not _provider.send_message(data):
		_fail("The server could not be told about your choice.")

func _receive_message(data: PackedByteArray) -> void:
	var message := MatchProtocol.decode_message(data)
	if message.is_empty():
		return
	if message.type == "start" and message.payload.has("view") and _request.get("sent", false):
		var provider := _provider
		_handoff()
		_session.start_client(provider, _library.definitions, _config, message.match_id)
		_session._receive_message(data)
		match_started.emit()
		return
	if message.match_id != MatchProtocol.LOBBY:
		return
	match message.type:
		"welcome":
			_request.sent = true
			_send(_request.type, _request.payload)
		"waiting":
			_step = Step.WAITING
			%RoomCode.text = message.payload.code
			%Status.text = "Looking for an opponent…" if message.payload.code == "" else "Waiting for your friend to join."
			_refresh()
		"error":
			_fail(message.payload.reason)

func _code() -> String:
	return %CodeInput.text.strip_edges().to_upper()

func _refresh() -> void:
	var playable := _deck_error() == ""
	var choosing := _step == Step.CHOOSE
	%Choice.visible = choosing
	%DeckSection.visible = choosing
	%DeckChoice.disabled = not choosing
	for button in [%FindMatch, %CreateRoom, %ChooseJoin]:
		button.disabled = not choosing or not playable
	%JoinForm.visible = _step == Step.JOIN
	%CodeInput.editable = _step == Step.JOIN
	%JoinRoom.disabled = _step != Step.JOIN or not MatchProtocol.is_valid_code(_code())
	%RoomDetails.visible = _step == Step.WAITING and %RoomCode.text != ""
	%Title.text = {Step.CHOOSE: "Play online", Step.JOIN: "Join a room", Step.CONNECTING: "Connecting", Step.WAITING: "Waiting for an opponent", Step.ERROR: "Unable to play online"}[_step]
	%Back.text = {Step.JOIN: "Back", Step.CONNECTING: "Cancel", Step.WAITING: "Cancel"}.get(_step, "Return to menu")
	for button in [%FindMatch, %CreateRoom, %ChooseJoin, %JoinRoom, %DeckChoice]:
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	if is_visible_in_tree() and _step in [Step.CONNECTING, Step.WAITING, Step.ERROR]:
		%Back.grab_focus()

func _focus_choice() -> void:
	(%DeckChoice if %FindMatch.disabled else %FindMatch).grab_focus()

func _fail(reason: String) -> void:
	close()
	_step = Step.ERROR
	%Status.text = reason
	show()
	_refresh()
