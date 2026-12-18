class_name DeckLibrary
extends RefCounted

var save_path: String = "user://decks.json"
var definitions: Dictionary = {}
var minimum_cards: int = 0
var decks: Array[Dictionary] = []
var active_deck: int = 0

## Loads local decks, or supplies the JSON-defined starter on the first launch.
func load_decks(card_definitions: Dictionary, starting_hand: int) -> String:
	definitions = card_definitions
	minimum_cards = starting_hand + 1
	var starter := {}
	for card_name in definitions:
		starter[card_name] = int(definitions[card_name].copies)
	decks = [{"name": "Starter deck", "cards": starter}]
	active_deck = 0
	if not FileAccess.file_exists(save_path):
		return ""
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return "Could not read saved decks."
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or not data.get("decks") is Array or data.decks.is_empty():
		return "Saved decks could not be loaded."
	for deck in data.decks:
		if not deck is Dictionary or not deck.get("name") is String or not deck.get("cards") is Dictionary:
			return "Saved decks could not be loaded."
		for card_name in deck.cards:
			var count = deck.cards[card_name]
			if not card_name is String or not (count is float or count is int) or count <= 0 or count != int(count):
				return "Saved decks contain invalid card quantities."
			deck.cards[card_name] = int(count)
	var active = data.get("active_deck", 0)
	if not (active is float or active is int) or active != int(active) or active < 0 or active >= data.decks.size():
		return "Saved deck selection is invalid."
	decks.assign(data.decks)
	active_deck = int(active)
	return ""

## Writes drafts and the active selection without replacing a save until writing succeeds.
func save_decks() -> String:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return "Could not save decks. Your changes are only available this session."
	file.store_string(JSON.stringify({"decks": decks, "active_deck": active_deck}, "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
		return "Could not save decks. Your changes are only available this session."
	return ""

## Returns why a draft cannot enter a match; an empty string means it is playable.
func validation_error(cards: Dictionary) -> String:
	var total := 0
	for card_name in cards:
		if not definitions.has(card_name):
			return "Remove unavailable cards before playing."
		total += int(cards[card_name])
	if total < minimum_cards:
		return "Add at least %d cards to play (%d more needed)." % [minimum_cards, minimum_cards - total]
	return ""
