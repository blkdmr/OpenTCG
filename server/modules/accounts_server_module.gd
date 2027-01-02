@abstract
class_name AccountsServerModule
extends ServerModule
## Server entry script of the optional "accounts" slot. Await every request.
##
## Requests return {"ok": bool, "error": String} plus the fields named below.


## Checks the token sent by a player. Adds "user_id" and "username".
@abstract func verify(token: String) -> Dictionary


## Reads stored data of one player. Adds "wallet", a Dictionary of currency to amount, and
## "objects", which maps each requested key to {"value": Dictionary, "version": String}.
## A key that was never written has an empty value and version.
@abstract func read(user_id: String, keys: Array) -> Dictionary


## Applies every change or none. Each change is {"user_id": String, "wallet": {currency:
## signed amount}, "objects": {key: {"value": Dictionary, "version": String}}}; wallet and
## objects may be left out. Pass the version obtained from read(): the update is refused if
## the object changed since, and adds "conflict": true. An update ID is applied only once,
## so a request without an answer can be repeated safely.
@abstract func update(update_id: String, changes: Array) -> Dictionary
