extends Control

@export var computer_delay: float = 0.6:
	set(value):
		computer_delay = value
		if session != null:
			session.computer_delay = value
@export var config: MatchConfig
## Zero generates a fresh seed for every match against the AI.
@export var match_seed: int = 0
## Folder with the replaceable parts of the game and modules.cfg, which maps them.
@export_dir var module_directory: String = "res://modules"
@export var deck_save_path: String = "user://decks.json"

var session: MatchSession
var inspected: int = -1
var graveyard_player: int = -1
var pause_focus: Control
var selected: int = -1
var views: Dictionary = {}
var zones: Array = []
var match_active: bool = false
var surrendered: bool = false
var skip_attack_warning: bool = false
## Null when the decks module is not available.
var deck_library: DeckStore
var enemies: Array = []
var _deck_editor: DeckEditor
var _modules: Dictionary = {}
var _module_errors: Dictionary = {}
var _lobby: OnlineLobby
var _online_provider: MultiplayerProvider
var _module_context: ModuleContext

@onready var card_manager: CardManager = $CardManager

func _ready() -> void:
	var discovered := ClientModules.discover(module_directory)
	_modules = discovered.modules
	_module_errors = discovered.errors
	for error in _module_errors.values():
		push_warning("Module not loaded. " + error)
	session = MatchSession.new()
	add_child(session)
	session.view_updated.connect(_on_view_updated)
	session.action_rejected.connect(_on_action_rejected)
	session.match_finished.connect(_on_match_finished)
	session.match_interrupted.connect(_on_match_interrupted)
	if _modules.has("rules"):
		session.create_rules = _modules.rules.create_rules
		session.rules_id = "%s %s" % [_modules.rules.id, _modules.rules.version]
	%OnlineButton.disabled = not (_modules.has("online") and _modules.has("rules") and _modules.has("decks"))
	%OnlineButton.focus_mode = Control.FOCUS_NONE if %OnlineButton.disabled else Control.FOCUS_ALL
	%OnlineButton.tooltip_text = "Online play is not available in this build." if %OnlineButton.disabled else ""
	%OnlineButton.pressed.connect(_on_online_pressed)
	zones = [[$PlayerDeck, $PlayerHand, $PlayerBoard, $PlayerResources, $PlayerGraveyard], [$ComputerDeck, $ComputerHand, $ComputerBoard, $ComputerResources, $ComputerGraveyard]]
	resized.connect(_on_table_resized)
	var definitions := {}
	for card_name in card_manager.card_factory.preloaded_cards:
		definitions[card_name] = card_manager.card_factory.preloaded_cards[card_name].info
	if _modules.has("rules"):
		var card_errors: Dictionary = _modules.rules.card_errors(definitions)
		for card_name in card_errors:
			push_error("Card '%s' left out: %s" % [card_name, card_errors[card_name]])
			definitions.erase(card_name)
			card_manager.card_factory.preloaded_cards.erase(card_name)
	_load_enemies(definitions)
	_load_decks(definitions)
	_show_menu()
	_module_context = ModuleContext.new(self, deck_library)
	for module in _modules.values() + discovered.extras:
		add_child(module)
		if module is GameModule:
			module.setup(_module_context)

func _load_decks(definitions: Dictionary) -> void:
	%ManageDecksButton.disabled = not _modules.has("decks")
	if not _modules.has("decks"):
		return
	deck_library = _modules.decks.create_library()
	deck_library.save_path = deck_save_path
	var deck_error := deck_library.load_decks(definitions, config.starting_hand)
	_deck_editor = _modules.decks.create_editor()
	_deck_editor.name = "DeckManager"
	_deck_editor.hide()
	$UI.add_child(_deck_editor)
	$UI.move_child(_deck_editor, %DiceRoll.get_index())
	_deck_editor.owner = self
	_deck_editor.unique_name_in_owner = true
	_deck_editor.setup(deck_library, card_manager.card_factory.preloaded_cards)
	_deck_editor.closed.connect(_show_menu)
	_deck_editor.decks_changed.connect(_update_active_deck)
	if deck_error != "":
		_deck_editor.show_status(deck_error + " The starter deck is available.")

## Shows decks that were replaced outside the deck editor.
func refresh_decks() -> void:
	_deck_editor.reload()
	_update_active_deck()

func _on_table_resized() -> void:
	for side in zones:
		for container in side:
			container.update_card_ui.call_deferred()

