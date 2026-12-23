extends Control

@export var computer_delay: float = 0.6
@export var config: MatchConfig
@export var ai_profile: AIProfile
@export var match_seed: int = 1

var turn_manager: TurnManager
var opponent: OpponentAI
var inspected: int = -1
var graveyard_player: int = -1
var pause_focus: Control
var selected: int = -1
var generation: int = 0
var views: Dictionary = {}
var zones: Array = []
var match_active: bool = false
var surrendered: bool = false
var skip_attack_warning: bool = false
var deck_library := DeckLibrary.new()

@onready var card_manager: CardManager = $CardManager

func _ready() -> void:
	turn_manager = TurnManager.new()
	add_child(turn_manager)
	turn_manager.action_resolved.connect(_on_action_resolved)
	turn_manager.match_finished.connect(_on_match_finished)
	zones = [[$PlayerDeck, $PlayerHand, $PlayerBoard, $PlayerResources, $PlayerGraveyard], [$ComputerDeck, $ComputerHand, $ComputerBoard, $ComputerResources, $ComputerGraveyard]]
	resized.connect(_on_table_resized)
	%Difficulty.add_item("Easy")
	%Difficulty.add_item("Normal")
	%Difficulty.add_item("Hard")
	%Difficulty.select(1)
	_on_difficulty_selected(1)
	var definitions := {}
	for card_name in card_manager.card_factory.preloaded_cards:
		definitions[card_name] = card_manager.card_factory.preloaded_cards[card_name].info
	var deck_error := deck_library.load_decks(definitions, config.starting_hand)
	%DeckManager.setup(deck_library, card_manager.card_factory.preloaded_cards)
	%DeckManager.closed.connect(_show_menu)
	%DeckManager.decks_changed.connect(_update_active_deck)
	if deck_error != "":
		%DeckManager.get_node("%SaveStatus").text = deck_error + " The starter deck is available."
	_update_active_deck()
	_show_menu()

func _on_table_resized() -> void:
	for side in zones:
		for container in side:
			container.update_card_ui.call_deferred()

func _on_new_game_pressed() -> void:
	if deck_library.validation_error(deck_library.decks[deck_library.active_deck].cards) != "":
		return
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	%MainMenu.hide()
	%ResultScreen.hide()
	%HUD.show()
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	match_active = true
	surrendered = false
	%MatchDifficulty.text = "Difficulty: " + %Difficulty.get_item_text(%Difficulty.selected)
	generation += 1
	selected = -1
	views.clear()
	for side in zones:
		for container in side:
			container.clear_cards()
	turn_manager.rules.start(deck_library.definitions, match_seed, config, deck_library.decks[deck_library.active_deck].cards)
	opponent = [EasyAI.new(), NormalAI.new(), HardAI.new()][%Difficulty.selected]
	if ai_profile != null:
		opponent.profile = ai_profile
	opponent.rng.seed = match_seed + 1
	for id in turn_manager.rules.state.cards:
		var data: Dictionary = turn_manager.rules.state.cards[id]
		var card: Card = card_manager.card_factory.create_card(data.name, zones[data.owner][0])
		card.set_meta("id", id)
		views[id] = card
	_render()

func _show_menu() -> void:
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	generation += 1
	match_active = false
	selected = -1
	views.clear()
	for side in zones:
		for container in side:
			container.clear_cards()
	%HUD.hide()
	%ResultScreen.hide()
	%MainMenu.show()
	%DeckManager.hide()
	if %NewGameButton.disabled:
		%ManageDecksButton.grab_focus()
	else:
		%NewGameButton.grab_focus()

func _update_active_deck() -> void:
	var deck: Dictionary = deck_library.decks[deck_library.active_deck]
	%ActiveDeck.text = "Deck: " + deck.name
	var error := deck_library.validation_error(deck.cards)
	%NewGameButton.disabled = error != ""
	if error != "":
		%ActiveDeck.text += "\n" + error

func _on_manage_decks_pressed() -> void:
	%MainMenu.hide()
	%DeckManager.open()

func _on_difficulty_selected(index: int) -> void:
	%DifficultyDescription.text = [
		"Learn the basics against an opponent with unpredictable moves.",
		"A balanced challenge: your opponent evaluates each move.",
		"Test your strategy against an opponent that plans several moves ahead.",
	][index]

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_surrender_pressed() -> void:
	if not match_active or turn_manager.rules.state.winner != -1:
		return
	_close_pause_menu()
	surrendered = true
	turn_manager.surrender(0)

