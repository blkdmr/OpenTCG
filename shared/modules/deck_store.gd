@abstract
class_name DeckStore
extends RefCounted
## The player's decks, shared by the menu, the editor, the lobby and extra modules.

var save_path: String = "user://decks.json"
var definitions: Dictionary = {}
## Each deck is {"name": String, "cards": {card ID: copies}}. Never empty after loading.
var decks: Array[Dictionary] = []
var active_deck: int = 0


## Loads the saved decks, or a starter deck. Returns an error message or "".
@abstract func load_decks(card_definitions: Dictionary, starting_hand: int) -> String


## Returns a copy of the decks in the format accepted by apply_data().
@abstract func to_data() -> Dictionary


## Validates and adopts decks without saving them. Returns why they were refused, or "".
@abstract func apply_data(source: Variant) -> String


## Returns an error message or "".
@abstract func save_decks() -> String


## Returns why these cards cannot enter a match, or "".
@abstract func validation_error(cards: Dictionary) -> String
