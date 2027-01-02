class_name ServerContext
extends RefCounted
## What a module may do with the running server. Modules use this instead of server nodes.

## Emitted once for every match with a winner. `user_ids` has one entry per seat, and
## `winner` is a seat. Guests have an ID that changes with every connection.
@warning_ignore("unused_signal")
signal match_finished(match_id: String, user_ids: Array, winner: int)

## Identity and stored data of the players. Null when players are guests.
var accounts: AccountsServerModule