func _on_match_finished(winner: int) -> void:
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	generation += 1
	var state := turn_manager.rules.state
	%ResultTitle.text = "Victory!" if winner == 0 else "Defeat"
	%ResultTitle.modulate = Color(0.84, 0.69, 0.94) if winner == 0 else Color(0.95, 0.57, 0.54)
	%ResultMessage.text = "You have conquered the table." if winner == 0 else "Your opponent has won this round."
	if surrendered:
		%ResultMessage.text = "You surrendered. You can try again whenever you like."
	%ResultSummary.text = "Difficulty: %s · Turn %d\nLife remaining: you %d · opponent %d" % [%Difficulty.get_item_text(%Difficulty.selected), state.turn, maxi(0, state.players[0].life), maxi(0, state.players[1].life)]
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%ResultScreen.show()
	%RestartButton.grab_focus()

func _on_action_resolved(_events: Array) -> void:
	selected = -1
	_render.call_deferred()

func _render() -> void:
	if not match_active:
		return
	var state := turn_manager.rules.state
	zones[0][1].allow_card_movement = state.active_player == 0 and state.winner == -1
	var zone_names := ["deck", "hand", "board", "resources", "discard"]
	for player in range(2):
		for i in range(zone_names.size()):
			var container: CardContainer = zones[player][i]
			for id in state.players[player][zone_names[i]]:
				var card: Card = views[id]
				if card.card_container != container:
					card.card_container.remove_card(card)
					container.add_card(card)
				card.set_meta("player", player)
				card.set_meta("zone", zone_names[i])
			container.update_card_ui()
	for id in views:
		var card: Card = views[id]
		var data: Dictionary = state.cards[id]
		var zone: String = card.get_meta("zone")
		card.show_front = zone != "deck" and (zone != "hand" or data.owner == 0)
		card.can_be_interacted_with = state.active_player == 0 and state.winner == -1 and (zone == "board" or (zone == "hand" and data.owner == 0))
		card.get_node("%CardTitle").text = data.title
		card.get_node("%Cost").text = str(int(data.cost))
		card.get_node("%Attack").text = "ATK %d" % data.attack if data.type == "unit" else ""
		card.get_node("%Health").text = "HP %d" % data.health if data.type == "unit" else ""
		card.get_node("FrontFace/TextureRect/Essentials/Footer").visible = data.type == "unit"
		card.get_node("%Art").anchor_bottom = 0.78 if data.type == "unit" else 0.9
		card.get_node("%UnavailableOverlay").visible = (zone == "hand" and data.owner == 0 and data.cost > state.players[0].energy) or (zone == "board" and not data.ready)
		card.modulate = Color(0.88, 0.72, 1.0) if id == selected else Color.WHITE
	for player in range(2):
		var prefix := "Player" if player == 0 else "Computer"
		var data: Dictionary = state.players[player]
		get_node("%" + prefix + "Info").text = "%s\nLife %d\nEnergy %d/%d" % ["YOU" if player == 0 else "CPU", maxi(0, data.life), data.energy, data.max_energy]
		get_node("%" + prefix + "Cards").text = "Deck %d   ·   Hand %d" % [data.deck.size(), data.hand.size()]
		get_node("%" + prefix + "GraveyardLabel").text = "GRAVEYARD · %d" % data.discard.size()
		var life_bar: ProgressBar = get_node("%" + prefix + "Life")
		life_bar.max_value = state.settings.life
		life_bar.value = data.life
	%Status.text = "Turn %d\n%s\n%s" % [state.turn, "Your turn" if state.active_player == 0 else "Opponent is thinking…", "Main phase" if state.phase == "main" else "Combat"]
	if state.winner != -1:
		%Status.text = "Victory!" if state.winner == 0 else "Defeat"
	var human: bool = state.active_player == 0 and state.winner == -1
	%AdvanceButton.disabled = not human or not _has_ready_attackers()
	%EndTurnButton.disabled = not human
	%AdvanceButton.text = "Combat" if state.phase == "main" else "End combat"
	%SurrenderButton.disabled = state.winner != -1
	if selected == -1:
		if state.winner != -1:
			%Hint.text = "Match finished. Play again or return to the menu."
		elif not human:
			%Hint.text = "Your opponent is playing. Your actions will be available on your next turn."
		elif state.phase == "main":
			%Hint.text = "Play a resource to gain energy, then summon units or cast spells. When ready, advance to combat."
		else:
			%Hint.text = "Select a unit without a dark overlay, then an enemy target. Click the CPU avatar to attack directly when their battlefield is empty."
	if inspected != -1:
		show_card_details(views[inspected])
	if graveyard_player != -1:
		_refresh_graveyard()
	_update_selection_controls()
	if human and get_viewport().gui_get_focus_owner() == null:
		%EndTurnButton.grab_focus()

