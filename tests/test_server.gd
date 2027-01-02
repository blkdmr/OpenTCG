extends SceneTree
## Starts the real server process and plays over real WebSockets with two client
## processes. The client processes run this same script with the "client" argument.

const PORT: int = 17777
const TIMEOUT_MS: int = 50000

var failed: int = 0
var checks: int = 0
var pids: Array = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.has("client"):
		_client.call_deferred(arguments)
	else:
		_run.call_deferred()

func _start(arguments: Array) -> int:
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://")] + arguments)
	pids.append(pid)
	return pid

func _run() -> void:
	# Guests only, whatever is installed next to the supplied modules.
	var directory := ProjectSettings.globalize_path("user://test-server-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(directory)
	_start(["--script", "tests/test_server.gd", "--", "client", "server"])
	for mode in ["queue", "room"]:
		var files: Array = []
		var clients: Array = []
		var code_file := directory.path_join("code")
		for seat in range(2):
			files.append(directory.path_join("%s-%d" % [mode, seat]))
			clients.append(_start(["--script", "tests/test_server.gd", "--", "client", mode, str(seat), files[seat], code_file]))
		var deadline := Time.get_ticks_msec() + TIMEOUT_MS
		while Time.get_ticks_msec() < deadline and clients.any(func(pid: int) -> bool: return OS.is_process_running(pid)):
			await create_timer(0.1).timeout
		var results: Array = []
		for file in files:
			results.append(FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else "no result")
			DirAccess.remove_absolute(file)
		check(results[0].begins_with("finished ") and results[0] == results[1], "%s: both processes agree on the result: %s" % [mode, results])
		if FileAccess.file_exists(code_file):
			DirAccess.remove_absolute(code_file)
	DirAccess.remove_absolute(directory)
	for pid in pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	print("SERVER: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

func _client(arguments: PackedStringArray) -> void:
	if arguments[1] == "server":
		await _serve()
		return
	var mode := arguments[1]
	var seat := int(arguments[2])
	var installed := ClientModules.discover()
	var rules: RulesModule = installed.modules.rules
	var definitions := CardCatalog.load_definitions(rules)
	var config: MatchConfig = load("res://data/match_config.tres")
	var session := MatchSession.new()
	session.rules_id = "%s %s" % [rules.id, rules.version]
	root.add_child(session)
	var library: DeckStore = installed.modules.decks.create_library()
	library.save_path = ""
	library.load_decks(definitions, config.starting_hand)
	var provider: MultiplayerProvider = installed.modules.online.create_provider()
	provider.url = "ws://127.0.0.1:%d" % PORT
	root.add_child(provider)
	var lobby: OnlineLobby = installed.modules.online.create_lobby()
	root.add_child(lobby)
	await create_timer(1.5).timeout # Time for the server to start.
	lobby.setup(provider, session, library, config, null)
	if mode == "queue":
		lobby.get_node("%FindMatch").pressed.emit()
	elif seat == 0:
		lobby.get_node("%CreateRoom").pressed.emit()
		while lobby.get_node("%RoomCode").text == "":
			await process_frame
		FileAccess.open(arguments[4], FileAccess.WRITE).store_string(lobby.get_node("%RoomCode").text)
	else:
		while not FileAccess.file_exists(arguments[4]) or FileAccess.get_file_as_string(arguments[4]).length() != 8:
			await process_frame
		lobby.get_node("%ChooseJoin").pressed.emit()
		lobby.get_node("%CodeInput").text = FileAccess.get_file_as_string(arguments[4])
		lobby.get_node("%CodeInput").text_changed.emit("")
		lobby.get_node("%JoinRoom").pressed.emit()
	var deadline := Time.get_ticks_msec() + TIMEOUT_MS - 5000
	while Time.get_ticks_msec() < deadline and (session.view.is_empty() or session.view.winner == -1):
		if not session.available_actions.is_empty():
			var actions := session.available_actions.filter(func(action: Dictionary) -> bool: return action.type != "advance")
			session.submit_action(actions[0])
		await process_frame
	var result: String = "no winner: " + lobby.get_node("%Status").text
	if not session.view.is_empty() and session.view.winner != -1:
		result = "finished winner=%d revision=%d" % [session.view.winner, session.revision]
	FileAccess.open(arguments[3], FileAccess.WRITE).store_string(result)
	session.close()
	lobby.close()
	for module in installed.modules.values() + installed.extras:
		module.free()
	quit()

## The real server on its real transport, without an accounts module.
func _serve() -> void:
	var discovered := ServerModules.discover()
	if discovered.modules.has("accounts"):
		discovered.modules.accounts.free()
		discovered.modules.erase("accounts")
	discovered.errors.erase("accounts")
	var server := GameServer.new()
	root.add_child(server)
	var error := server.start(discovered, CardCatalog.load_definitions(discovered.modules.rules), load("res://data/match_config.tres"), PORT)
	if error != "":
		push_error(error)
		quit(1)
		return
	await create_timer(TIMEOUT_MS * 2 / 1000.0).timeout
	quit()
