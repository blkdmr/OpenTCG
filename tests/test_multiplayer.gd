extends SceneTree

const MatchRules = preload("res://modules/rules/match_rules.gd")
const DeckLibrary = preload("res://modules/decks/deck_library.gd")
const QueueMatchmaker = preload("res://modules/online/server/queue_matchmaker.gd")
const SimulatedProvider = preload("res://tests/simulated_provider.gd")
const SimulatedTransport = preload("res://tests/simulated_transport.gd")
const LOBBY_SCENE: String = "res://modules/online/lobby.tscn"

class TestOnline extends OnlineServerModule:
	var transport := SimulatedTransport.new()

	func create_transport() -> ServerTransport:
		return transport

	func create_matchmaker() -> Matchmaker:
		return QueueMatchmaker.new()

## Accepts tokens shaped like "ok:<name>".
class TestAccounts extends AccountsServerModule:
	signal released
	var hold: bool = false

	func verify(token: String) -> Dictionary:
		if hold:
			await released
		if not token.begins_with("ok:"):
			return {"ok": false, "error": "Log in again."}
		return {"ok": true, "error": "", "user_id": token.trim_prefix("ok:"), "username": token}

	func read(_user_id: String, _keys: Array) -> Dictionary:
		return {"ok": false, "error": ""}

	func update(_update_id: String, _changes: Array) -> Dictionary:
		return {"ok": false, "error": ""}

class TestLogin extends AccountsModule:
	var token: String = ""

	func session_token() -> String:
		return token

## A match, its two clients and the messages between them.
class Table:
	var transport := SimulatedTransport.new()
	var running: ServerMatch
	var providers: Array = []
	var clients: Array = []
	var results: Array = []

	func state() -> MatchState:
		return running._turn_manager.rules.state

	func close() -> void:
		for client in clients:
			client.close()
			client.queue_free()
		for provider in providers:
			provider.queue_free()
		running.queue_free()
		transport.queue_free()