func _has_ready_attackers() -> bool:
	var state := turn_manager.rules.state
	for id in state.players[0].board:
		if state.cards[id].ready:
			return true
	return false

## Opens the inspector for a face-up card without revealing hidden information.
func show_card_details(card: Card) -> void:
	if not match_active or turn_manager.rules.state.winner != -1 or not card.show_front or %PauseMenu.visible or %EndTurnConfirmation.visible:
		_close_card_details()
		return
	var changed: bool = inspected != card.get_meta("id")
	inspected = card.get_meta("id")
	var data: Dictionary = turn_manager.rules.state.cards[inspected]
	%DetailTitle.text = data.title
	%DetailCost.text = "Cost %d" % data.cost
	%DetailType.text = str(data.type).capitalize()
	%DetailArt.texture = card.get_node("%Art").texture
	%DetailStats.visible = data.type == "unit"
	if data.type == "unit":
		var status: String = "In graveyard" if card.get_meta("zone") == "discard" else ("Ready to attack" if data.ready else "Not ready to attack")
		%DetailStats.text = "Attack %d   ·   Life %d / %d\n%s" % [data.attack, maxi(0, data.health), card.card_info.health, status]
	%DetailEffect.text = data.get("effect_text", "")
	%DetailFlavour.text = data.get("flavour_text", "")
	if changed or not %CardDetails.visible:
		%DetailScroll.scroll_vertical = 0
	%CardDetails.show()

func _close_card_details() -> void:
	inspected = -1
	%CardDetails.hide()

func _open_graveyard(player: int) -> void:
	graveyard_player = player
	_refresh_graveyard()
	%GraveyardList.get_v_scroll_bar().value = 0
	%GraveyardPanel.show()
	if %GraveyardList.item_count > 0:
		%GraveyardList.select(0)
		_on_graveyard_card_selected(0)
		%GraveyardList.grab_focus()
	else:
		_close_card_details()
		%CloseGraveyard.grab_focus()

func _refresh_graveyard() -> void:
	var scroll: float = %GraveyardList.get_v_scroll_bar().value
	var selected_id := -1
	if not %GraveyardList.get_selected_items().is_empty():
		selected_id = %GraveyardList.get_item_metadata(%GraveyardList.get_selected_items()[0])
	%GraveyardList.clear()
	var cards: Array = turn_manager.rules.state.players[graveyard_player].discard.duplicate()
	cards.reverse()
	%GraveyardTitle.text = "%s graveyard · %d card%s" % ["Your" if graveyard_player == 0 else "CPU", cards.size(), "" if cards.size() == 1 else "s"]
	for id in cards:
		var data: Dictionary = turn_manager.rules.state.cards[id]
		var index: int = %GraveyardList.add_item("%s · %s · Cost %d" % [data.title, str(data.type).capitalize(), data.cost], views[id].get_node("%Art").texture)
		%GraveyardList.set_item_metadata(index, id)
		if id == selected_id:
			%GraveyardList.select(index)
	%GraveyardEmpty.visible = cards.is_empty()
	%GraveyardList.visible = not cards.is_empty()
	%GraveyardList.get_v_scroll_bar().value = scroll

func _on_graveyard_card_selected(index: int) -> void:
	show_card_details(views[%GraveyardList.get_item_metadata(index)])

func _close_graveyard() -> void:
	var player := graveyard_player
	graveyard_player = -1
	%GraveyardPanel.hide()
	_close_card_details()
	if player != -1 and match_active and turn_manager.rules.state.winner == -1:
		get_node("%PlayerGraveyardButton" if player == 0 else "%ComputerGraveyardButton").grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if graveyard_player != -1:
			_close_graveyard()
		else:
			_open_pause_menu()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and inspected != -1 and graveyard_player == -1:
		var card: Card = views[inspected]
		if not Rect2(Vector2.ZERO, card.size).has_point(card.get_local_mouse_position()):
			_close_card_details()

func _open_pause_menu() -> void:
	if not match_active or turn_manager.rules.state.winner != -1:
		return
	_close_card_details()
	pause_focus = get_viewport().gui_get_focus_owner()
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%PauseMenu.show()
	get_tree().paused = true
	%ResumeButton.grab_focus()

func _close_pause_menu() -> void:
	var was_open: bool = %PauseMenu.visible
	%PauseMenu.hide()
	get_tree().paused = false
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	if was_open and match_active and turn_manager.rules.state.winner == -1:
		if pause_focus != null:
			pause_focus.grab_focus()
		else:
			%PlayerGraveyardButton.grab_focus()
	pause_focus = null

