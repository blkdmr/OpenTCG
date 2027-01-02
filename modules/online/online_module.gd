extends OnlineModule


func create_provider() -> MultiplayerProvider:
	return preload("websocket_provider.gd").new()


func create_lobby() -> OnlineLobby:
	return preload("lobby.tscn").instantiate()
