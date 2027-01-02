@abstract
class_name OnlineServerModule
extends ServerModule
## Server entry script of the "online" slot. Its transport must understand the
## MultiplayerProvider of the same module.


@abstract func create_transport() -> ServerTransport


@abstract func create_matchmaker() -> Matchmaker
