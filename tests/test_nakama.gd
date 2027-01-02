extends SceneTree

## End-to-end check of the profile module against a running Nakama server with the
## OpenTCG module. Needs the Nakama SDK; not part of the offline regressions.

const Provider = preload("res://modules/profile/nakama_profile_provider.gd")
const Accounts = preload("res://modules/profile/server/nakama_accounts.gd")

var failed: int = 0
var checks: int = 0
var session_path: String = "user://test-nakama-%d.cfg" % OS.get_process_id()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func provider() -> Node:
	var result := Provider.new()
	result.session_path = session_path
	root.add_child(result)
	return result

func _run() -> void:
	var email := "test%d@example.com" % Time.get_ticks_usec()
	var username := "tester%d" % (Time.get_unix_time_from_system() as int)
	var first := provider()
	var result: Dictionary = await first.restore_session()
	check(not result.ok and result.error == "", "there is no saved session yet")
	result = await first.log_in(email, "password123")
	check(not result.ok and not first.is_logged_in(), "unknown accounts cannot log in: " + result.error)
	result = await first.register(email, "password123", username)
	check(result.ok and first.is_logged_in(), "registration logs in: " + result.error)
	result = await first.fetch_profile()
	check(result.ok and result.data.username == username and result.data.created_at > 0, "the server creates the profile: %s" % [result])
	var created = result.data.get("created_at") if result.ok else 0
	result = await first.fetch_profile()
	check(result.ok and result.data.created_at == created, "the profile is created once")
	result = await first.load_decks()
	check(result.ok and result.data == null, "a new account has no decks: %s" % [result])

	var decks := {"decks": [{"name": "Cloud \"deck\" é", "cards": {"soldier": 4, "bolt": 2}}], "active_deck": 0}
	result = await first.save_decks(decks)
	check(result.ok, "decks are saved: " + result.error)
	for invalid in [{"decks": [], "active_deck": 0}, {"decks": decks.decks, "active_deck": 1}, {"decks": [{"name": "x", "cards": {"soldier": -1}}], "active_deck": 0}, {"decks": [{"name": "x".repeat(70000), "cards": {}}], "active_deck": 0}]:
		result = await first.save_decks(invalid)
		check(not result.ok and result.error != "", "the server refuses invalid decks")

	# A second provider stands for the next launch of the game.
	var second := provider()
	result = await second.restore_session()
	check(result.ok and second.is_logged_in(), "the saved session is restored: " + result.error)
	result = await second.load_decks()
	var installed := ClientModules.discover()
	var library: DeckStore = installed.modules.decks.create_library()
	for module in installed.modules.values() + installed.extras:
		module.free()
	check(result.ok and library.apply_data(result.data) == "" and library.to_data() == decks, "decks round trip unchanged: %s" % [result])

	# A modified client calls the storage API directly, bypassing the module.
	var object: Object = load(Provider.SDK + "api/NakamaWriteStorageObject.gd").new("opentcg", "decks", 1, 1, "{\"forged\": true}", "")
	var response = await second._client.write_storage_objects_async(second._session, [object])
	check(response.is_exception(), "clients cannot overwrite server objects")
	result = await second.load_decks()
	check(result.ok and not result.data.has("forged"), "the stored decks are unchanged")

	await _check_match_server(second)

	var saved := ConfigFile.new()
	check(saved.load(session_path) == OK and not saved.encode_to_text().contains("password123"), "the password is never stored")
	result = await second.log_out()
	check(result.ok and not second.is_logged_in() and not FileAccess.file_exists(session_path), "logout forgets the session: " + result.error)
	result = await second.fetch_profile()
	check(not result.ok, "requests need a session")
	result = await second.log_in(email, "wrong-password")
	check(not result.ok, "a wrong password is refused: " + result.error)
	result = await second.log_in(email, "password123")
	check(result.ok, "the account can log in again: " + result.error)
	await second.log_out()

	var unreachable := provider()
	var config := ConfigFile.new()
	config.set_value("server", "port", 1)
	config.set_value("server", "host", "127.0.0.1")
	config.set_value("server", "server_key", "defaultkey")
	unreachable.config_path = session_path + ".server"
	config.save(unreachable.config_path)
	result = await unreachable.log_in(email, "password123")
	check(not result.ok and result.error == "Could not reach the account server.", "an unreachable server is reported: " + result.error)
	DirAccess.remove_absolute(unreachable.config_path)

	print("NAKAMA: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

## The match server identifies players by their token and is the only one to change data.
func _check_match_server(player: Node) -> void:
	var accounts := Accounts.new()
	accounts.retry_delay = 0.01
	root.add_child(accounts)
	var context := ServerContext.new()
	accounts.setup(context)
	var token: String = await player.session_token()
	var result: Dictionary = await accounts.verify(token)
	check(result.ok and result.username != "", "the match server verifies a session token: %s" % [result])
	var user: String = result.get("user_id", "")
	for forged in ["", "forged", token + "x", token + "\r\nX-Header: 1"]:
		result = await accounts.verify(forged)
		check(not result.ok and result.error.contains("og in"), "a forged token is refused: " + result.error)

	var opponent := provider()
	opponent.session_path = session_path + ".opponent"
	result = await opponent.register("other%d@example.com" % Time.get_ticks_usec(), "password123", "other%d" % Time.get_ticks_usec())
	check(result.ok, "a second player registers: " + result.error)
	var other: String = (await accounts.verify(await opponent.session_token())).user_id

	result = await accounts.read(user, ["stats"])
	check(result.ok and result.wallet.is_empty() and result.objects.stats == {"value": {}, "version": ""}, "a new player has no data: %s" % [result])
	var id := "test:%d" % Time.get_ticks_usec()
	var purchase := [{"user_id": user, "wallet": {"coins": 50}, "objects": {"collection": {"value": {"soldier": 1}, "version": ""}}}]
	for attempt in range(2):
		result = await accounts.update(id, purchase)
		check(result.ok, "an update is accepted, also when repeated: " + result.error)
	result = await accounts.read(user, ["collection"])
	check(int(result.wallet.get("coins", 0)) == 50 and int(result.objects.collection.value.soldier) == 1, "a repeated update is applied once: %s" % [result])
	var version: String = result.objects.collection.version
	result = await accounts.update(id + ":poor", [{"user_id": user, "wallet": {"coins": -80}, "objects": {"collection": {"value": {"soldier": 9}, "version": version}}}])
	check(not result.ok and not result.has("conflict"), "a balance cannot become negative: %s" % [result])
	result = await accounts.update(id + ":old", [{"user_id": other, "wallet": {"coins": 10}}, {"user_id": user, "objects": {"collection": {"value": {}, "version": ""}}}])
	check(not result.ok and result.get("conflict") == true, "an outdated write is reported as a conflict: %s" % [result])
	result = await accounts.read(user, ["collection"])
	check(int(result.wallet.coins) == 50 and int(result.objects.collection.value.soldier) == 1, "a refused update changes nothing")
	check((await accounts.read(other, [])).wallet.is_empty(), "a refused update changes nobody")

	for rpc in [["opentcg_server_read", {"user_id": other, "keys": []}], ["opentcg_server_update", {"id": id + ":cheat", "changes": [{"user_id": user, "wallet": {"coins": 1000}}]}]]:
		result = await player._call(rpc[0], rpc[1])
		check(not result.ok and result.error.contains("Only the match server"), "players cannot call %s: %s" % [rpc[0], result.error])

	# Both results read the same version, so one of them must try again.
	context.match_finished.emit("a%s" % id, [user, other], 0)
	context.match_finished.emit("b%s" % id, [user, other], 1)
	for attempt in range(100):
		result = await player.fetch_profile()
		if result.ok and int(result.data.wins) + int(result.data.losses) == 2:
			break
		await create_timer(0.05).timeout
	check(result.ok and int(result.data.wins) == 1 and int(result.data.losses) == 1, "both simultaneous results are stored: %s" % [result])
	accounts._http_key = "wrong"
	result = await accounts.read(user, [])
	check(not result.ok, "a wrong HTTP key is refused: " + result.error)
	accounts.url = "http://127.0.0.1:1"
	result = await accounts.verify(token)
	check(not result.ok and result.error.contains("could not be reached"), "an unreachable Nakama is reported: " + result.error)
	await opponent.log_out()
	accounts.queue_free()
