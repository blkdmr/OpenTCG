extends "res://modules/profile/profile_provider.gd"
## In-memory account server for tests. Set `hold` to keep a request pending.

signal released

var accounts: Dictionary = {}
var decks: Dictionary = {}
var user: String = ""
var saved_user: String = ""
var requests: Array = []
var hold: bool = false
var offline: bool = false

func is_logged_in() -> bool:
	return user != ""

func register(email: String, password: String, username: String) -> Dictionary:
	var error := await _request("register")
	if error == "" and accounts.has(email):
		error = "That email already has an account."
	if error != "":
		return failure(error)
	accounts[email] = {"password": password, "username": username}
	user = email
	saved_user = email
	return success()

func log_in(email: String, password: String) -> Dictionary:
	var error := await _request("log_in")
	if error == "" and (not accounts.has(email) or accounts[email].password != password):
		error = "Invalid credentials."
	if error != "":
		return failure(error)
	user = email
	saved_user = email
	return success()

func restore_session() -> Dictionary:
	var error := await _request("restore_session")
	if saved_user == "":
		return failure("")
	if error != "":
		return failure(error)
	user = saved_user
	return success()

func log_out() -> Dictionary:
	await _request("log_out")
	user = ""
	saved_user = ""
	return success()

func session_token() -> String:
	if user == "":
		user = saved_user
	return "token:" + user if user != "" else ""

func fetch_profile() -> Dictionary:
	var error := await _request("fetch_profile")
	return failure(error) if error != "" else success({"username": accounts[user].username, "created_at": 0.0, "wins": 2.0, "losses": 1.0})

func save_decks(data: Dictionary) -> Dictionary:
	var error := await _request("save_decks")
	if error != "":
		return failure(error)
	decks[user] = JSON.parse_string(JSON.stringify(data))
	return success()

func load_decks() -> Dictionary:
	var error := await _request("load_decks")
	return failure(error) if error != "" else success(decks.get(user))

func _request(name: String) -> String:
	requests.append(name)
	if hold:
		await released
	return "Could not reach the account server." if offline else ""
