extends DecksModule

const DeckLibrary = preload("deck_library.gd")


func create_library() -> DeckStore:
	return DeckLibrary.new()


func create_editor() -> DeckEditor:
	return preload("deck_manager.tscn").instantiate()
