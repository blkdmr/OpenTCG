@abstract
class_name AccountsModule
extends GameModule
## Client entry script of the optional "accounts" slot.


## Returns the proof of identity sent to the match server, or "" when the player is not
## logged in. Await it: the module may renew an expired session.
@abstract func session_token() -> String
