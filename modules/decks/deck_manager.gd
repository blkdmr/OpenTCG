extends DeckEditor

var library: DeckStore
var catalog: Dictionary = {}
var edited_deck: int = 0
var preview_card: String = ""

## Connects the editor to the same JSON catalog and deck library used by the match.
func setup(deck_library: DeckStore, card_catalog: Dictionary) -> void:
	library = deck_library
	catalog = card_catalog
	%CardSearch.text_changed.connect(_refresh_catalog.unbind(1))
	%CardType.item_selected.connect(_refresh_catalog.unbind(1))
	%Catalog.item_selected.connect(func(index: int) -> void: _show_card(%Catalog.get_item_metadata(index)))
	%Catalog.item_activated.connect(_add_card.unbind(1))
	%AddCard.pressed.connect(_add_card)
	%RemoveCard.pressed.connect(_remove_card)
	%DeckCards.item_selected.connect(_on_deck_card_selected)
	%DeckChoice.item_selected.connect(_select_deck)
	%DeckName.text_changed.connect(_rename_deck)
	%NewDeck.pressed.connect(_new_deck)
	%DuplicateDeck.pressed.connect(_duplicate_deck)
	%DeleteDeck.pressed.connect(func() -> void: %DeleteConfirmation.popup_centered())
	%DeleteConfirmation.confirmed.connect(_delete_deck)
	%UseDeck.pressed.connect(_use_deck)
	%BackButton.pressed.connect(func() -> void: hide(); closed.emit())
	_refresh_catalog()
	_select_deck(library.active_deck)

## Re-reads the library after its decks were replaced.
func reload() -> void:
	_select_deck(library.active_deck)

## Shows a message next to the editing controls.
func show_status(text: String) -> void:
	%SaveStatus.text = text

## Opens the deck editor with keyboard focus on the collection search.
func open() -> void:
	show()
	%CardSearch.grab_focus()

func _refresh_catalog() -> void:
	var selected_name: String = ""
	if not %Catalog.get_selected_items().is_empty():
		selected_name = %Catalog.get_item_metadata(%Catalog.get_selected_items()[0])
	%Catalog.clear()
	var names := catalog.keys()
	names.sort()
	var filter_type: String = ["", "unit", "spell", "resource"][%CardType.selected]
	for card_name in names:
		var info: Dictionary = catalog[card_name].info
		if (not %CardSearch.text.is_empty() and not str(info.title).to_lower().contains(%CardSearch.text.to_lower())) or (filter_type != "" and info.type != filter_type):
			continue
		var index: int = %Catalog.add_item("%s · %s · Cost %d" % [info.title, str(info.type).capitalize(), info.cost], catalog[card_name].texture)
		%Catalog.set_item_metadata(index, card_name)
		if card_name == selected_name:
			%Catalog.select(index)
	%CatalogEmpty.visible = %Catalog.item_count == 0
	%AddCard.disabled = %Catalog.item_count == 0
	if %Catalog.item_count > 0:
		if %Catalog.get_selected_items().is_empty():
			%Catalog.select(0)
		_show_card(%Catalog.get_item_metadata(%Catalog.get_selected_items()[0]))
	else:
		preview_card = ""
		%PreviewArt.texture = null
		%PreviewTitle.text = "No matching cards"
		%PreviewStats.text = ""
		%PreviewEffect.text = "Try another name or card type."
		%PreviewFlavour.text = ""

func _show_card(card_name: String) -> void:
	preview_card = card_name
	%AddCard.disabled = false
	var info: Dictionary = catalog[card_name].info
	%PreviewArt.texture = catalog[card_name].texture
	%PreviewTitle.text = info.title
	%PreviewStats.text = "%s · Cost %d" % [str(info.type).capitalize(), info.cost]
	if info.type == "unit":
		%PreviewStats.text += "\nAttack %d · Life %d" % [info.attack, info.health]
	%PreviewEffect.text = info.get("effect_text", "")
	%PreviewFlavour.text = info.get("flavour_text", "")
	%PreviewScroll.scroll_vertical = 0

