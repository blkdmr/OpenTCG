extends OnlineServerModule


func create_transport() -> ServerTransport:
	return preload("websocket_transport.gd").new()


func create_matchmaker() -> Matchmaker:
	return preload("queue_matchmaker.gd").new()
