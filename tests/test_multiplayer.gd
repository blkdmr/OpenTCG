extends SceneTree

const MatchRules = preload("res://modules/rules/match_rules.gd")
const DeckLibrary = preload("res://modules/decks/deck_library.gd")
const MatchLobby = preload("res://modules/online/lobby.gd")

const SimulatedProvider = preload("res://tests/simulated_provider.gd")

var failed: int = 0
var checks: int = 0
var definitions: Dictionary = {}
var config := MatchConfig.new()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for file_name in DirAccess.get_files_at("res://data/cards"):
		var name := file_name.get_basename()
		definitions[name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/%s.json" % name))
	check(test_requests(), "remote request tests complete")
	check(test_timeouts(), "timeout tests complete")
	check(test_complete_match(), "complete simulated match finishes")
	check(test_ability_matches(), "matches with keywords and effects finish")
	check(await test_lobby_board(), "lobby and shared online board tests complete")
	check(await test_lobby_errors(), "lobby rejection tests complete")
	check(await test_provider_configuration(), "SDK configuration tests complete")
	await process_frame
	print("MULTIPLAYER: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

func network() -> Array:
	var host := SimulatedProvider.new()
	var guest := SimulatedProvider.new()
	host.local_id = 41
	guest.local_id = 907
	guest.rooms = host.rooms
	root.add_child(host)
	root.add_child(guest)
	host.create_room("ABCDEFGH")
	host.join_room("ABCDEFGH")
	guest.join_room("ABCDEFGH")
	return [host, guest]

func sessions(providers: Array, match_id: String, match_seed: int = 3, decks: Array = [{}, {}]) -> Array:
	var host := MatchSession.new()
	host.create_rules = MatchRules.new
	var guest := MatchSession.new()
	guest.create_rules = MatchRules.new
	root.add_child(host)
	root.add_child(guest)
	guest.start_client(providers[1], definitions, config, match_id)
	host.start_host(providers[0], definitions, match_seed, config, decks, match_id)
	return [host, guest]

func deliver(providers: Array) -> void:
	for round in range(20):
		var count := 0
		for provider in providers:
			while not provider.inbox.is_empty():
				count += 1
				var packet: Dictionary = provider.inbox.pop_front()
				provider.message_received.emit(packet.sender, packet.data)
		if count == 0:
			return
	check(false, "message exchange terminates")

func cleanup(peers: Array, providers: Array) -> void:
	for peer in peers:
		peer.close()
		peer.queue_free()
	for provider in providers:
		provider.queue_free()

func test_requests() -> bool:
	var providers := network()
	var peers := sessions(providers, "request-test")
	var host: MatchSession = peers[0]
	var guest: MatchSession = peers[1]
	check(not host.input_enabled and not guest.input_enabled, "input waits for initial acknowledgement")
	deliver(providers)
	check(host._started and guest._started and not host.input_enabled and not guest.input_enabled, "both peers acknowledge the initial dice view before gameplay")
	check(host.view.opening_rolls == guest.view.opening_rolls and host.view.active_player == guest.view.active_player, "both peers agree on the dice and first player")
	check(not guest.submit_action({"type": "end"}), "guest cannot act during the dice reveal")
	host._process(MatchSession.OPENING_DURATION)
	deliver(providers)
	check(host.input_enabled and guest.input_enabled, "authority completes the shared dice reveal")
	check(guest._turn_manager == null and guest._opponent == null and guest._projection == null, "client owns no authority, AI or rule IDs")
	check(host._opponent == null and host._ai_timer == null, "online host runs no AI")
	check(host.submit_action({"type": "end"}), "host uses the common action entry point")
	deliver(providers)
	check(guest.submit_action({"type": "end"}), "guest sends intent to host")
	check(not guest.input_enabled and guest.available_actions.is_empty(), "one pending request blocks further client input")
	check(not guest.submit_action({"type": "end"}), "second pending action is rejected locally")
	var duplicate: Dictionary = providers[0].inbox[0].duplicate(true)
	providers[0].inbox.append(duplicate)
	deliver(providers)
	check(host.revision == 3 and guest.revision == 3 and host.view.turn == 3, "duplicate request applies exactly once")
	var rejected: Array = []
	guest.action_rejected.connect(func(reason: String) -> void: rejected.append(reason))
	guest._next_request = 2
	var stale := MatchProtocol.encode_message("action", "request-test", 2, 1, {"action": {"type": "end"}})
	providers[0].inbox.append({"sender": 907, "data": stale})
	deliver(providers)
	check(host.revision == 3 and guest.revision == 3 and rejected.size() == 1, "stale revision rejects and restores the current view")
	var forged := MatchProtocol.encode_message("surrender", "request-test", 3, 3, {})
	host._receive_message(999, forged)
	host._receive_message(907, MatchProtocol.encode_message("surrender", "another-match", 3, 3, {}))
	var malformed := {"version": MatchProtocol.VERSION, "type": "surrender", "match_id": "request-test", "request_id": "3", "revision": 3, "payload": {}}
	host._receive_message(907, var_to_bytes(malformed))
	check(host.revision == 3 and host.view.winner == -1, "unknown sender, wrong match and malformed requests cannot invoke rules")
	guest._next_request = 3
	host._receive_message(907, MatchProtocol.encode_message("action", "request-test", 3, 3, {"action": {"type": "play", "card": MatchProtocol.FIRST_TOKEN, "target": -1}}))
	deliver(providers)
	check(host.revision == 3 and rejected.size() == 2, "unrecognized tokens reject without applying costs")
	var finished: Array = []
	host.match_finished.connect(func(winner: int) -> void: finished.append(winner))
	guest.match_finished.connect(func(winner: int) -> void: finished.append(winner))
	guest.surrender()
	deliver(providers)
	check(host.view.winner == 0 and guest.view.winner == 0 and finished == [0, 0], "remote surrender produces one shared result")
	host._receive_message(907, providers[1].sent.back())
	deliver(providers)
	check(finished.size() == 2 and not host.input_enabled and not guest.input_enabled, "replayed finish cannot resolve or signal twice")
	check(not MatchProtocol.is_valid_deck({"resource": 1.5}) and not MatchProtocol.is_valid_deck({"resource": -1}), "network deck quantities must be positive integers")
	check(MatchProtocol.encode_message("surrender", "request-test", 4, 3, {"extra": true}).is_empty(), "unexpected payload fields reject")
	cleanup(peers, providers)
	providers = network()
	peers = sessions(providers, "guest-first-test", 1)
	host = peers[0]
	guest = peers[1]
	deliver(providers)
	host._process(MatchSession.OPENING_DURATION)
	deliver(providers)
	check(guest.view.active_player == 1 and guest.view.opening_rolls[1] > guest.view.opening_rolls[0], "guest can win the opening roll")
	check(not guest.available_actions.is_empty() and host.available_actions.is_empty(), "guest winner receives the first legal actions")
	check(guest.submit_action({"type": "end"}), "guest can take the first turn through the host validator")
	deliver(providers)
	check(host.view.active_player == 0 and not host.available_actions.is_empty(), "host receives the next turn after a guest opening")
	cleanup(peers, providers)
	return true

func test_provider_configuration() -> bool:
	var runtime := root.get_node("GDSync")
	check(runtime.get_script() == null and runtime.get_child_count() == 0, "regressions leave the SDK autoload inert")
	var provider = load("res://modules/online/gdsync_provider.tscn").instantiate()
	root.add_child(provider)
	var key_store = load("res://addons/GD-Sync/Scripts/KeyStore.gd")
	if not key_store.has_keys():
		var errors: Array = []
		provider.interrupted.connect(func(reason: String) -> void: errors.append(reason))
		provider.connect_service()
		await process_frame
		check(errors.size() == 1, "missing service keys report a configuration error")
	check(runtime.get_script() == null and runtime.get_child_count() == 0, "configuration checks do not initialize SDK controllers")
	provider.close()
	provider.queue_free()
	await process_frame
	return true

func test_timeouts() -> bool:
	var providers := network()
	providers[0].drop_messages = true
	var peers := sessions(providers, "timeout-test")
	var host: MatchSession = peers[0]
	var guest: MatchSession = peers[1]
	providers[0].drop_messages = false
	host._process(15.1)
	deliver(providers)
	check(host.view.opening and guest.view.opening, "resending startup preserves the opening dice")
	host._process(MatchSession.OPENING_DURATION)
	deliver(providers)
	check(host.input_enabled and guest.input_enabled, "initial snapshot can be resent before interruption")
	providers[1].drop_messages = true
	guest.surrender()
	var late: PackedByteArray = providers[1].sent.back()
	check(guest._pending_request == 1, "lost response leaves one pending request")
	guest._elapsed = 8.0
	host._publish()
	deliver(providers)
	check(guest._pending_request == 1 and guest._elapsed == 8.0, "unrelated snapshots do not reset a pending request timeout")
	providers[1].drop_messages = false
	guest._process(15.1)
	deliver(providers)
	check(guest._pending_request == 0 and guest.view.winner == -1, "resynchronization recovers a lost request without inventing a move")
	host._receive_message(907, late)
	deliver(providers)
	check(host.view.winner == -1 and host.revision == 1, "late cancelled intent cannot apply after resynchronization")
	var interruptions: Array = []
	guest.match_interrupted.connect(func(reason: String) -> void: interruptions.append(reason))
	providers[1].drop_messages = true
	guest.surrender()
	guest._process(15.1)
	guest._process(15.1)
	check(interruptions.size() == 1 and not guest.input_enabled, "15+15 seconds without response interrupts")
	providers[0].host_id = 907
	host._check_members()
	check(not host.input_enabled and host._opponent == null, "host change interrupts without an AI fallback")
	cleanup(peers, providers)
	return true

func test_complete_match() -> bool:
	var providers := network()
	var peers := sessions(providers, "complete-test")
	var host: MatchSession = peers[0]
	var reference := MatchRules.new()
	reference.start(definitions, 3, config)
	deliver(providers)
	host._process(MatchSession.OPENING_DURATION)
	deliver(providers)
	for step in range(1000):
		if host.view.winner != -1:
			break
		var player: int = reference.state.active_player
		var peer: MatchSession = peers[player]
		var legal := reference.get_legal_actions()
		var index := 0
		while legal[index].type == "advance":
			index += 1
		check(peer.submit_action(peer.available_actions[index]), "legal local/remote input submits")
		reference.apply_action(player, legal[index])
		deliver(providers)
		check(reference.state.players == host._turn_manager.rules.state.players and reference.state.cards == host._turn_manager.rules.state.cards, "local and remote paths produce identical rule transitions")
	check(host.view.winner != -1 and peers[1].view.winner == host.view.winner, "two simulated peers complete the same match")
	for data in providers[0].sent:
		var message := MatchProtocol.decode_message(data)
		if message.payload.has("view"):
			var snapshot: Dictionary = message.payload.view
			check(snapshot.players[0].hand.is_empty() and not snapshot.players[0].has("deck") and not snapshot.has("seed"), "all host snapshots preserve guest privacy")
	cleanup(peers, providers)
	return true

## Both seats play every card, including friendly targets and summoned units.
func test_ability_matches() -> bool:
	var deck := {}
	for card_name in definitions:
		deck[card_name] = 8 if card_name == "resource" else 1
	var friendly := [0, 0]
	for match_seed in range(8):
		var providers := network()
		var peers := sessions(providers, "ability-test-%d" % match_seed, match_seed, [deck, deck])
		var host: MatchSession = peers[0]
		deliver(providers)
		host._process(MatchSession.OPENING_DURATION)
		deliver(providers)
		var rng := RandomNumberGenerator.new()
		rng.seed = match_seed
		for step in range(1000):
			if host.view.winner != -1:
				break
			var player: int = host.view.active_player
			var peer: MatchSession = peers[player]
			var actions: Array = peer.available_actions.filter(func(action: Dictionary) -> bool: return action.type != "end")
			var action: Dictionary = actions[rng.randi_range(0, actions.size() - 1)]
			if action.get("target", -1) != -1 and peer.view.cards[action.target].owner == player:
				friendly[player] += 1
			check(peer.submit_action(action), "ability input submits")
			deliver(providers)
			check(peers[1].view.revision == host.view.revision and peers[1].input_enabled == (host.view.winner == -1), "the guest accepts every snapshot")
		check(host.view.winner != -1 and peers[1].view.winner == host.view.winner, "both peers finish the ability match")
		for data in providers[0].sent:
			var message := MatchProtocol.decode_message(data)
			if message.payload.has("view"):
				check(message.payload.view.players[0].hand.is_empty() and message.payload.view.cards.keys().all(func(id: int) -> bool: return id >= MatchProtocol.FIRST_TOKEN), "ability snapshots stay private")
		cleanup(peers, providers)
	check(friendly[0] > 0 and friendly[1] > 0, "both seats chose friendly targets")
	return true

func test_lobby_board() -> bool:
	var main = load("res://game/board/main.tscn").instantiate()
	main.deck_save_path = "user://test-online-board-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	main._on_new_game_pressed()
	main._on_end_turn_pressed()
	var host_provider := SimulatedProvider.new()
	var guest_provider := SimulatedProvider.new()
	host_provider.local_id = 41
	guest_provider.local_id = 907
	guest_provider.rooms = host_provider.rooms
	host_provider.collisions_remaining = 2
	root.add_child(host_provider)
	main.open_online(guest_provider)
	check(main.session.view.is_empty() and main.session._opponent == null, "AI to lobby releases authority and pending AI waits")
	var host_session := MatchSession.new()
	host_session.create_rules = MatchRules.new
	root.add_child(host_session)
	host_session.rules_id = main.session.rules_id
	var host_lobby: MatchLobby = load("res://modules/online/lobby.tscn").instantiate()
	root.add_child(host_lobby)
	var library := DeckLibrary.new()
	library.save_path = "user://test-online-host-%d.json" % OS.get_process_id()
	library.load_decks(definitions, config.starting_hand)
	library.decks.append({"name": "Host deck", "cards": {"bolt": 6}})
	main.deck_library.decks.append({"name": "Guest deck", "cards": {"resource": 8}})
	main.deck_library.decks.append({"name": "Draft", "cards": {}})
	host_lobby.setup(host_provider, host_session, library, config)
	check(host_lobby.get_node("%CreateRoom").is_visible_in_tree() and host_lobby.get_node("%ChooseJoin").is_visible_in_tree(), "online entry presents separate host and join paths")
	check(not host_lobby.get_node("%CodeInput").is_visible_in_tree() and not host_lobby.get_node("%DeckChoice").is_visible_in_tree() and not host_lobby.get_node("%Ready").is_visible_in_tree(), "entry hides controls for later lobby steps")
	host_lobby.get_node("%CreateRoom").pressed.emit()
	check(host_lobby.get_node("%CreateRoom").disabled and host_lobby.get_node("%JoinRoom").disabled and host_lobby.get_node("%DeckChoice").disabled, "connecting blocks room and deck changes")
	check(root.gui_get_focus_owner() == host_lobby.get_node("%Back"), "connecting leaves keyboard focus on cancellation")
	for frame in range(3):
		await process_frame
	check(host_provider.creation_attempts == 3 and host_provider.members == [41], "collision retries stop at three candidates and creator joins immediately")
	check(host_provider.room_code.length() == 8, "room code has eight characters")
	for letter in host_provider.room_code:
		check(MatchLobby.CODE_ALPHABET.contains(letter), "room code uses unambiguous characters")
	check(host_lobby.get_node("%RoomCode").is_visible_in_tree() and not host_lobby.get_node("%CodeInput").is_visible_in_tree(), "host sees the invitation code without a join form")
	check(not host_lobby.get_node("%DeckChoice").disabled and host_lobby.get_node("%Ready").disabled and host_lobby.get_node("%StartMatch").disabled, "host can choose a deck while waiting but cannot ready or start alone")
	main._lobby.get_node("%ChooseJoin").pressed.emit()
	check(main._lobby.get_node("%CodeInput").editable and main._lobby.get_node("%JoinRoom").disabled, "join path initially enables only code entry")
	check(not main._lobby.get_node("%CreateRoom").is_visible_in_tree() and not main._lobby.get_node("%DeckChoice").is_visible_in_tree(), "join path hides hosting and deck controls")
	check(root.gui_get_focus_owner() == main._lobby.get_node("%CodeInput"), "join path focuses code entry")
	main._lobby.get_node("%Back").pressed.emit()
	check(main._lobby.get_node("%CreateRoom").is_visible_in_tree() and guest_provider.members.is_empty(), "back returns to path selection without connecting")
	check(root.gui_get_focus_owner() == main._lobby.get_node("%CreateRoom"), "back restores path-selection focus")
	main._lobby.get_node("%ChooseJoin").pressed.emit()
	var code_input: LineEdit = main._lobby.get_node("%CodeInput")
	for code in ["ABC", "INVALID!"]:
		code_input.text = code
		code_input.text_changed.emit(code)
		check(main._lobby.get_node("%JoinRoom").disabled, "incomplete or invalid codes cannot start a connection")
	code_input.text = host_provider.room_code.to_lower()
	code_input.text_changed.emit(code_input.text)
	check(not main._lobby.get_node("%JoinRoom").disabled, "a valid lowercase room code enables joining")
	code_input.text_submitted.emit(code_input.text)
	check(not code_input.editable and not code_input.is_visible_in_tree() and main._lobby.get_node("%JoinRoom").disabled, "submitting the code locks the join form during connection")
	for frame in range(3):
		await process_frame
	var providers := [host_provider, guest_provider]
	deliver(providers)
	check(host_lobby._compatible and main._lobby._deck_accepted, "matching catalog and configuration admit the guest deck")
	check(main._lobby.get_node("%DeckChoice").is_visible_in_tree() and not main._lobby.get_node("%Ready").disabled, "admitted guest can choose a deck and confirm readiness")
	check(not main._lobby.get_node("%StartMatch").is_visible_in_tree(), "guest never sees the host's start control")
	main._lobby.select_deck(2)
	deliver(providers)
	check(not main._lobby._deck_accepted and not host_lobby.can_start, "invalid draft blocks Ready without closing the room")
	main._lobby.select_deck(0)
	deliver(providers)
	for packet in host_provider.sent:
		check(MatchProtocol.decode_message(packet).type != "deck", "host never sends its hidden deck composition to the guest")
	host_lobby.toggle_ready()
	main._lobby.toggle_ready()
	deliver(providers)
	check(host_lobby.can_start, "host may start after both participants confirm Ready")
	check(not host_lobby.get_node("%StartMatch").disabled and host_lobby.get_node("%DeckChoice").disabled and main._lobby.get_node("%DeckChoice").disabled, "both Ready confirmations unlock host start and lock confirmed decks")
	main._lobby.get_node("%Ready").pressed.emit()
	deliver(providers)
	check(not main._lobby.get_node("%DeckChoice").disabled and host_lobby.get_node("%StartMatch").disabled, "cancelling Ready unlocks deck selection and blocks starting")
	main._lobby.get_node("%Ready").pressed.emit()
	deliver(providers)
	main._lobby.select_deck(1)
	deliver(providers)
	check(not host_lobby.can_start and not host_lobby.ready_players[1], "changing the guest deck cancels Ready")
	host_lobby.select_deck(1)
	check(not host_lobby.ready_players[0], "changing the host deck cancels its Ready")
	deliver(providers)
	host_lobby.toggle_ready()
	main._lobby.toggle_ready()
	deliver(providers)
	host_lobby.start_match()
	deliver(providers)
	check(main.get_node("%DiceRoll").visible and main.session.view.opening and not main.session.input_enabled, "online board reveals dice before enabling actions")
	check(main.session.view.opening_rolls == host_session.view.opening_rolls, "the guest displays the host's public dice results")
	check(main.get_node("%DiceRoll").get_node("%PlayerRoll").text == str(host_session.view.opening_rolls[1]) and main.get_node("%DiceRoll").get_node("%OpponentRoll").text == str(host_session.view.opening_rolls[0]), "guest dice labels use the local perspective")
	host_session._process(MatchSession.OPENING_DURATION)
	deliver(providers)
	check(not host_provider.rooms[host_provider.room_code].open, "admission closes before the match")
	check(main.match_active and main.session.role == MatchSession.Role.ONLINE_CLIENT and main.session.input_enabled, "lobby hands the client to the existing board and session")
	check(main.session._turn_manager == null and main.session._opponent == null, "online board has no client rules or AI")
	for card in host_session._turn_manager.rules.state.cards.values():
		check(card.name == ("bolt" if card.owner == 0 else "resource"), "both custom lobby decks reach authoritative initialization")
	check(main.get_node("PlayerHand").get_card_count() == 5 + int(main.session.view.active_player == 1) and not main.get_node("%RestartButton").visible, "client hand occupies the bottom and the dice winner receives the first draw")
	if host_session.view.active_player == 0:
		host_session.submit_action({"type": "end"})
		deliver(providers)
	check(not main.get_node("%EndTurnButton").disabled, "remote snapshot enables the second seat controls")
	main._open_pause_menu()
	check(not paused and main.get_node("%PauseMenu").visible, "online pause blocks only local interaction")
	var revision := host_session.revision
	main._perform({"type": "end"})
	check(host_session.revision == revision and guest_provider.inbox.is_empty(), "online menu blocks underlying match actions")
	host_session.surrender()
	deliver(providers)
	check(main.get_node("%ResultTitle").text == "Victory!" and not main.get_node("%PauseMenu").visible, "online result arrives while local menu is open")
	guest_provider.interrupted.emit("Service lost after the match.")
	check(main.get_node("%ResultTitle").text == "Victory!", "disconnect after completion preserves the final result")
	main._show_menu()
	DirAccess.remove_absolute(library.save_path)
	DirAccess.remove_absolute(main.deck_library.save_path)
	main._on_new_game_pressed()
	check(main.session.role == MatchSession.Role.OFFLINE_AI and main.session._opponent != null and main.session._provider == null, "online to AI restores offline play without a provider")
	main._show_menu()
	host_session.close()
	host_lobby.close()
	host_session.queue_free()
	host_lobby.queue_free()
	host_provider.queue_free()
	main.queue_free()
	await process_frame
	return true

func test_lobby_errors() -> bool:
	for mismatch in ["none", "config", "rules"]:
		var providers := network()
		var peers: Array = []
		var lobbies: Array = []
		for seat in range(2):
			var peer := MatchSession.new()
			peer.create_rules = MatchRules.new
			root.add_child(peer)
			peers.append(peer)
			var lobby: MatchLobby = load("res://modules/online/lobby.tscn").instantiate()
			root.add_child(lobby)
			lobbies.append(lobby)
			var library := DeckLibrary.new()
			library.save_path = "user://test-lobby-error-%d-%d.json" % [OS.get_process_id(), seat]
			library.load_decks(definitions, config.starting_hand)
			var settings := MatchConfig.new()
			if mismatch == "config":
				settings.starting_life += seat
			elif mismatch == "rules":
				peer.rules_id = "rules %d" % seat
			lobby.setup(providers[seat], peer, library, settings)
		for provider in providers:
			provider.room_joined.emit("ABCDEFGH")
		deliver(providers)
		if mismatch == "none":
			check(lobbies[0]._compatible and lobbies[1]._compatible, "the same configuration and rules are compatible")
		else:
			check(lobbies[0]._provider == null or lobbies[1]._provider == null, "%s mismatch closes admission instead of starting" % mismatch)
		check(not peers[0]._active and not peers[1]._active, "incompatible peers cannot initialize a match")
		for lobby in lobbies:
			lobby.close()
			lobby.queue_free()
		cleanup(peers, providers)
		await process_frame
	var provider := SimulatedProvider.new()
	provider.local_id = 41
	provider.collisions_remaining = 3
	root.add_child(provider)
	var session := MatchSession.new()
	session.create_rules = MatchRules.new
	root.add_child(session)
	var failed_lobby: MatchLobby = load("res://modules/online/lobby.tscn").instantiate()
	root.add_child(failed_lobby)
	var library := DeckLibrary.new()
	library.save_path = "user://test-lobby-collision-%d.json" % OS.get_process_id()
	library.load_decks(definitions, config.starting_hand)
	failed_lobby.setup(provider, session, library, config)
	failed_lobby.create_room()
	for frame in range(3):
		await process_frame
	check(provider.creation_attempts == 3 and failed_lobby._provider == null and session.view.is_empty(), "three room collisions stop creation without starting a match")
	check(not failed_lobby.get_node("%Choice").visible and not failed_lobby.get_node("%JoinForm").visible and not failed_lobby.get_node("%MatchActions").visible, "failed connection hides room setup and match controls")
	check(root.gui_get_focus_owner() == failed_lobby.get_node("%Back"), "failed connection focuses the return action")
	failed_lobby.close()
	failed_lobby.queue_free()
	session.queue_free()
	provider.queue_free()
	return true
