extends SceneTree

var main: Control
var provider: Node
var room_file: String
var scenario: String
var role: String
var cloud: bool = false
var done: bool = false
var ready_sent: bool = false
var room_written: bool = false
var started_written: bool = false
var received_bytes: int = 0
var received_messages: int = 0
var failed: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("Use scripts/test-gdsync.py to run the two-instance SDK tests.")
		quit(1)
		return
	role = args[0]
	room_file = args[1]
	scenario = args[2]
	cloud = "--cloud" in args
	if not cloud:
		OS.set_environment("GDSYNC_PUBLIC_KEY", "local-test-public")
		OS.set_environment("GDSYNC_PRIVATE_KEY", "local-test-private")
	main = load("res://game/board/main.tscn").instantiate()
	main.deck_library.save_path = "user://test-gdsync-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	var sync := root.get_node("GDSync")
	check(sync.get_script() == null and sync.get_child_count() == 0, "offline menu leaves GD-Sync inert")
	main.computer_delay = 0.01
	main._on_new_game_pressed()
	main._on_end_turn_pressed()
	provider = load("res://game/multiplayer/providers/gdsync_provider.tscn").instantiate()
	provider._local_test = not cloud
	main.open_online(provider)
	provider.message_received.connect(_on_message)
	provider.interrupted.connect(_on_provider_error)
	main.session.match_finished.connect(_on_finished)
	main.session.match_interrupted.connect(_on_interrupted)
	create_timer(60.0).timeout.connect(_on_deadline)
	if role == "host":
		main._lobby.create_room()
	else:
		main._lobby.join_room(FileAccess.get_file_as_string(room_file).strip_edges())

func _process(_delta: float) -> bool:
	if done or main == null or provider == null:
		return false
	if role == "late" and main._lobby._provider == null:
		check(not main.match_active and main.session.view.is_empty(), "late admission cannot receive match state")
		_complete(-1, false)
		return false
	if role != "late" and main._lobby._provider == null and not main.match_active and not started_written:
		check(false, "Lobby failed: " + main._lobby.get_node("%Status").text)
		_complete(-1, false)
		return false
	if role == "host" and not provider.room_code.is_empty() and not room_written:
		var file := FileAccess.open(room_file, FileAccess.WRITE)
		file.store_string(provider.room_code)
		file.close()
		room_written = true
		print("GD-SYNC ROOM READY")
	if main._lobby._provider != null and main._lobby._compatible:
		if not ready_sent and not main._lobby.get_node("%Ready").disabled:
			ready_sent = true
			main._lobby.toggle_ready()
		if role == "host" and main._lobby.can_start:
			main._lobby.start_match()
	if not main.match_active or not main.session.input_enabled:
		return false
	if not started_written:
		started_written = true
		check(provider._endpoint.get_path() == NodePath("/root/GDSync/OpenTCGProtocol"), "SDK receiver has a stable path")
		check(provider.members.size() == 2, "SDK reports two admitted peers")
		print("GD-SYNC MATCH STARTED ", role)
		if role == "host":
			var file := FileAccess.open(room_file + ".started", FileAccess.WRITE)
			file.close()
	if scenario == "late" and not FileAccess.file_exists(room_file + ".late_done"):
		return false
	if scenario == "disconnect" and role == "join" and main.session.revision >= 2:
		_complete(-1, false)
		return false
	if scenario == "surrender" and role == "join":
		main.session.surrender()
		return false
	var view: Dictionary = main.session.view
	if view.active_player != main.session.local_player:
		return false
	var actions: Array = main.session.available_actions
	for action in actions:
		if action.type in ["play", "attack"]:
			main.session.submit_action(action)
			return false
	if view.phase == "main":
		for token in view.players[main.session.local_player].board:
			if view.cards[token].ready:
				main.session.submit_action({"type": "advance"})
				return false
	main.session.submit_action({"type": "end"})
	return false

func _on_message(sender_id: int, data: PackedByteArray) -> void:
	received_messages += 1
	received_bytes += data.size()
	check(provider.members.has(sender_id) and sender_id != provider.local_id, "SDK identifies the remote sender")
	check(not MatchProtocol.decode_message(data).is_empty(), "SDK preserves application message bytes")

func _on_provider_error(reason: String) -> void:
	if done or role == "late" or (scenario == "disconnect" and role == "host"):
		return
	check(false, "GD-Sync provider failed: " + reason)
	_complete(-1, false)

func _on_finished(winner: int) -> void:
	if scenario == "surrender":
		check(winner == 0, "guest surrender awards the host the match")
	check(main.get_node("%ResultScreen").visible, "shared board displays the remote result")
	_complete(winner, false)

func _on_interrupted(_reason: String) -> void:
	check(scenario == "disconnect" and role == "host", "only the deliberate disconnect interrupts a match")
	check(main.session.view.winner == -1, "interruption does not manufacture a winner")
	check(main.get_node("%ResultTitle").text == "Match interrupted", "shared board displays interruption")
	_complete(-1, true)

func _on_deadline() -> void:
	if done:
		return
	check(false, "GD-Sync scenario timed out: %s / %s; status %s; members %s; messages %d" % [role, scenario, main._lobby.get_node("%Status").text, provider.members, received_messages])
	_complete(-1, true)

func _complete(winner: int, interrupted: bool) -> void:
	if done:
		return
	done = true
	var revision: int = main.session.revision
	await create_timer(0.3).timeout
	main._show_menu()
	var cancelled = load("res://game/multiplayer/providers/gdsync_provider.tscn").instantiate()
	cancelled._local_test = not cloud
	main.open_online(cancelled)
	main._lobby.create_room()
	main._show_menu()
	await process_frame
	await process_frame
	var sync := root.get_node("GDSync")
	check(sync.get_script() == null and sync.get_child_count() == 0, "leaving releases SDK controllers and pending callbacks")
	main._on_new_game_pressed()
	check(main.session.role == MatchSession.Role.OFFLINE_AI and main.session._provider == null, "offline AI works after SDK shutdown")
	main._show_menu()
	var file := FileAccess.open(room_file + "." + role + ".result", FileAccess.WRITE)
	file.store_string(JSON.stringify({"winner": winner, "revision": revision, "interrupted": interrupted, "received_messages": received_messages, "application_bytes": received_bytes}))
	file.close()
	main.queue_free()
	await process_frame
	print("GD-SYNC TEST: ", role, " ", scenario, " ", failed, " failures")
	quit(1 if failed else 0)