func _select_deck(index: int) -> void:
	edited_deck = index
	%DeckChoice.clear()
	for i in range(library.decks.size()):
		%DeckChoice.add_item(library.decks[i].name + (" · Active" if i == library.active_deck else ""))
	%DeckChoice.select(index)
	%DeckName.text = library.decks[index].name
	%DeleteDeck.disabled = library.decks.size() == 1
	%DeleteConfirmation.dialog_text = "Delete '%s'? This cannot be undone." % library.decks[index].name
	_refresh_deck()

func _refresh_deck() -> void:
	var selected_name: String = ""
	if not %DeckCards.get_selected_items().is_empty():
		selected_name = %DeckCards.get_item_metadata(%DeckCards.get_selected_items()[0])
	%DeckCards.clear()
	var cards: Dictionary = library.decks[edited_deck].cards
	var names := cards.keys()
	names.sort()
	var total := 0
	var types := {"unit": 0, "spell": 0, "resource": 0}
	for card_name in names:
		var count := int(cards[card_name])
		total += count
		var title: String = card_name + " (unavailable)"
		if catalog.has(card_name):
			var info: Dictionary = catalog[card_name].info
			title = info.title
			types[info.type] += count
		var index: int = %DeckCards.add_item("%d × %s" % [count, title])
		%DeckCards.set_item_metadata(index, card_name)
		if card_name == selected_name:
			%DeckCards.select(index)
	if %DeckCards.item_count > 0 and %DeckCards.get_selected_items().is_empty():
		%DeckCards.select(0)
	%RemoveCard.disabled = cards.is_empty()
	%DeckEmpty.visible = cards.is_empty()
	%DeckSummary.text = "%d cards · %d units · %d spells · %d resources" % [total, types.unit, types.spell, types.resource]
	var error := library.validation_error(cards)
	%DeckValidation.text = error if error != "" else "Ready to play · Minimum %d cards" % library.minimum_cards
	%UseDeck.disabled = error != ""
	%UseDeck.text = "Use this deck" if edited_deck != library.active_deck else "Active deck"

func _on_deck_card_selected(index: int) -> void:
	var card_name: String = %DeckCards.get_item_metadata(index)
	if catalog.has(card_name):
		_show_card(card_name)
	for i in range(%Catalog.item_count):
		if %Catalog.get_item_metadata(i) == card_name:
			%Catalog.select(i)
			%Catalog.ensure_current_is_visible()
			break

func _add_card() -> void:
	if preview_card.is_empty():
		return
	var cards: Dictionary = library.decks[edited_deck].cards
	cards[preview_card] = int(cards.get(preview_card, 0)) + 1
	_refresh_deck()
	_save()

func _remove_card() -> void:
	if %DeckCards.get_selected_items().is_empty():
		return
	var card_name: String = %DeckCards.get_item_metadata(%DeckCards.get_selected_items()[0])
	var cards: Dictionary = library.decks[edited_deck].cards
	cards[card_name] -= 1
	if cards[card_name] == 0:
		cards.erase(card_name)
	_refresh_deck()
	_save()

func _rename_deck(value: String) -> void:
	library.decks[edited_deck].name = value.strip_edges() if not value.strip_edges().is_empty() else "Untitled deck"
	%DeckChoice.set_item_text(edited_deck, library.decks[edited_deck].name + (" · Active" if edited_deck == library.active_deck else ""))
	%DeleteConfirmation.dialog_text = "Delete '%s'? This cannot be undone." % library.decks[edited_deck].name
	_save()

func _new_deck() -> void:
	library.decks.append({"name": "New deck", "cards": {}})
	_select_deck(library.decks.size() - 1)
	%DeckName.grab_focus()
	%DeckName.select_all()
	_save()

func _duplicate_deck() -> void:
	var copy: Dictionary = library.decks[edited_deck].duplicate(true)
	copy.name += " (copy)"
	library.decks.append(copy)
	_select_deck(library.decks.size() - 1)
	_save()

func _delete_deck() -> void:
	library.decks.remove_at(edited_deck)
	if library.active_deck == edited_deck:
		library.active_deck = 0
	elif library.active_deck > edited_deck:
		library.active_deck -= 1
	_select_deck(mini(edited_deck, library.decks.size() - 1))
	%DeckChoice.grab_focus()
	_save()

func _use_deck() -> void:
	library.active_deck = edited_deck
	_select_deck(edited_deck)
	_save()

func _save() -> void:
	var error := library.save_decks()
	%SaveStatus.text = error if error != "" else "All changes saved locally."
	decks_changed.emit()
