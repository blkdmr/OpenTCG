extends OnlineModule


func create_provider() -> MultiplayerProvider:
	return preload("gdsync_provider.tscn").instantiate()


func create_lobby() -> OnlineLobby:
	return preload("lobby.tscn").instantiate()
