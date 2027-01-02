@abstract
class_name DecksServerModule
extends ServerModule
## Server entry script of the "decks" slot.


## Returns the store whose validation_error() decides which decks may enter a match.
## The server never loads or saves a player's file with it.
@abstract func create_library() -> DeckStore
