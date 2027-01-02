extends Node
## Account and storage contract. Await every request.
##
## Requests return {"ok": bool, "error": String, "data": Variant}. The server is the
## authority over stored data: clients ask it to save, and it decides.


static func success(data: Variant = null) -> Dictionary:
	return {"ok": true, "error": "", "data": data}


static func failure(error: String) -> Dictionary:
	return {"ok": false, "error": error, "data": null}


func is_logged_in() -> bool:
	return false


## Creates an account and logs in.
func register(_email: String, _password: String, _username: String) -> Dictionary:
	return failure("Not implemented.")


func log_in(_email: String, _password: String) -> Dictionary:
	return failure("Not implemented.")


## Logs in with the saved session. Fails with an empty error when there is none.
func restore_session() -> Dictionary:
	return failure("")


## Forgets the saved session, even if the server cannot be reached.
func log_out() -> Dictionary:
	return failure("Not implemented.")


## Returns a valid token for the current or saved session, or "".
func session_token() -> String:
	return ""


## Data: {"username": String, "created_at": int (Unix time), "wins": int, "losses": int}.
func fetch_profile() -> Dictionary:
	return failure("Not implemented.")


## Takes data shaped like DeckStore.to_data().
func save_decks(_decks: Dictionary) -> Dictionary:
	return failure("Not implemented.")


## Data: what save_decks() stored, or null when nothing was saved yet.
func load_decks() -> Dictionary:
	return failure("Not implemented.")
