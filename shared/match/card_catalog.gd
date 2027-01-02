class_name CardCatalog
extends RefCounted
## Reads card definitions without their artwork, for processes that show no cards.


## Returns the cards that `rules` can play. Must match what the board loads, because both
## sides compare a fingerprint of the result.
static func load_definitions(rules: RulesModule, directory: String = "res://data/cards") -> Dictionary:
	var definitions := {}
	for file_name in DirAccess.get_files_at(directory):
		if file_name.get_extension() != "json":
			continue
		var card = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(file_name)))
		if card is Dictionary:
			definitions[file_name.get_basename()] = card
		else:
			push_error("Failed to load card: " + file_name)
	var errors := rules.card_errors(definitions)
	for card_name in errors:
		push_error("Card '%s' left out: %s" % [card_name, errors[card_name]])
		definitions.erase(card_name)
	return definitions