func _on_new_game_pressed() -> void:
	if enemies.is_empty() or not _modules.has("rules") or deck_library == null or deck_library.validation_error(deck_library.decks[deck_library.active_deck].cards) != "":
		return
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	_close_session()
	%MainMenu.hide()
	%ResultScreen.hide()
	%RestartButton.show()
	%HUD.show()
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	match_active = true
	surrendered = false
	%MatchDifficulty.text = "Opponent: " + enemies[%Difficulty.selected].display_name
	selected = -1
	views.clear()
	for side in zones:
		for container in side:
			container.clear_cards()
	session.computer_delay = computer_delay
	session.start_offline(deck_library.definitions, randi() if match_seed == 0 else match_seed, config, deck_library.decks[deck_library.active_deck].cards, enemies[%Difficulty.selected])

func _show_menu() -> void:
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	match_active = false
	_close_session()
	if _module_context != null:
		_module_context._detach_screen()
	selected = -1
	views.clear()
	for side in zones:
		for container in side:
			container.clear_cards()
	%HUD.hide()
	%ResultScreen.hide()
	%MainMenu.show()
	if _deck_editor != null:
		_deck_editor.hide()
	_update_active_deck()
	for button in [%NewGameButton, %ManageDecksButton, %QuitButton]:
		if not button.disabled:
			button.grab_focus()
			break

func _close_session() -> void:
	%DiceRoll.hide()
	session.close()
	if _lobby != null:
		_lobby.close()
	if _online_provider != null:
		_online_provider.queue_free()
		_online_provider = null

func _update_active_deck() -> void:
	for slot in ["rules", "decks"]:
		if not _modules.has(slot):
			%ActiveDeck.text = "Matches are unavailable. Module " + _module_errors[slot]
			%NewGameButton.disabled = true
			return
	var deck: Dictionary = deck_library.decks[deck_library.active_deck]
	%ActiveDeck.text = "Deck: " + deck.name
	var error := deck_library.validation_error(deck.cards)
	%NewGameButton.disabled = error != "" or enemies.is_empty()
	if error != "":
		%ActiveDeck.text += "\n" + error

func _on_manage_decks_pressed() -> void:
	%MainMenu.hide()
	_deck_editor.open()

func _load_enemies(definitions: Dictionary, directory: String = "res://data/enemies") -> void:
	var discovered := {"enemies": [], "errors": []}
	if _modules.has("enemy_ai") and _modules.has("rules"):
		discovered = _modules.enemy_ai.discover(definitions, config.starting_hand, directory, _modules.rules.create_rules)
	enemies = discovered.enemies
	for error in discovered.errors:
		push_error(error)
	%Difficulty.clear()
	var selected_enemy := 0
	for i in range(enemies.size()):
		%Difficulty.add_item(enemies[i].display_name)
		if enemies[i].display_name == "Normal":
			selected_enemy = i
	%Difficulty.disabled = enemies.is_empty()
	if not _modules.has("enemy_ai"):
		%DifficultyDescription.text = "No AI opponents. Module " + _module_errors.enemy_ai
	elif enemies.is_empty():
		%DifficultyDescription.text = "No valid enemies are available. Check data/enemies configuration."
	else:
		%Difficulty.select(selected_enemy)
		_on_difficulty_selected(selected_enemy)

func _on_difficulty_selected(index: int) -> void:
	%DifficultyDescription.text = enemies[index].description

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_online_pressed() -> void:
	open_online(_modules.online.create_provider())

## Opens the shared lobby with an explicitly configured provider, never from AI mode.
func open_online(provider: MultiplayerProvider) -> void:
	_show_menu()
	_online_provider = provider
	add_child(provider)
	if _lobby == null:
		_lobby = _modules.online.create_lobby()
		$UI.add_child(_lobby)
		_lobby.closed.connect(_show_menu)
		_lobby.match_started.connect(_on_online_match_started)
	%MainMenu.hide()
	_lobby.setup(provider, session, deck_library, config, _modules.get("accounts"))

func _on_online_match_started() -> void:
	if session.view.is_empty():
		return
	match_active = true
	surrendered = false
	%HUD.show()
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	%ResultScreen.hide()
	%RestartButton.hide()
	%MatchDifficulty.text = "Online match"
	_render()

func _on_match_interrupted(reason: String) -> void:
	%DiceRoll.hide()
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	match_active = false
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%MainMenu.hide()
	%ResultTitle.text = "Match interrupted"
	%ResultMessage.text = reason
	%ResultSummary.text = "No result was recorded."
	%RestartButton.hide()
	%ResultScreen.show()
	%MenuButton.grab_focus()

func _on_surrender_pressed() -> void:
	if not match_active or session.view.winner != -1:
		return
	_close_pause_menu()
	surrendered = true
	session.surrender()

