extends SceneTree

const DeckLibrary = preload("res://modules/decks/deck_library.gd")

var failed: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

## A card that cannot load is skipped instead of stalling the catalog scan.
func _check_broken_cards_are_skipped() -> void:
	var path := "user://test-cards-%d" % OS.get_process_id()
	DirAccess.make_dir_absolute(path)
	var files := {
		"broken_image": '{"name": "broken_image", "front_image": "missing.svg"}',
		"broken_json": "{",
		"valid": '{"name": "valid", "front_image": "../src/soldier.svg"}',
	}
	for card_name in files:
		FileAccess.open(path.path_join(card_name + ".json"), FileAccess.WRITE).store_string(files[card_name])
	var factory := JsonCardFactory.new()
	factory.card_info_dir = path
	factory.card_asset_dir = "res://assets/cards"
	# The load errors are expected, so keep them out of the error log check.
	Engine.print_error_messages = false
	factory.preload_card_data()
	Engine.print_error_messages = true
	check(factory.preloaded_cards.keys() == ["valid"], "broken cards are skipped and valid cards still load")
	factory.free()
	for card_name in files:
		DirAccess.remove_absolute(path.path_join(card_name + ".json"))
	DirAccess.remove_absolute(path)

func _run() -> void:
	_check_broken_cards_are_skipped()
	var main = load("res://client/board/main.tscn").instantiate()
	main.deck_save_path = "user://test-decks-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	var library: DeckStore = main.deck_library
	var editor: Control = main.get_node("%DeckManager")
	check(library.decks[0].cards == {"resource": 8, "soldier": 4, "bolt": 4, "guardian": 4}, "starter uses JSON copy quantities")
	check(library.minimum_cards == main.config.starting_hand + 1, "deck minimum includes the first turn draw")
	main.get_node("%ManageDecksButton").pressed.emit()
	check(editor.visible and not main.get_node("%MainMenu").visible, "menu opens deck management")
	check(root.gui_get_focus_owner() == editor.get_node("%CardSearch"), "catalog search receives keyboard focus")
	check(editor.get_node("%Catalog").item_count == 18, "catalog uses all JSON definitions")
	editor.get_node("%CardSearch").text = "GUARDI"
	editor.get_node("%CardSearch").text_changed.emit("GUARDI")
	check(editor.get_node("%Catalog").item_count == 1 and editor.get_node("%PreviewTitle").text == "Guardian", "search is case insensitive and updates preview")
	check(editor.get_node("%PreviewStats").text.contains("Attack 2 · Life 5"), "preview shows unit statistics")
	editor.get_node("%CardType").select(2)
	editor.get_node("%CardType").item_selected.emit(2)
	check(editor.get_node("%Catalog").item_count == 0 and editor.get_node("%AddCard").disabled, "combined filters handle no matches")
	editor.get_node("%CardSearch").text = ""
	editor.get_node("%CardSearch").text_changed.emit("")
	check(editor.get_node("%Catalog").item_count == 3 and editor.get_node("%PreviewTitle").text == "Blessing", "type filter shows spells")
	editor.get_node("%DeckCards").select(1)
	editor.get_node("%DeckCards").item_selected.emit(1)
	check(editor.get_node("%PreviewTitle").text == "Guardian", "deck selection can inspect a card excluded by catalog filters")
	editor.get_node("%AddCard").grab_focus()
	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	root.push_input(accept, true)
	accept = InputEventAction.new()
	accept.action = "ui_accept"
	root.push_input(accept, true)
	await process_frame
	check(library.decks[0].cards.guardian == 5, "keyboard adds the previewed card even when it is filtered out")
	editor.get_node("%RemoveCard").pressed.emit()
	editor.get_node("%Catalog").item_selected.emit(1)
	editor.get_node("%NewDeck").pressed.emit()
	check(library.decks.size() == 2 and library.decks[1].cards.is_empty(), "new deck is an empty draft")
	check(editor.get_node("%UseDeck").disabled, "empty draft cannot become active")
	editor.get_node("%DeckName").text = "Spell deck"
	editor.get_node("%DeckName").text_changed.emit("Spell deck")
	for i in range(library.minimum_cards):
		editor.get_node("%AddCard").pressed.emit()
	check(library.decks[1].cards == {"bolt": library.minimum_cards}, "add increments quantities in edited deck only")
	check(not editor.get_node("%UseDeck").disabled, "draft becomes playable at the configured minimum")
	editor.get_node("%UseDeck").pressed.emit()
	check(library.active_deck == 1 and main.get_node("%ActiveDeck").text == "Deck: Spell deck", "use deck updates menu selection")
	check(FileAccess.get_file_as_string(library.save_path).count(": 0") == 0, "cards without starter copies are not saved as zero quantities")
	var loaded := DeckLibrary.new()
	loaded.save_path = library.save_path
	check(loaded.load_decks(library.definitions, main.config.starting_hand) == "", "saved decks reload")
	check(loaded.active_deck == 1 and loaded.decks == library.decks, "names, quantities and active selection persist")
	editor.get_node("%BackButton").pressed.emit()
	check(not editor.visible and main.get_node("%MainMenu").visible, "back returns to menu")
	main.get_node("%NewGameButton").pressed.emit()
	main.session._process(MatchSession.OPENING_DURATION)
	var counts := [{}, {}]
	for card in main.session._turn_manager.rules.state.cards.values():
		counts[card.owner][card.name] = counts[card.owner].get(card.name, 0) + 1
	check(counts[0] == {"bolt": library.minimum_cards}, "match uses the human custom deck")
	check(counts[1] == library.decks[0].cards, "CPU keeps the JSON starter deck")
	check(main.views.size() == library.minimum_cards + 20, "visual cards match asymmetric deck sizes")
	check(main.session._turn_manager.rules.state.winner == -1, "minimum deck survives opening draws")
	main._show_menu()
	main._on_manage_decks_pressed()
	editor.get_node("%RemoveCard").pressed.emit()
	check(main.get_node("%NewGameButton").disabled and editor.get_node("%UseDeck").disabled, "invalid active draft blocks match start")
	main._on_new_game_pressed()
	check(not main.match_active, "direct start also rejects an invalid draft")
	editor.get_node("%AddCard").pressed.emit()
	editor.get_node("%DuplicateDeck").pressed.emit()
	check(library.decks.size() == 3 and library.decks[2].name == "Spell deck (copy)", "duplicate copies the edited deck")
	editor.get_node("%RemoveCard").pressed.emit()
	check(library.decks[1].cards.bolt == library.minimum_cards, "duplicate has independent card quantities")
	editor.get_node("%DeleteDeck").pressed.emit()
	check(editor.get_node("%DeleteConfirmation").visible and library.decks.size() == 3, "deletion asks before changing data")
	editor.get_node("%DeleteConfirmation").hide()
	editor.get_node("%DeleteConfirmation").confirmed.emit()
	check(library.decks.size() == 2 and library.active_deck == 1, "deleting another deck preserves the active deck")
	editor._select_deck(0)
	editor.get_node("%DeleteConfirmation").confirmed.emit()
	check(library.active_deck == 0 and library.decks[0].name == "Spell deck", "deletion adjusts the active index")
	check(editor.get_node("%DeleteDeck").disabled, "last deck is retained")
	for i in range(library.minimum_cards):
		editor.get_node("%RemoveCard").pressed.emit()
	check(library.decks[0].cards.is_empty() and editor.get_node("%RemoveCard").disabled, "removing the final copy removes its row")
	editor.get_node("%BackButton").pressed.emit()
	check(root.gui_get_focus_owner() == main.get_node("%ManageDecksButton"), "invalid active deck returns focus to management")
	check(library.validation_error({"missing_card": 10}) != "", "removed JSON definitions invalidate saved decks")
	var save := FileAccess.open(library.save_path, FileAccess.WRITE)
	save.store_string('{"decks":[{"name":"Broken","cards":{"bolt":-1}}]}')
	save.close()
	check(loaded.load_decks(library.definitions, main.config.starting_hand) != "" and loaded.decks.size() == 1, "malformed quantities report an error and retain the starter")
	save = FileAccess.open(library.save_path, FileAccess.WRITE)
	save.store_string('{"decks":[{"name":"Broken","cards":{}}],"active_deck":99}')
	save.close()
	check(loaded.load_decks(library.definitions, main.config.starting_hand) != "", "out of range saved selection is rejected")
	DirAccess.remove_absolute(library.save_path)
	library.save_path = "user://missing-directory/decks.json"
	check(library.save_decks() != "", "write errors are reported")
	print("DECK MANAGEMENT: %d failures" % failed)
	quit(1 if failed else 0)
