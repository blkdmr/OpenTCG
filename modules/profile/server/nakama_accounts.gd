extends AccountsServerModule
## Identifies players and stores their data through Nakama, over its HTTP API. Needs no
## SDK. Also counts the matches each player wins and loses.

const TIMEOUT_SECONDS: float = 10.0
const ATTEMPTS: int = 5
## Shipped with a development Nakama. Every public server needs its own.
const DEVELOPMENT_KEY: String = "defaulthttpkey"
const UNREACHABLE: String = "The account server could not be reached. Try again shortly."

var url: String = "http://127.0.0.1:7350"
## Seconds before the second attempt to store a result. Doubles each time.
var retry_delay: float = 1.0

var _http_key: String = DEVELOPMENT_KEY


func _init() -> void:
	if OS.has_environment("OPENTCG_NAKAMA_URL"):
		url = OS.get_environment("OPENTCG_NAKAMA_URL").trim_suffix("/")
	if OS.has_environment("OPENTCG_NAKAMA_HTTP_KEY"):
		_http_key = OS.get_environment("OPENTCG_NAKAMA_HTTP_KEY")


func setup(context: ServerContext) -> void:
	context.match_finished.connect(_record_result)
	if _http_key == DEVELOPMENT_KEY:
		print("Nakama: using the development HTTP key.")


func verify(token: String) -> Dictionary:
	# The token becomes a header, so refuse anything that is not one.
	if RegEx.create_from_string("^[A-Za-z0-9._-]+$").search(token) == null:
		return _failure("Log in to play online.")
	var response := await _request("/v2/account", HTTPClient.METHOD_GET, "", ["Authorization: Bearer " + token])
	if response.status == 401:
		return _failure("Your session expired. Log in again.")
	var user = response.data.get("user")
	if response.status != 200 or not user is Dictionary or str(user.get("id", "")) == "":
		return _failure(UNREACHABLE)
	return {"ok": true, "error": "", "user_id": str(user.id), "username": str(user.get("username", ""))}


func read(user_id: String, keys: Array) -> Dictionary:
	var response := await _call("opentcg_server_read", {"user_id": user_id, "keys": keys})
	if response.ok:
		if not response.data.get("wallet") is Dictionary or not response.data.get("objects") is Dictionary:
			return _failure("Nakama sent an unreadable reply.")
		return {"ok": true, "error": "", "wallet": response.data.wallet, "objects": response.data.objects}
	return _failure(response.error)


func update(update_id: String, changes: Array) -> Dictionary:
	var response := await _call("opentcg_server_update", {"id": update_id, "changes": changes})
	if not response.ok:
		return _failure(response.error)
	if response.data.get("applied") != true:
		var result := _failure("The stored data changed. Read it again.")
		result.conflict = response.data.get("conflict") == true
		return result
	return {"ok": true, "error": ""}


func _record_result(match_id: String, user_ids: Array, winner: int) -> void:
	var error := ""
	for attempt in range(ATTEMPTS):
		if attempt > 0:
			await get_tree().create_timer(retry_delay * pow(2, attempt - 1)).timeout
		var changes := []
		error = ""
		for seat in range(user_ids.size()):
			var stored := await read(user_ids[seat], ["stats"])
			if not stored.ok:
				error = stored.error
				break
			var stats: Dictionary = stored.objects.stats.value
			var field := "wins" if seat == winner else "losses"
			stats[field] = int(stats.get(field, 0)) + 1
			changes.append({"user_id": user_ids[seat], "objects": {"stats": {"value": stats, "version": stored.objects.stats.version}}})
		if error == "":
			error = (await update("match:" + match_id, changes)).error
		if error == "":
			return
	push_error("The result of match %s was not stored: %s" % [match_id, error])


func _call(id: String, payload: Dictionary) -> Dictionary:
	var response := await _request("/v2/rpc/%s?unwrap&http_key=%s" % [id, _http_key.uri_encode()], HTTPClient.METHOD_POST, JSON.stringify(payload), ["Content-Type: application/json"])
	if response.status == 200:
		return {"ok": true, "error": "", "data": response.data}
	return _failure(UNREACHABLE if response.status == 0 else str(response.data.get("message", "Nakama answered with status %d." % response.status)))


## Status 0 means that there was no answer.
func _request(path: String, method: HTTPClient.Method, body: String, headers: PackedStringArray) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT_SECONDS
	add_child(request)
	var status := 0
	var data = null
	if request.request(url + path, headers, method, body) == OK:
		var response: Array = await request.request_completed
		if response[0] == HTTPRequest.RESULT_SUCCESS:
			status = response[1]
			data = JSON.parse_string(response[3].get_string_from_utf8())
	request.queue_free()
	return {"status": status, "data": data if data is Dictionary else {}}


func _failure(error: String) -> Dictionary:
	return {"ok": false, "error": error}