func _on_match_finished(winner: int) -> void:
	_close_card_details()
	_close_graveyard()
	_close_end_turn_confirmation()
	_close_pause_menu()
	var state := session.view
	%ResultTitle.text = "Victory!" if winner == session.local_player else "Defeat"
	%ResultTitle.modulate = Color(0.84, 0.69, 0.94) if winner == session.local_player else Color(0.95, 0.57, 0.54)
	%ResultMessage.text = "You have conquered the table." if winner == session.local_player else "Your opponent has won this round."
	if surrendered:
		%ResultMessage.text = "You surrendered. You can try again whenever you like."
	%ResultSummary.text = "%s · Turn %d\nLife remaining: you %d · opponent %d" % ["Online match" if session.role != MatchSession.Role.OFFLINE_AI else "Opponent: " + enemies[%Difficulty.selected].display_name, state.turn, maxi(0, state.players[session.local_player].life), maxi(0, state.players[1 - session.local_player].life)]
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%ResultScreen.show()
	if session.role == MatchSession.Role.OFFLINE_AI:
		%RestartButton.grab_focus()
	else:
		%MenuButton.grab_focus()

func _on_view_updated() -> void:
	selected = -1
	if match_active and (not session.input_enabled or session.view.active_player != session.local_player):
		_close_end_turn_confirmation()
	_render()

func _can_interact() -> bool:
	return match_active and session.input_enabled and not get_tree().paused and not %PauseMenu.visible and not %EndTurnConfirmation.visible

func _on_action_rejected(reason: String) -> void:
	%Hint.text = reason

