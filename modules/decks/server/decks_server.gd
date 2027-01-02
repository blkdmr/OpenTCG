extends DecksServerModule


func create_library() -> DeckStore:
	return preload("../deck_library.gd").new()