var failed: int = 0
var checks: int = 0
var definitions: Dictionary = {}
var config: MatchConfig = load("res://data/match_config.tres")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var rules: RulesModule = load("res://modules/rules/rules_module.gd").new()
	definitions = CardCatalog.load_definitions(rules)
	rules.free()
	test_protocol()
	test_requests()
	test_timeouts()
	test_leaving()
	test_turn_limit()
	test_complete_match()
	test_ability_matches()
	test_matchmaker()
	await test_admission()
	await test_lobby_board()
	await test_lobby_errors()
	await process_frame
	print("MULTIPLAYER: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

func provider_for(transport: ServerTransport, id: int) -> Node:
	var provider := SimulatedProvider.new()
	provider.transport = transport
	provider.local_id = id
	root.add_child(provider)
	return provider

func table(match_seed: int = 3, decks: Array = [{}, {}], turn_seconds: float = 0.0) -> Table:
	var result := Table.new()
	root.add_child(result.transport)
	result.running = ServerMatch.new("test-match", [41, 907], result.transport.send, MatchRules.new(), turn_seconds)
	root.add_child(result.running)
	result.running.finished.connect(func(winner: int) -> void: result.results.append(winner))
	result.transport.message_received.connect(func(peer: int, data: PackedByteArray) -> void:
		var message := MatchProtocol.decode_message(data)
		if not message.is_empty() and message.match_id == "test-match":
			result.running.receive(peer, message)
	)
	result.transport.peer_disconnected.connect(result.running.leave)
	for id in [41, 907]:
		var provider := provider_for(result.transport, id)
		provider.connect_service()
		result.providers.append(provider)
		var client := MatchSession.new()
		root.add_child(client)
		client.start_client(provider, definitions, config, "test-match")
		result.clients.append(client)
	result.running.start(definitions, match_seed, config, decks)
	return result

func begin(value: Table) -> void:
	value.transport.deliver()
	value.running._process(ServerMatch.OPENING_DURATION)
	value.transport.deliver()

func test_protocol() -> void:
	var lobby := MatchProtocol.LOBBY
	check(not MatchProtocol.is_valid_deck({"resource": 1.5}) and not MatchProtocol.is_valid_deck({"resource": -1}), "network deck quantities must be positive integers")
	check(not MatchProtocol.is_valid_deck({"resource": 1000000000}) and not MatchProtocol.is_valid_deck({"resource": 150, "bolt": 150}), "a deck cannot exhaust the server")
	check(MatchProtocol.encode_message("surrender", "m", 4, 3, {"extra": true}).is_empty(), "unexpected payload fields reject")
	check(MatchProtocol.encode_message("join_room", lobby, 0, 0, {"cards": {}, "code": "INVALID!"}).is_empty(), "room codes are validated")
	check(not MatchProtocol.encode_message("waiting", lobby, 0, 0, {"code": ""}).is_empty(), "the queue has no code")
	# Values of the wrong type must be refused without script errors.
	for field in ["version", "type", "match_id", "request_id", "revision", "payload"]:
		for value in [null, "text", 7, 1.5, [], {}, true, Vector2.ONE]:
			var message := {"version": MatchProtocol.VERSION, "type": "surrender", "match_id": "m", "request_id": 1, "revision": 1, "payload": {}}
			if typeof(message[field]) == typeof(value):
				continue
			message[field] = value
			check(MatchProtocol.decode_message(var_to_bytes(message)).is_empty(), "a %s of type %d is refused" % [field, typeof(value)])
	for value in [null, "text", 7, [], {"type": 5}, {"type": null}, {"type": "play", "card": "x", "target": []}]:
		var message := {"version": MatchProtocol.VERSION, "type": "action", "match_id": "m", "request_id": 1, "revision": 1, "payload": {"action": value}}
		check(MatchProtocol.decode_message(var_to_bytes(message)).is_empty(), "malformed action is refused: %s" % [value])
	# A full-size deck that is entirely visible still fits in one message.
	var rules := MatchRules.new()
	rules.start(definitions, 1, config, {"captain": MatchProtocol.MAX_DECK_CARDS}, {"captain": MatchProtocol.MAX_DECK_CARDS})
	for player in rules.state.players:
		player.discard.append_array(player.deck + player.hand)
		player.deck.clear()
		player.hand.clear()
	check(not MatchProtocol.encode_view(MatchProtocol.new().build_view(rules, 0, 1)).is_empty(), "the largest view can be sent")

func test_requests() -> void:
	var value := table()
	var running := value.running
	var first: MatchSession = value.clients[0]
	var second: MatchSession = value.clients[1]
	check(not first.input_enabled and not second.input_enabled, "input waits for initial acknowledgement")
	check(value.transport.deliver(), "message exchange terminates")
	check(first._started and second._started and not first.input_enabled and not second.input_enabled, "both players acknowledge the dice view before gameplay")
	check(first.local_player == 0 and second.local_player == 1, "the server assigns the seats")
	check(first.view.opening_rolls == second.view.opening_rolls and first.view.active_player == second.view.active_player, "both players agree on the dice and first player")
	check(not first.submit_action({"type": "end"}), "nobody can act during the dice reveal")
	running._process(ServerMatch.OPENING_DURATION)
	value.transport.deliver()
	check(first.input_enabled and second.input_enabled, "the server completes the dice reveal")
	for client in value.clients:
		check(client._turn_manager == null and client._opponent == null and client._projection == null, "clients own no authority, AI or rule IDs")
	var active: int = first.view.active_player
	check(value.clients[active].submit_action({"type": "end"}), "the first player sends an intent")
	value.transport.deliver()
	var guest: MatchSession = value.clients[1 - active]
	var guest_id: int = value.providers[1 - active].local_id
	check(guest.submit_action({"type": "end"}), "the second player sends an intent")
	check(not guest.input_enabled and guest.available_actions.is_empty() and not guest.submit_action({"type": "end"}), "one pending request blocks further input")
	value.transport.inbox.append(value.transport.inbox[0].duplicate())
	value.transport.deliver()
	check(running.revision == 3 and first.revision == 3 and second.revision == 3 and first.view.turn == 3, "a duplicate request applies exactly once")
	var rejected: Array = []
	guest.action_rejected.connect(func(reason: String) -> void: rejected.append(reason))
	guest._next_request = 2
	value.transport.inbox.append({"peer": guest_id, "data": MatchProtocol.encode_message("action", "test-match", 2, 1, {"action": {"type": "end"}})})
	value.transport.deliver()
	check(running.revision == 3 and guest.revision == 3 and rejected.size() == 1, "a stale revision is rejected and restores the current view")
	guest._next_request = 3
	value.transport.inbox.append({"peer": guest_id, "data": MatchProtocol.encode_message("action", "test-match", 3, 3, {"action": {"type": "end"}})})
	value.transport.deliver()
	check(running.revision == 3 and rejected.size() == 2, "nobody can act in the opponent's turn")
	var current: int = first.view.active_player
	var token: int = value.clients[1 - current].view.players[1 - current].hand[0]
	var cheater: MatchSession = value.clients[current]
	cheater._next_request = 5
	for card in [MatchProtocol.FIRST_TOKEN, token]:
		value.transport.inbox.append({"peer": value.providers[current].local_id, "data": MatchProtocol.encode_message("action", "test-match", 4 if card == MatchProtocol.FIRST_TOKEN else 5, 3, {"action": {"type": "play", "card": card, "target": -1}})})
	value.transport.deliver()
	check(running.revision == 3, "unknown tokens and the opponent's tokens are refused")
	var surrender := MatchProtocol.decode_message(MatchProtocol.encode_message("surrender", "test-match", 9, 3, {}))
	running.receive(999, surrender)
	check(running.revision == 3, "a stranger cannot act in the match")
	var finished: Array = []
	for client in value.clients:
		client.match_finished.connect(func(winner: int) -> void: finished.append(winner))
	second.surrender()
	value.transport.deliver()
	check(first.view.winner == 0 and second.view.winner == 0 and finished == [0, 0] and value.results == [0], "surrender produces one shared result")
	running.receive(41, surrender)
	first._receive_message(value.transport.sent.back().data)
	check(finished.size() == 2 and value.results == [0] and not first.input_enabled, "nothing can resolve a finished match again")
	value.close()

func test_timeouts() -> void:
	var value := table()
	value.transport.peers[41].inbox.clear()
	value.transport.deliver()
	check(not value.running._started and value.clients[1]._started == false, "the match waits for both players")
	value.running._process(15.1)
	begin(value)
	check(value.clients[0].input_enabled and value.clients[1].input_enabled, "a lost first view is sent again")
	var client: MatchSession = value.clients[1]
	var provider: Node = value.providers[1]
	provider.drop_messages = true
	client.surrender()
	var late: PackedByteArray = provider.sent.back()
	client._elapsed = 8.0
	value.running._publish()
	value.transport.deliver()
	check(client._pending_request == 1 and client._elapsed == 8.0, "unrelated views do not reset a pending request")
	provider.drop_messages = false
	client._process(15.1)
	value.transport.deliver()
	check(client._pending_request == 0 and client.view.winner == -1, "resynchronization recovers a lost request without inventing a move")
	value.transport.inbox.append({"peer": 907, "data": late})
	value.transport.deliver()
	check(client.view.winner == -1, "a late cancelled intent cannot apply after resynchronization")
	var interruptions: Array = []
	client.match_interrupted.connect(func(reason: String) -> void: interruptions.append(reason))
	provider.drop_messages = true
	client.surrender()
	client._process(15.1)
	client._process(15.1)
	check(interruptions.size() == 1 and not client.input_enabled, "15+15 seconds without an answer interrupt")
	value.close()

	value = table()
	for peer in value.providers:
		peer.drop_messages = true
	value.transport.deliver()
	value.running._process(15.1)
	value.running._process(15.1)
	check(value.results == [-1], "a match nobody acknowledges is cancelled without a result")
	value.close()

func test_leaving() -> void:
	var value := table()
	var reasons: Array = []
	value.clients[0].match_interrupted.connect(func(reason: String) -> void: reasons.append(reason))
	value.providers[1].close()
	value.transport.deliver()
	check(value.results == [-1] and reasons == ["The opponent disconnected."], "leaving before the start cancels the match")
	value.close()
	for opening in [true, false]:
		value = table()
		value.transport.deliver()
		if not opening:
			begin(value)
		value.clients[1].close()
		value.transport.deliver()
		check(value.results == [0] and value.clients[0].view.winner == 0, "leaving a started match loses it, during the dice: %s" % opening)
		value.close()

func test_turn_limit() -> void:
	var value := table(3, [{}, {}], 30.0)
	begin(value)
	var active: int = value.clients[0].view.active_player
	value.running._process(20.0)
	value.clients[active].submit_action({"type": "advance"})
	value.transport.deliver()
	check(value.clients[0].view.phase == "combat" and value.clients[0].view.active_player == active, "the player acts within the limit")
	value.running._process(9.0)
	check(value.state().active_player == active, "the turn lasts until its limit")
	value.running._process(1.1)
	value.transport.deliver()
	check(value.clients[0].view.active_player == 1 - active, "acting does not extend the turn, and the server ends it")
	value.running._process(20.0)
	check(value.state().active_player == 1 - active, "the next turn has its full time")
	value.close()

func check_private(value: Table) -> void:
	for packet in value.transport.sent:
		var message := MatchProtocol.decode_message(packet.data)
		if message.payload.has("view"):
			var view: Dictionary = message.payload.view
			var seat := 0 if packet.peer == 41 else 1
			check(view.local_player == seat and view.players[1 - seat].hand.is_empty() and not view.players[1 - seat].has("deck") and not view.has("seed"), "each player receives only their own hand")
			check(view.cards.keys().all(func(id: int) -> bool: return id >= MatchProtocol.FIRST_TOKEN), "internal IDs never leave the server")

func test_complete_match() -> void:
	var value := table()
	var reference := MatchRules.new()
	reference.start(definitions, 3, config)
	begin(value)
	for step in range(1000):
		if value.state().winner != -1:
			break
		var player: int = reference.state.active_player
		var client: MatchSession = value.clients[player]
		var legal := reference.get_legal_actions()
		var index := 0
		while legal[index].type == "advance":
			index += 1
		check(client.submit_action(client.available_actions[index]), "a legal action is sent")
		reference.apply_action(player, legal[index])
		value.transport.deliver()
		check(reference.state.players == value.state().players and reference.state.cards == value.state().cards, "the server applies the same transitions as the rules")
	check(value.state().winner != -1 and value.results == [value.state().winner], "the match reaches one result")
	for client in value.clients:
		check(client.view.winner == value.state().winner, "both players see the result")
	check_private(value)
	value.close()

## Both seats play every card, including friendly targets and summoned units.
func test_ability_matches() -> void:
	var deck := {}
	for card_name in definitions:
		deck[card_name] = 8 if card_name == "resource" else 1
	var friendly := [0, 0]
	for match_seed in range(8):
		var value := table(match_seed, [deck, deck])
		begin(value)
		var rng := RandomNumberGenerator.new()
		rng.seed = match_seed
		for step in range(1000):
			if value.state().winner != -1:
				break
			var player: int = value.state().active_player
			var client: MatchSession = value.clients[player]
			var actions: Array = client.available_actions.filter(func(action: Dictionary) -> bool: return action.type != "end")
			var action: Dictionary = actions[rng.randi_range(0, actions.size() - 1)]
			if action.get("target", -1) != -1 and client.view.cards[action.target].owner == player:
				friendly[player] += 1
			check(client.submit_action(action), "ability input submits")
			value.transport.deliver()
			for other in value.clients:
				check(other.revision == value.running.revision and other.input_enabled == (value.state().winner == -1), "both players accept every view")
		check(value.state().winner != -1, "the ability match finishes")
		check_private(value)
		value.close()
	check(friendly[0] > 0 and friendly[1] > 0, "both seats chose friendly targets")

func test_matchmaker() -> void:
	var matchmaker := QueueMatchmaker.new()
	var pairs: Array = []
	matchmaker.matched.connect(func(first: int, second: int) -> void: pairs.append([first, second]))
	matchmaker.join_queue(1)
	matchmaker.join_queue(1)
	check(pairs.is_empty(), "nobody is paired with themselves")
	matchmaker.leave(1)
	matchmaker.join_queue(2)
	check(pairs.is_empty(), "a player who left is not paired")
	matchmaker.join_queue(3)
	check(pairs == [[2, 3]], "the queue pairs in order of arrival")
	var code := matchmaker.create_room(4)
	check(MatchProtocol.is_valid_code(code), "room codes use the shared format")
	check(matchmaker.join_room(5, "AAAAAAAA") != "" or code == "AAAAAAAA", "an unknown code is refused")
	check(matchmaker.join_room(4, code) != "" and pairs.size() == 1, "a creator cannot join their own room")
	code = matchmaker.create_room(4)
	check(matchmaker.join_room(5, code) == "" and pairs.back() == [4, 5], "a room pairs its creator with the guest")
	check(matchmaker.join_room(6, code) != "", "a room is used once")
	code = matchmaker.create_room(7)
	matchmaker.join_queue(7)
	check(matchmaker.join_room(8, code) != "", "waiting elsewhere closes the room")

## Starts a server on a simulated transport.
func start_server(accounts: AccountsServerModule = null) -> GameServer:
	var discovered := ServerModules.discover()
	for slot in ["online", "accounts"]:
		if discovered.modules.has(slot):
			discovered.modules[slot].free()
			discovered.modules.erase(slot)
		discovered.errors.erase(slot)
	discovered.modules.online = TestOnline.new()
	if accounts != null:
		discovered.modules.accounts = accounts
	var server := GameServer.new()
	root.add_child(server)
	check(server.start(discovered, definitions, config, 0) == "", "the server starts")
	return server

func lobby_request(provider: Node, type: String, payload: Dictionary) -> void:
	provider.send_message(MatchProtocol.encode_message(type, MatchProtocol.LOBBY, 0, 0, payload))
	provider.transport.deliver()

func last_to(transport: ServerTransport, id: int) -> Dictionary:
	for index in range(transport.sent.size() - 1, -1, -1):
		if transport.sent[index].peer == id:
			return MatchProtocol.decode_message(transport.sent[index].data)
	return {}

func test_admission() -> void:
	var accounts := TestAccounts.new()
	var server := start_server(accounts)
	var transport: ServerTransport = server._transport
	var fingerprint := server._fingerprint
	var deck := {"cards": {"soldier": 20}}
	var providers: Array = []
	for id in range(1, 7):
		providers.append(provider_for(transport, id))
		providers.back().connect_service()
	lobby_request(providers[0], "queue", deck)
	lobby_request(providers[0], "hello", {"fingerprint": "0".repeat(64), "token": "ok:a"})
	check(last_to(transport, 1).payload.reason.contains("do not match") and not providers[0].is_open(), "other rules or cards are refused before the login")
	lobby_request(providers[1], "hello", {"fingerprint": fingerprint, "token": "forged"})
	check(last_to(transport, 2).payload.reason == "Log in again." and not providers[1].is_open(), "a refused token closes the connection")
	lobby_request(providers[2], "hello", {"fingerprint": fingerprint, "token": "ok:c"})
	check(last_to(transport, 3).type == "welcome", "a valid token is admitted")
	lobby_request(providers[2], "queue", {"cards": {"soldier": 1}})
	check(last_to(transport, 3).type == "error", "the server validates the deck")
	lobby_request(providers[2], "queue", {"cards": {"unknown": 20}})
	check(last_to(transport, 3).type == "error" and server._matchmaker._queue.is_empty(), "unknown cards are refused")
	lobby_request(providers[2], "queue", deck)
	check(last_to(transport, 3).type == "waiting", "a valid deck waits in the queue")
	accounts.hold = true
	lobby_request(providers[3], "hello", {"fingerprint": fingerprint, "token": "ok:c"})
	lobby_request(providers[3], "queue", deck)
	check(server._matchmaker._queue == [3], "nobody plays before the login is verified")
	accounts.hold = false
	accounts.released.emit()
	transport.deliver()
	check(not providers[2].is_open() and server._matchmaker._queue.is_empty() and last_to(transport, 4).type == "welcome", "a second connection replaces the first of the same account")
	lobby_request(providers[3], "queue", deck)
	var results: Array = []
	server.context.match_finished.connect(func(match_id: String, users: Array, winner: int) -> void: results.append([match_id, users, winner]))
	lobby_request(providers[4], "hello", {"fingerprint": fingerprint, "token": "ok:e"})
	lobby_request(providers[4], "queue", deck)
	var match_id: String = last_to(transport, 5).match_id
	check(last_to(transport, 5).type == "start" and match_id.length() == 32, "two waiting players start a match")
	for index in [3, 4]:
		providers[index].send_message(MatchProtocol.encode_message("start", match_id, 0, 0, {"ack": true}))
	transport.deliver()
	providers[3].close()
	check(results == [[match_id, ["c", "e"], 1]], "modules learn the verified players and the winner: %s" % [results])
	check(server._players[5].running == null, "the winner can play again")
	await process_frame
	check(server.find_children("*", "ServerMatch", false, false).is_empty(), "finished matches are released")
	server._process(GameServer.LOGIN_TIMEOUT)
	transport.deliver()
	check(not providers[5].is_open() and providers[4].is_open(), "connections that never log in are closed")
	for index in range(GameServer.MAX_MESSAGES_PER_SECOND + 1):
		providers[4].send_message(PackedByteArray([1]))
	transport.deliver()
	check(not providers[4].is_open(), "a flood closes the connection")
	for provider in providers:
		provider.queue_free()
	server.queue_free()
	await process_frame

func open_lobby(provider: Node, accounts: AccountsModule = null, settings: MatchConfig = config) -> Control:
	var session := MatchSession.new()
	var installed: Dictionary = ClientModules.discover()
	session.rules_id = "%s %s" % [installed.modules.rules.id, installed.modules.rules.version]
	for module in installed.modules.values() + installed.extras:
		module.free()
	root.add_child(session)
	var library := DeckLibrary.new()
	library.save_path = "user://test-lobby-%d.json" % OS.get_process_id()
	library.load_decks(definitions, config.starting_hand)
	library.decks.append({"name": "Draft", "cards": {}})
	library.decks.append({"name": "Huge", "cards": {"soldier": MatchProtocol.MAX_DECK_CARDS + 1}})
	var lobby: Control = load(LOBBY_SCENE).instantiate()
	root.add_child(lobby)
	lobby.setup(provider, session, library, settings, accounts)
	return lobby

func close_lobby(lobby: Control) -> void:
	DirAccess.remove_absolute(lobby._library.save_path)
	lobby.close()
	lobby._session.close()
	lobby._session.queue_free()
	lobby.queue_free()

func test_lobby_board() -> void:
	var server := start_server()
	var transport: ServerTransport = server._transport
	var main = load("res://client/board/main.tscn").instantiate()
	main.deck_save_path = "user://test-online-board-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	if main._modules.has("accounts"):
		main._modules.erase("accounts") # This server takes guests.
	main._on_new_game_pressed()
	main._on_end_turn_pressed()
	var board_provider := provider_for(transport, 907)
	root.remove_child(board_provider)
	main.open_online(board_provider)
	check(main.session.view.is_empty() and main.session._opponent == null, "AI to lobby releases authority and pending AI waits")
	check(MatchProtocol.content_fingerprint(main.deck_library.definitions, main.config, main.session.rules_id) == server._fingerprint, "the board and the server agree on cards, rules and settings")
	check(root.gui_get_focus_owner() == main._lobby.get_node("%FindMatch"), "the lobby focuses the main choice")
	var friend_provider := provider_for(transport, 41)
	var friend := open_lobby(friend_provider)
	friend.select_deck(1)
	check(friend.get_node("%FindMatch").disabled and friend.get_node("%CreateRoom").disabled and friend.get_node("%Status").text.contains("playable"), "a draft cannot be played")
	friend.select_deck(2)
	check(friend.get_node("%FindMatch").disabled and friend.get_node("%Status").text.contains("at most"), "a deck too large for online play is explained")
	friend.select_deck(0)
	check(friend_provider.sent.is_empty() and not friend_provider.is_open(), "nothing connects before the player asks")
	friend.get_node("%CreateRoom").pressed.emit()
	transport.deliver()
	var code: String = friend.get_node("%RoomCode").text
	check(MatchProtocol.is_valid_code(code) and friend.get_node("%RoomCode").is_visible_in_tree() and not friend.get_node("%Choice").visible, "the creator sees the invitation code")
	main._lobby.get_node("%ChooseJoin").pressed.emit()
	check(root.gui_get_focus_owner() == main._lobby.get_node("%CodeInput") and main._lobby.get_node("%JoinRoom").disabled, "the join path focuses code entry")
	main._lobby.get_node("%Back").pressed.emit()
	check(main._lobby.visible and main._lobby.get_node("%Choice").visible and not board_provider.is_open(), "back returns to the choice without connecting")
	main._lobby.get_node("%ChooseJoin").pressed.emit()
	var code_input: LineEdit = main._lobby.get_node("%CodeInput")
	for invalid in ["ABC", "INVALID!"]:
		code_input.text = invalid
		code_input.text_changed.emit(invalid)
		check(main._lobby.get_node("%JoinRoom").disabled, "incomplete or invalid codes cannot start a connection")
	code_input.text = code.to_lower()
	code_input.text_changed.emit(code_input.text)
	check(not main._lobby.get_node("%JoinRoom").disabled, "a valid lowercase code enables joining")
	code_input.text_submitted.emit(code_input.text)
	transport.deliver()
	check(main.match_active and main.session.role == MatchSession.Role.ONLINE_CLIENT and not main._lobby.visible and not friend.visible, "both lobbies hand over to the match")
	check(main.get_node("%DiceRoll").visible and main.session.view.opening and not main.session.input_enabled, "the board reveals the dice before enabling actions")
	check(main.get_node("%DiceRoll").get_node("%PlayerRoll").text == str(main.session.view.opening_rolls[1]) and main.get_node("%DiceRoll").get_node("%OpponentRoll").text == str(main.session.view.opening_rolls[0]), "dice labels use the local perspective")
	var running: ServerMatch = server._players[907].running
	running._process(ServerMatch.OPENING_DURATION)
	transport.deliver()
	check(main.session.input_enabled and main.session._turn_manager == null and main.session._opponent == null, "the online board has no rules or AI")
	check(main.get_node("PlayerHand").get_card_count() == 5 + int(main.session.view.active_player == 1) and not main.get_node("%RestartButton").visible, "the local hand is at the bottom and the dice winner draws first")
	if main.session.view.active_player == 0:
		friend._session.submit_action({"type": "end"})
		transport.deliver()
	check(not main.get_node("%EndTurnButton").disabled, "the second seat gets its controls")
	main._open_pause_menu()
	check(not paused and main.get_node("%PauseMenu").visible, "the online menu does not pause")
	var revision := running.revision
	main._perform({"type": "end"})
	check(running.revision == revision and transport.inbox.is_empty(), "the online menu blocks match actions")
	friend._session.surrender()
	transport.deliver()
	check(main.get_node("%ResultTitle").text == "Victory!" and not main.get_node("%PauseMenu").visible, "the result arrives while the menu is open")
	board_provider.interrupted.emit("Lost after the match.")
	check(main.get_node("%ResultTitle").text == "Victory!", "a disconnection after the end keeps the result")
	main._show_menu()
	check(not board_provider.is_open(), "returning to the menu disconnects")
	DirAccess.remove_absolute(main.deck_library.save_path)
	main._on_new_game_pressed()
	check(main.session.role == MatchSession.Role.OFFLINE_AI and main.session._opponent != null and main.session._provider == null, "offline play works after online play")
	main._show_menu()
	close_lobby(friend)
	friend_provider.queue_free()
	main.queue_free()
	server.queue_free()
	await process_frame

func test_lobby_errors() -> void:
	var server := start_server()
	var transport: ServerTransport = server._transport
	var provider := provider_for(transport, 1)
	var settings := config.duplicate()
	settings.starting_life += 1
	var lobby := open_lobby(provider, null, settings)
	lobby.get_node("%FindMatch").pressed.emit()
	transport.deliver()
	check(lobby.get_node("%Status").text.contains("do not match") and lobby._provider == null and not provider.is_open(), "different settings are explained")
	check(not lobby.get_node("%Choice").visible and root.gui_get_focus_owner() == lobby.get_node("%Back"), "an error leaves only the way back")
	close_lobby(lobby)

	lobby = open_lobby(provider)
	lobby.get_node("%ChooseJoin").pressed.emit()
	lobby.get_node("%CodeInput").text = "ABCDEFGH"
	lobby.get_node("%CodeInput").text_changed.emit("ABCDEFGH")
	lobby.get_node("%JoinRoom").pressed.emit()
	transport.deliver()
	check(lobby.get_node("%Status").text.contains("no room"), "an unknown code is explained: " + lobby.get_node("%Status").text)
	close_lobby(lobby)

	lobby = open_lobby(provider)
	lobby.get_node("%FindMatch").pressed.emit()
	transport.deliver()
	check(server._matchmaker._queue == [1] and lobby.get_node("%Status").text.contains("Looking"), "the player waits in the queue")
	lobby.get_node("%Back").pressed.emit()
	check(server._matchmaker._queue.is_empty() and not lobby.visible, "cancelling leaves the queue")
	close_lobby(lobby)

	var login := TestLogin.new()
	lobby = open_lobby(provider, login)
	lobby.get_node("%FindMatch").pressed.emit()
	check(lobby.get_node("%Status").text.contains("Log in") and not provider.is_open(), "playing online needs a login when accounts are installed")
	close_lobby(lobby)
	login.free()
	provider.queue_free()
	server.queue_free()
	await process_frame