func _render() -> void:
	if not match_active:
		return
	var state := session.view
	var local_player := session.local_player
	var was_rolling: bool = %DiceRoll.visible
	%DiceRoll.visible = state.opening
	%HUD.visible = not state.opening
	if state.opening:
		var opponent := "CPU" if session.role == MatchSession.Role.OFFLINE_AI else "Opponent"
		%DiceRoll.get_node("%OpponentName").text = opponent
		%DiceRoll.get_node("%PlayerRoll").text = str(state.opening_rolls[local_player])
		%DiceRoll.get_node("%OpponentRoll").text = str(state.opening_rolls[1 - local_player])
		%DiceRoll.get_node("%RollResult").text = "You go first!" if state.active_player == local_player else opponent + " goes first!"
		%DiceRoll.grab_focus()
		return
	if was_rolling:
		%PlayerGraveyardButton.grab_focus()
	zones[0][1].allow_card_movement = _can_interact() and state.active_player == local_player
	var wanted := {}
	var zone_names := ["deck", "hand", "board", "resources", "discard"]
	for side in range(2):
		var player := local_player if side == 0 else 1 - local_player
		for i in range(zone_names.size()):
			var container: CardContainer = zones[side][i]
			var zone: String = zone_names[i]
			var hidden: bool = zone == "deck" or (zone == "hand" and side == 1)
			var ids: Array = []
			if hidden:
				for index in range(state.players[player][zone + "_count"]):
					ids.append("hidden_%d_%s_%d" % [side, zone, index])
			else:
				ids = state.players[player][zone]
			for id in ids:
				wanted[id] = true
				if not views.has(id):
					var card: Card
					if hidden:
						card = preload("res://client/cards/hidden_card.tscn").instantiate()
						card.card_size = card_manager.card_size
						container.get_node("Cards").add_child(card)
						container.add_card(card)
						card.back_face_texture.texture = card_manager.card_factory.back_image
					else:
						card = card_manager.card_factory.create_card(state.cards[id].name, container)
					card.set_meta("id", -1 if hidden else id)
					views[id] = card
				var card: Card = views[id]
				if card.card_container != container:
					card.card_container.remove_card(card)
					container.add_card(card)
				card.set_meta("player", side)
				card.set_meta("zone", zone)
			container.update_card_ui()
	for id in views.keys():
		if not wanted.has(id):
			var card: Card = views[id]
			card.card_container.remove_card(card)
			card.queue_free()
			views.erase(id)
	if inspected != -1 and not state.cards.has(inspected):
		_close_card_details()
	for id in views:
		var card: Card = views[id]
		if not state.cards.has(id):
			card.show_front = false
			card.can_be_interacted_with = false
			continue
		var data: Dictionary = state.cards[id]
		var zone: String = card.get_meta("zone")
		card.show_front = zone != "deck" and (zone != "hand" or data.owner == session.local_player)
		card.can_be_interacted_with = _can_interact() and state.active_player == session.local_player and (zone == "board" or (zone == "hand" and data.owner == session.local_player))
		card.get_node("%CardTitle").text = data.title
		card.get_node("%Cost").text = str(int(data.cost))
		card.get_node("%Attack").text = "ATK %d" % data.attack if data.type == "unit" else ""
		card.get_node("%Health").text = "HP %d" % data.health if data.type == "unit" else ""
		card.get_node("FrontFace/TextureRect/Essentials/Footer").visible = data.type == "unit"
		card.get_node("%Art").anchor_bottom = 0.78 if data.type == "unit" else 0.9
		card.get_node("%UnavailableOverlay").visible = (zone == "hand" and data.owner == session.local_player and data.cost > state.players[session.local_player].energy) or (zone == "board" and not data.ready)
		card.modulate = Color(0.88, 0.72, 1.0) if id == selected else Color.WHITE
	for player in range(2):
		var prefix := "Player" if player == 0 else "Computer"
		var data: Dictionary = state.players[session.local_player if player == 0 else 1 - session.local_player]
		get_node("%" + prefix + "Info").text = "%s\nLife %d\nEnergy %d/%d" % ["YOU" if player == 0 else (enemies[%Difficulty.selected].display_name if session.role == MatchSession.Role.OFFLINE_AI else "OPPONENT"), maxi(0, data.life), data.energy, data.max_energy]
		get_node("%" + prefix + "Cards").text = "Deck %d   ·   Hand %d" % [data.deck_count, data.hand_count]
		get_node("%" + prefix + "GraveyardLabel").text = "GRAVEYARD · %d" % data.discard.size()
		var life_bar: ProgressBar = get_node("%" + prefix + "Life")
		life_bar.max_value = state.settings.life
		life_bar.value = data.life
	%Status.text = "Turn %d\n%s\n%s" % [state.turn, "Your turn" if state.active_player == session.local_player else ("Opponent is thinking…" if session.role == MatchSession.Role.OFFLINE_AI else "Opponent’s turn"), "Main phase" if state.phase == "main" else "Combat"]
	if state.winner != -1:
		%Status.text = "Victory!" if state.winner == session.local_player else "Defeat"
	var human: bool = _can_interact() and state.active_player == session.local_player
	%AdvanceButton.disabled = not human or not _has_ready_attackers()
	%EndTurnButton.disabled = not human
	%AdvanceButton.text = "Combat" if state.phase == "main" else "End combat"
	%SurrenderButton.disabled = not session.input_enabled
	if selected == -1:
		if state.winner != -1:
			%Hint.text = "Match finished. Play again or return to the menu."
		elif not human:
			%Hint.text = "Your opponent is playing. Your actions will be available on your next turn."
		elif state.phase == "main":
			%Hint.text = "Play a resource to gain energy, then summon units or cast spells. When ready, advance to combat."
		else:
			%Hint.text = "Select a unit without a dark overlay, then an enemy target. Click the opponent avatar to attack directly when no unit protects them."
	if inspected != -1:
		show_card_details(views[inspected])
	if graveyard_player != -1:
		_refresh_graveyard()
	_update_selection_controls()
	if human and get_viewport().gui_get_focus_owner() == null:
		%EndTurnButton.grab_focus()

func _has_ready_attackers() -> bool:
	var state := session.view
	for id in state.players[session.local_player].board:
		if state.cards[id].ready:
			return true
	return false

## Opens the inspector for a face-up card without revealing hidden information.
func show_card_details(card: Card) -> void:
	if not match_active or session.view.winner != -1 or not card.show_front or %PauseMenu.visible or %EndTurnConfirmation.visible:
		_close_card_details()
		return
	var changed: bool = inspected != card.get_meta("id")
	inspected = card.get_meta("id")
	var data: Dictionary = session.view.cards[inspected]
	%DetailTitle.text = data.title
	%DetailCost.text = "Cost %d" % data.cost
	%DetailType.text = str(data.type).capitalize()
	%DetailArt.texture = card.get_node("%Art").texture
	%DetailStats.visible = data.type == "unit"
	if data.type == "unit":
		var status: String = "In graveyard" if card.get_meta("zone") == "discard" else ("Ready to attack" if data.ready else "Not ready to attack")
		%DetailStats.text = "Attack %d   ·   Life %d / %d\n%s" % [data.attack, maxi(0, data.health), data.get("max_health", card.card_info.health), status]
		if not data.get("keywords", []).is_empty():
			%DetailStats.text += "\n" + " · ".join(data.keywords.map(func(keyword: String) -> String: return keyword.capitalize()))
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
	var cards: Array = session.view.players[session.local_player if graveyard_player == 0 else 1 - session.local_player].discard.duplicate()
	cards.reverse()
	%GraveyardTitle.text = "%s graveyard · %d card%s" % ["Your" if graveyard_player == 0 else ("CPU" if session.role == MatchSession.Role.OFFLINE_AI else "Opponent"), cards.size(), "" if cards.size() == 1 else "s"]
	for id in cards:
		var data: Dictionary = session.view.cards[id]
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
	if player != -1 and match_active and session.view.winner == -1:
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
	if not match_active or session.view.opening or session.view.winner != -1:
		return
	_close_card_details()
	pause_focus = get_viewport().gui_get_focus_owner()
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%PauseMenu.show()
	_render()
	get_tree().paused = session.role == MatchSession.Role.OFFLINE_AI
	%ResumeButton.grab_focus()