func select_card(card: Card) -> void:
	var id: int = card.get_meta("id")
	var state := turn_manager.rules.state
	if not match_active or state.active_player != 0 or state.winner != -1:
		return
	if state.cards[id].owner == 1:
		_submit_selected(id)
	else:
		selected = id
		%Hint.text = "Selected: %s. Play it on your side or target an enemy unit or the CPU avatar." % state.cards[id].title
		for key in views:
			views[key].modulate = Color(0.88, 0.72, 1.0) if key == id else Color.WHITE
		_update_selection_controls()

func _update_selection_controls() -> void:
	%PlayButton.disabled = true
	%ComputerAvatar.disabled = true
	var rules := turn_manager.rules
	if selected == -1 or rules.state.active_player != 0 or rules.state.winner != -1:
		return
	var legal := rules.get_legal_actions()
	var play := {"type": "play", "card": selected, "target": -1}
	var attack := {"type": "attack", "card": selected, "target": -1}
	%PlayButton.disabled = not legal.has(play)
	%ComputerAvatar.disabled = not (legal.has(attack) or (rules.state.cards[selected].type == "spell" and legal.has(play)))

func _selected_action(target: int) -> Dictionary:
	var state := turn_manager.rules.state
	return {"type": "attack" if state.phase == "combat" else "play", "card": selected, "target": target}

func _submit_selected(target: int) -> void:
	if selected != -1:
		_perform(_selected_action(target))

func _perform(action: Dictionary) -> void:
	if not match_active or get_tree().paused:
		return
	if turn_manager.submit(0, action):
		%Hint.text = "Action resolved."
		if turn_manager.rules.state.active_player == 1:
			_run_computer(generation)
	else:
		%Hint.text = "Invalid action: check the phase, energy, and target."

func _run_computer(token: int) -> void:
	while token == generation and turn_manager.rules.state.active_player == 1 and turn_manager.rules.state.winner == -1:
		await get_tree().create_timer(computer_delay, false).timeout
		if token != generation:
			return
		var rules := turn_manager.rules
		var action := opponent.choose_action(rules.get_observation(1), rules.get_legal_actions())
		turn_manager.submit(1, action)

func can_drop(card: Card, container: CardContainer) -> bool:
	if not match_active or turn_manager.rules.state.active_player != 0 or card.get_meta("player") != 0:
		return false
	var action := _drop_action(card, container)
	return turn_manager.rules.get_legal_actions().has(action)

func _drop_action(card: Card, container: CardContainer) -> Dictionary:
	var data: Dictionary = turn_manager.rules.state.cards[card.get_meta("id")]
	var target := -1
	if container == $ComputerBoard:
		for id in turn_manager.rules.state.players[1].board:
			if views[id].get_global_rect().has_point(get_global_mouse_position()):
				target = id
	elif not ((container == $PlayerBoard and data.type == "unit") or (container == $PlayerResources and data.type == "resource")):
		return {}
	return {"type": "attack" if turn_manager.rules.state.phase == "combat" else "play", "card": data.id, "target": target}

func drop_card(card: Card, container: CardContainer) -> bool:
	var action := _drop_action(card, container)
	if not can_drop(card, container):
		return false
	_perform(action)
	return true

func _on_play_pressed() -> void:
	_submit_selected(-1)

func _on_advance_pressed() -> void:
	if turn_manager.rules.state.phase == "combat":
		_on_end_turn_pressed()
	elif _has_ready_attackers():
		_perform({"type": "advance"})

func _on_end_turn_pressed() -> void:
	var state := turn_manager.rules.state
	if not match_active or get_tree().paused or state.active_player != 0 or state.winner != -1:
		return
	if not skip_attack_warning and _has_ready_attackers():
		_close_graveyard()
		_close_card_details()
		%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		%EndTurnConfirmation.show()
		get_tree().paused = true
		%CancelEndTurn.grab_focus()
		return
	_perform({"type": "end"})

func _close_end_turn_confirmation() -> void:
	if not %EndTurnConfirmation.visible:
		return
	skip_attack_warning = %DontAskAgain.button_pressed
	%EndTurnConfirmation.hide()
	get_tree().paused = false
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	%EndTurnButton.grab_focus()

func _on_end_turn_confirmed() -> void:
	_close_end_turn_confirmation()
	_perform({"type": "end"})

func _on_computer_avatar_pressed() -> void:
	_submit_selected(-1)
