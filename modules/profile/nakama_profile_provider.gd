extends "profile_provider.gd"
## Nakama adapter. The SDK is loaded on the first request, not registered as an
## autoload, and no SDK type is named here so the script parses without it.

const SDK: String = "res://addons/com.heroiclabs.nakama/"
const TIMEOUT_SECONDS: int = 10
## A token about to expire might not outlast the connection to the match server.
const TOKEN_MARGIN_SECONDS: int = 60

var config_path: String = (get_script() as Script).resource_path.get_base_dir().path_join("server.cfg")
var session_path: String = "user://opentcg_profile/session.cfg"

var _client: RefCounted
var _session: RefCounted


func is_logged_in() -> bool:
	return _session != null


func register(email: String, password: String, username: String) -> Dictionary:
	return await _authenticate(email, password, username, true)


func log_in(email: String, password: String) -> Dictionary:
	return await _authenticate(email, password, null, false)


func restore_session() -> Dictionary:
	var saved := ConfigFile.new()
	if saved.load(session_path) != OK:
		return failure("")
	var error := _connect_client()
	if error != "":
		return failure(error)
	var session: RefCounted = load(SDK + "api/NakamaSession.gd").new(saved.get_value("session", "token", ""), false, saved.get_value("session", "refresh_token", ""))
	if not session.is_valid() or (session.is_expired() and session.is_refresh_expired()):
		_forget()
		return failure("Your session expired. Log in again.")
	if session.is_expired():
		session = await _client.session_refresh_async(session)
		if session.is_exception():
			if session.get_exception().status_code == 401:
				_forget()
			return failure(_describe(session.get_exception()))
	_session = session
	_remember()
	return success()


func log_out() -> Dictionary:
	var result := success()
	if _session != null:
		var response = await _client.session_logout_async(_session)
		if response.is_exception():
			result = failure("Logged out on this device. The server could not be told.")
	_forget()
	return result


func session_token() -> String:
	if _session == null:
		await restore_session()
	if _session != null and _session.would_expire_in(TOKEN_MARGIN_SECONDS):
		var refreshed = await _client.session_refresh_async(_session)
		if refreshed.is_exception():
			return ""
		_session = refreshed
		_remember()
	return _session.token if _session != null else ""


func fetch_profile() -> Dictionary:
	return await _call("opentcg_profile_get")


func save_decks(decks: Dictionary) -> Dictionary:
	return await _call("opentcg_decks_save", decks)


func load_decks() -> Dictionary:
	var result := await _call("opentcg_decks_load")
	if result.ok:
		result.data = result.data.get("value")
	return result


func _authenticate(email: String, password: String, username: Variant, create: bool) -> Dictionary:
	var error := _connect_client()
	if error != "":
		return failure(error)
	var session = await _client.authenticate_email_async(email, password, username, create)
	if session.is_exception():
		return failure(_describe(session.get_exception()))
	_session = session
	_remember()
	return success()


func _call(id: String, payload: Variant = null) -> Dictionary:
	if _session == null:
		return failure("Log in first.")
	var response = await _client.rpc_async(_session, id, null if payload == null else JSON.stringify(payload))
	if _session == null:
		return failure("Logged out.")
	if response.is_exception():
		if response.get_exception().status_code == 401:
			_forget()
			return failure("Your session expired. Log in again.")
		return failure(_describe(response.get_exception()))
	# The SDK refreshes an expiring session in place.
	_remember()
	var data = JSON.parse_string(response.payload)
	return success(data) if data is Dictionary else failure("The server sent an unreadable reply.")


func _connect_client() -> String:
	if _client != null:
		return ""
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return "The account server is not configured."
	var sdk: Node = load(SDK + "Nakama.gd").new()
	add_child(sdk)
	# Log level 0 (none): the SDK otherwise prints requests with passwords and tokens.
	_client = sdk.create_client(
		str(config.get_value("server", "server_key", "")),
		str(config.get_value("server", "host", "")),
		int(config.get_value("server", "port", 7350)),
		str(config.get_value("server", "scheme", "http")),
		TIMEOUT_SECONDS,
		0)
	return ""


func _describe(exception: Object) -> String:
	# Failures without an HTTP status never reached the server.
	if exception.grpc_status_code < 0:
		return "Could not reach the account server."
	return exception.message


func _remember() -> void:
	DirAccess.make_dir_recursive_absolute(session_path.get_base_dir())
	var saved := ConfigFile.new()
	saved.set_value("session", "token", _session.token)
	saved.set_value("session", "refresh_token", _session.refresh_token)
	if saved.save(session_path) != OK:
		push_warning("Could not save the session; you will have to log in again.")


func _forget() -> void:
	_session = null
	if FileAccess.file_exists(session_path):
		DirAccess.remove_absolute(session_path)