func _close_pause_menu() -> void:
	var was_open: bool = %PauseMenu.visible
	%PauseMenu.hide()
	get_tree().paused = false
	%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	if was_open and match_active and session.view.winner == -1:
		_render()
		if pause_focus != null:
			pause_focus.grab_focus()
		else:
			%PlayerGraveyardButton.grab_focus()
	pause_focus = null

func select_card(card: Card) -> void:
	var id: int = card.get_meta("id")
	var state := session.view
	if not _can_interact() or state.active_player != session.local_player:
		return
	if state.cards[id].owner != session.local_player or (selected != -1 and session.available_actions.has(_selected_action(id))):
		_submit_selected(id)
	else:
		selected = id
		%Hint.text = "Selected: %s. Play it on your side, or target a unit or the opponent avatar." % state.cards[id].title
		for key in views:
			views[key].modulate = Color(0.88, 0.72, 1.0) if views[key].get_meta("id") == id else Color.WHITE
		_update_selection_controls()

func _update_selection_controls() -> void:
	%PlayButton.disabled = true
	%ComputerAvatar.disabled = true
	var state := session.view
	if selected == -1 or not _can_interact() or state.active_player != session.local_player:
		return
	var legal: Array = session.available_actions
	var play := {"type": "play", "card": selected, "target": -1}
	var attack := {"type": "attack", "card": selected, "target": -1}
	%PlayButton.disabled = not legal.has(play)
	%ComputerAvatar.disabled = not (legal.has(attack) or (state.cards[selected].type == "spell" and legal.has(play)))

func _selected_action(target: int) -> Dictionary:
	var state := session.view
	return {"type": "attack" if state.phase == "combat" else "play", "card": selected, "target": target}

func _submit_selected(target: int) -> void:
	if selected != -1:
		_perform(_selected_action(target))

func _perform(action: Dictionary) -> void:
	if not _can_interact():
		return
	if session.submit_action(action):
		%Hint.text = "Action resolved."

func can_drop(card: Card, container: CardContainer) -> bool:
	if not _can_interact() or session.view.active_player != session.local_player or card.get_meta("player") != 0:
		return false
	var action := _drop_action(card, container)
	return session.available_actions.has(action)

func _drop_action(card: Card, container: CardContainer) -> Dictionary:
	var data: Dictionary = session.view.cards[card.get_meta("id")]
	var target := -1
	if container == $ComputerBoard:
		for id in session.view.players[1 - session.local_player].board:
			if views[id].get_global_rect().has_point(get_global_mouse_position()):
				target = id
	elif container == $PlayerBoard and data.type == "spell":
		for id in session.view.players[session.local_player].board:
			if views[id].get_global_rect().has_point(get_global_mouse_position()):
				target = id
		if target == -1:
			return {}
	elif not ((container == $PlayerBoard and data.type == "unit") or (container == $PlayerResources and data.type == "resource")):
		return {}
	return {"type": "attack" if session.view.phase == "combat" else "play", "card": data.id, "target": target}

func drop_card(card: Card, container: CardContainer) -> bool:
	var action := _drop_action(card, container)
	if not can_drop(card, container):
		return false
	_perform(action)
	return true

func _on_play_pressed() -> void:
	_submit_selected(-1)

func _on_advance_pressed() -> void:
	if session.view.phase == "combat":
		_on_end_turn_pressed()
	elif _has_ready_attackers():
		_perform({"type": "advance"})

func _on_end_turn_pressed() -> void:
	var state := session.view
	if not _can_interact() or state.active_player != session.local_player:
		return
	if not skip_attack_warning and _has_ready_attackers():
		_close_graveyard()
		_close_card_details()
		%HUD.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		%EndTurnConfirmation.show()
		get_tree().paused = session.role == MatchSession.Role.OFFLINE_AI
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
