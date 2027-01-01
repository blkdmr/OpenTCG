@abstract
class_name OnlineModule
extends GameModule
## Entry script of the "online" slot. Nothing may connect before the player asks.


## Returns a new transport each time the player goes online.
@abstract func create_provider() -> MultiplayerProvider


@abstract func create_lobby() -> OnlineLobby
