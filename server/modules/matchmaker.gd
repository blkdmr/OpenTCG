@abstract
class_name Matchmaker
extends RefCounted
## Decides who plays whom. Players are connection IDs, and each waits in one place at most.

## Both players stop waiting before this is emitted.
@warning_ignore("unused_signal")
signal matched(first: int, second: int)


## Waits for any opponent.
@abstract func join_queue(peer_id: int) -> void


## Waits for the player who enters the returned code.
@abstract func create_room(peer_id: int) -> String


## Returns an error message or "".
@abstract func join_room(peer_id: int, code: String) -> String


## Stops waiting. Does nothing for a player who is not waiting.
@abstract func leave(peer_id: int) -> void
