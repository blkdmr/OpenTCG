extends SceneTree

var failed: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main = load("res://client/board/main.tscn").instantiate()
	main.match_seed = 3
	main.deck_save_path = "user://test-duel-scene-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	await process_frame
	check(main.get_node("%MainMenu").visible and main.views.is_empty(), "menu opens before dealing")
	check(not main.get_node("%HUD").visible, "HUD hidden in menu")
	check(root.gui_get_focus_owner() == main.get_node("%NewGameButton"), "menu has initial keyboard focus")
	check(main.enemies.size() == 10 and main.get_node("%Difficulty").get_item_text(main.get_node("%Difficulty").selected) == "Normal", "menu discovers enemies and initially selects Normal")
	check(main.get_node("%DifficultyDescription").text == main.enemies[main.get_node("%Difficulty").selected].description, "menu reads the description from the selected INI")
	var empty_enemies := "user://empty-enemies-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(empty_enemies)
	main._load_enemies(main.deck_library.definitions, empty_enemies)
	main._update_active_deck()
	check(main.get_node("%NewGameButton").disabled and main.get_node("%Difficulty").disabled and main.get_node("%DifficultyDescription").text.contains("No valid enemies"), "no valid enemies disables offline start with a visible message")
	main._on_new_game_pressed()
	check(main.session.view.is_empty() and not main.match_active, "offline start stays inactive without valid enemies")
	DirAccess.make_dir_recursive_absolute(empty_enemies + "/only")
	var fallback_ini := FileAccess.open(empty_enemies + "/only/behavior.ini", FileAccess.WRITE)
	fallback_ini.store_string(FileAccess.get_file_as_string("res://data/enemies/easy/behavior.ini"))
	fallback_ini.close()
	var fallback_deck := FileAccess.open(empty_enemies + "/only/deck.csv", FileAccess.WRITE)
	fallback_deck.store_string(FileAccess.get_file_as_string("res://data/enemies/easy/deck.csv"))
	fallback_deck.close()
	main._load_enemies(main.deck_library.definitions, empty_enemies)
	main._update_active_deck()
	check(not main.get_node("%NewGameButton").disabled and main.get_node("%Difficulty").selected == 0 and main.enemies[0].display_name == "Easy", "menu selects the first valid enemy when Normal is absent")
	DirAccess.remove_absolute(empty_enemies + "/only/behavior.ini")
	DirAccess.remove_absolute(empty_enemies + "/only/deck.csv")
	DirAccess.remove_absolute(empty_enemies + "/only")
	DirAccess.remove_absolute(empty_enemies)
	main._load_enemies(main.deck_library.definitions)
	main._update_active_deck()
	main.get_node("%NewGameButton").pressed.emit()
	check(main.get_node("%DiceRoll").visible and not main.get_node("%HUD").visible, "start reveals opening dice before the table")
	check(not main.session.input_enabled, "dice reveal blocks human input")
	main.session._process(MatchSession.OPENING_DURATION)
	check(not main.get_node("%MainMenu").visible and main.get_node("%HUD").visible, "start opens table")
	main.computer_delay = 0.02
	await create_timer(0.8).timeout
	check(main.views.size() == 40, "40 visual cards")
	check(main.session._turn_manager.rules.state.players[0].hand.size() == 6, "first turn draw visible")
	check(main.get_node("%ComputerAvatar").disabled, "CPU avatar needs a selected legal card")
	check(main.get_node("%AdvanceButton").disabled, "combat is disabled without ready units")
	for id in main.session._turn_manager.rules.state.players[0].hand:
		var data: Dictionary = main.session._turn_manager.rules.state.cards[id]
		check(visible_card(main, id).get_node("%UnavailableOverlay").visible == (data.cost > 0), "opening hand dims only unaffordable cards")
	check(main.get_node("%PlayerAvatar").disabled, "own avatar cannot be targeted by friendly damage")
	for prefix in ["Player", "Computer"]:
		check(main.get_node("%" + prefix + "Info").text.contains("Life 20\nEnergy 0/0"), "avatar panel shows initial life and energy")
	for card in main.get_node("ComputerHand/Cards").get_children():
		check(not card.show_front and not card.can_be_interacted_with and card.card_info.is_empty() and card.card_name == "", "enemy hand is anonymous and protected")
	var unit: Card
	for id in main.session._turn_manager.rules.state.players[0].hand:
		if main.session._turn_manager.rules.state.cards[id].type == "unit":
			unit = visible_card(main, id)
	check(unit != null, "opening hand has a unit to inspect")
	if unit != null:
		check(unit.size == unit.card_size, "card mouse area matches its visible size")
		if DisplayServer.get_name() == "headless":
			unit.mouse_entered.emit()
		else:
			await motion(unit.global_position + unit.card_size / 2)
		check(main.get_node("%CardDetails").visible and main.inspected == unit.get_meta("id"), "hover opens card details")
		var data: Dictionary = main.session._turn_manager.rules.state.cards[main.session._projection._internal_ids[unit.get_meta("id")]]
		check(main.get_node("%DetailTitle").text == data.title, "inspector shows hovered card")
		var effect: String = data.effect_text
		data.effect_text = "A long effect that must remain readable. ".repeat(80)
		refresh(main)
		main.show_card_details(unit)
		await process_frame
		await process_frame
		check(main.get_node("%DetailEffect").text == data.effect_text, "long effect remains complete")
		var scroll: ScrollContainer = main.get_node("%DetailScroll")
		check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "long descriptions can scroll")
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		if DisplayServer.get_name() == "headless":
			unit._on_gui_input(wheel)
		else:
			wheel.position = unit.get_global_rect().get_center()
			wheel.global_position = wheel.position
			root.push_input(wheel, true)
			wheel.pressed = false
			root.push_input(wheel, true)
			await process_frame
		check(scroll.scroll_vertical > 0, "card details scroll while the pointer stays on the card")
		check(main.get_viewport_rect().encloses(main.get_node("%CardDetails").get_global_rect()), "inspector stays inside viewport")
		data.effect_text = effect
		data.health -= 1
		refresh(main)
		check(unit.get_node("%Health").text == "HP %d" % data.health, "card shows current life after damage")
		check(main.get_node("%DetailStats").text.contains("Life %d / %d" % [data.health, unit.card_info.health]), "open inspector refreshes current life")
		data.health += 1
		refresh(main)
		if DisplayServer.get_name() != "headless":
			await create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/duel-card-details.png")
		var hidden: Card = main.get_node("ComputerHand/Cards").get_child(0)
		hidden.mouse_entered.emit()
		check(not main.get_node("%CardDetails").visible and main.inspected == -1, "hover never reveals an enemy hand")
		main.show_card_details(unit)
		if DisplayServer.get_name() == "headless":
			unit.mouse_exited.emit()
		else:
			await motion(Vector2.ZERO)
		refresh(main)
		check(not main.get_node("%CardDetails").visible, "leaving the card closes the inspector without a close button")
	check(not main.get_node("%SurrenderButton").is_visible_in_tree(), "surrender is hidden during normal play")
	var previous_focus: Control = root.gui_get_focus_owner()
	await key(KEY_ESCAPE)
	check(main.get_node("%PauseMenu").visible and paused, "Escape opens a dedicated pause menu")
	check(root.gui_get_focus_owner() == main.get_node("%ResumeButton"), "pause menu starts on resume")
	var paused_state := var_to_str(main.session._turn_manager.rules.state.players)
	main._on_end_turn_pressed()
	check(paused_state == var_to_str(main.session._turn_manager.rules.state.players), "pause blocks match actions")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() == main.get_node("%SurrenderButton"), "pause menu reaches surrender")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() == main.get_node("%ResumeButton"), "pause menu keeps keyboard focus inside")
	await key(KEY_ESCAPE)
	check(not main.get_node("%PauseMenu").visible and not paused, "Escape resumes the match")
	check(root.gui_get_focus_owner() == previous_focus, "resume restores the previous game control")
	var resource: Card
	for id in main.session._turn_manager.rules.state.players[0].hand:
		if main.session._turn_manager.rules.state.cards[id].type == "resource":
			resource = visible_card(main, id)
	check(resource != null, "demo seed has a playable resource")
	if resource != null:
		check(main.can_drop(resource, main.get_node("PlayerResources")), "legal resource drop accepted")
		check(not main.can_drop(resource, main.get_node("PlayerBoard")), "wrong zone rejects drop")
		if DisplayServer.get_name() == "headless":
			main.select_card(resource)
			main._on_play_pressed()
		else:
			var origin: Vector2 = resource.global_position + resource.card_size / 2
			var target: Vector2 = main.get_node("PlayerResources").global_position + resource.card_size / 2
			await motion(origin)
			await create_timer(0.2).timeout
			await button(origin, true)
			check(resource.current_state == DraggableObject.DraggableState.HOLDING, "mouse starts card drag")
			await motion(target)
			await button(target, false)
			await create_timer(0.4).timeout
		await process_frame
		check(main.session._turn_manager.rules.state.players[0].energy == 1, "click selection pays through rules")
		check(resource.card_container == main.get_node("PlayerResources"), "view follows logical zone")
		check(main.get_node("%PlayerInfo").text.contains("Energy 1/1"), "avatar panel updates energy after resource play")
	main._on_end_turn_pressed()
	check(main.session._turn_manager.rules.state.active_player == 1, "computer begins")
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	await create_timer(0.3).timeout
	check(main.session._turn_manager.rules.state.active_player == 0 and main.session._turn_manager.rules.state.turn == 1, "restart cancels pending AI")
	check(main.views.size() == 40, "restart replaces visual cards")
	main._on_end_turn_pressed()
	await create_timer(2.0).timeout
	check(main.session._turn_manager.rules.state.active_player == 0, "computer finishes its turn")
	check(not main.get_node("%EndTurnButton").disabled, "human controls restored")
	check(main.get_node("%AdvanceButton").disabled, "empty battlefield keeps combat disabled after AI turn")
	check(root.gui_get_focus_owner() != null, "keyboard focus restored after AI turn")
	main.computer_delay = 0.2
	main._on_end_turn_pressed()
	await key(KEY_ESCAPE)
	check(paused and main.get_node("%SurrenderButton").is_visible_in_tree(), "pause menu offers surrender during the AI turn")
	var frozen := var_to_str(main.session._turn_manager.rules.state.players)
	await create_timer(0.3).timeout
	check(frozen == var_to_str(main.session._turn_manager.rules.state.players), "pause freezes pending AI decisions")
	main.get_node("%SurrenderButton").pressed.emit()
	await process_frame
	check(main.session._turn_manager.rules.state.winner == 1, "surrender works during AI turn")
	check(not paused and not main.get_node("%PauseMenu").visible, "surrender exits the pause menu")
	check(main.get_node("%ResultScreen").visible and main.get_node("%ResultTitle").text == "Defeat", "surrender shows defeat screen")
	check(main.get_node("%ResultMessage").text.begins_with("You surrendered"), "concession explained")
	check(root.gui_get_focus_owner() == main.get_node("%RestartButton"), "result has keyboard focus")
	check(main.get_node("%AdvanceButton").disabled and main.get_node("%SurrenderButton").disabled, "finished match controls disabled")
	var finished := var_to_str(main.session._turn_manager.rules.state.players)
	await create_timer(0.3).timeout
	check(finished == var_to_str(main.session._turn_manager.rules.state.players), "surrender cancels pending AI")
	main.get_node("%RestartButton").pressed.emit()
	main.session._process(MatchSession.OPENING_DURATION)
	await process_frame
	check(main.session._turn_manager.rules.state.winner == -1 and main.views.size() == 40, "replay creates fresh match")
	check(not main.get_node("%ResultScreen").visible and main.get_node("%HUD").visible, "replay closes result overlay")
	main._on_surrender_pressed()
	main.get_node("%MenuButton").pressed.emit()
	await process_frame
	check(main.get_node("%MainMenu").visible and main.views.is_empty(), "return to menu clears table")
	check(root.gui_get_focus_owner() == main.get_node("%NewGameButton"), "menu focus restored")
	for difficulty in range(main.enemies.size()):
		main.get_node("%Difficulty").select(difficulty)
		main.get_node("%Difficulty").item_selected.emit(difficulty)
		main.get_node("%NewGameButton").pressed.emit()
		main.session._process(MatchSession.OPENING_DURATION)
		check(main.session._opponent == main.enemies[difficulty], "menu selects the configured enemy")
		check(main.get_node("%MatchDifficulty").text == "Opponent: " + main.enemies[difficulty].display_name, "pause menu names the selected enemy")
		check(main.get_node("%ComputerInfo").text.begins_with(main.enemies[difficulty].display_name + "\n"), "opponent avatar names the selected enemy")
		main._on_surrender_pressed()
		check(main.get_node("%ResultSummary").text.begins_with("Opponent: " + main.enemies[difficulty].display_name), "results name the selected enemy")
		main.get_node("%MenuButton").pressed.emit()
	for i in range(main.enemies.size()):
		if main.enemies[i].display_name == "Normal":
			main.get_node("%Difficulty").select(i)
	# Direct attacks use the avatar only when no enemy creature blocks them.
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	var combat_state: MatchState = main.session._turn_manager.rules.state
	var fighters: Array[int] = [-1, -1]
	for id in combat_state.cards:
		var card: Dictionary = combat_state.cards[id]
		if card.name == "soldier" and fighters[card.owner] == -1:
			fighters[card.owner] = id
	for player in range(2):
		for zone in ["deck", "hand", "board", "resources", "discard"]:
			combat_state.players[player][zone].erase(fighters[player])
		combat_state.players[player].board.append(fighters[player])
	combat_state.cards[fighters[0]].ready = true
	combat_state.phase = "combat"
	refresh(main)
	main.select_card(visible_card(main, fighters[0]))
	check(main.get_node("%ComputerAvatar").disabled, "enemy creature blocks direct avatar attacks")
	combat_state.players[1].board.erase(fighters[1])
	combat_state.players[1].discard.append(fighters[1])
	refresh(main)
	var avatar: Button = main.get_node("%ComputerAvatar")
	check(not avatar.disabled, "empty enemy battlefield enables avatar attack")
	avatar.grab_focus()
	check(root.gui_get_focus_owner() == avatar, "legal avatar target supports keyboard focus")
	var attack := InputEventAction.new()
	attack.action = "ui_accept"
	attack.pressed = true
	root.push_input(attack, true)
	attack = InputEventAction.new()
	attack.action = "ui_accept"
	root.push_input(attack, true)
	await process_frame
	check(combat_state.players[1].life == 20 - combat_state.cards[fighters[0]].attack, "avatar activation resolves direct attack")
	check(main.get_node("%ComputerLife").value == combat_state.players[1].life, "avatar life bar follows damage")
	check(avatar.disabled and main.selected == -1, "resolved attack clears avatar targeting")
	check(visible_card(main, fighters[0]).get_node("%UnavailableOverlay").visible, "attacking dims the exhausted unit")
	check(main.get_node("%AdvanceButton").disabled, "using the last attack disables the combat button")
	# Both graveyards are public, inspectable and updated as actions resolve.
	if DisplayServer.get_name() == "headless":
		main.get_node("%PlayerGraveyardButton").pressed.emit()
	else:
		var graveyard_button: Button = main.get_node("%PlayerGraveyardButton")
		await motion(graveyard_button.get_global_rect().get_center())
		await button(graveyard_button.get_global_rect().get_center(), true)
		await button(graveyard_button.get_global_rect().get_center(), false)
	check(main.get_node("%GraveyardPanel").visible and main.get_node("%GraveyardEmpty").visible, "empty graveyard can be opened")
	check(root.gui_get_focus_owner() == main.get_node("%CloseGraveyard"), "empty graveyard gives focus to close")
	main.get_node("%CloseGraveyard").pressed.emit()
	check(root.gui_get_focus_owner() == main.get_node("%PlayerGraveyardButton"), "closing restores graveyard button focus")
	if DisplayServer.get_name() == "headless":
		main.get_node("%ComputerGraveyardButton").pressed.emit()
	else:
		var pile: Button = main.get_node("%ComputerGraveyardButton")
		await motion(pile.get_global_rect().get_center())
		await button(pile.get_global_rect().get_center(), true)
		await button(pile.get_global_rect().get_center(), false)
	var graveyard_list: ItemList = main.get_node("%GraveyardList")
	check(graveyard_list.item_count == 1 and graveyard_list.get_item_metadata(0) == visible_card(main, fighters[1]).get_meta("id"), "CPU graveyard lists the destroyed unit")
	check(main.inspected == visible_card(main, fighters[1]).get_meta("id") and main.get_node("%CardDetails").visible, "graveyard selection opens card details")
	check(not visible_card(main, fighters[1]).can_be_interacted_with, "graveyard cards cannot be played or attacked")
	var graveyard_spell := -1
	for id in combat_state.cards:
		if combat_state.cards[id].owner == 0 and combat_state.cards[id].type == "spell":
			graveyard_spell = id
			break
	for zone in ["deck", "hand", "board", "resources", "discard"]:
		combat_state.players[0][zone].erase(graveyard_spell)
	combat_state.players[0].hand.append(graveyard_spell)
	combat_state.players[0].energy = 10
	combat_state.phase = "main"
	refresh(main)
	main.get_node("%PlayerGraveyardButton").pressed.emit()
	main.session._turn_manager.submit(0, {"type": "play", "card": graveyard_spell, "target": -1})
	await process_frame
	check(graveyard_list.item_count == 1 and graveyard_list.get_item_metadata(0) == visible_card(main, graveyard_spell).get_meta("id"), "open graveyard updates after a spell resolves")
	check(visible_card(main, graveyard_spell).card_container == main.get_node("PlayerGraveyard"), "resolved spell view belongs to the graveyard")
	check(main.get_node("%PlayerGraveyardLabel").text == "GRAVEYARD · 1", "graveyard counter updates")
	check(visible_card(main, graveyard_spell).is_visible_in_tree() and visible_card(main, graveyard_spell).show_front, "resolved spell remains visible in the physical graveyard pile")
	graveyard_list.select(0)
	graveyard_list.item_selected.emit(0)
	check(main.inspected == visible_card(main, graveyard_spell).get_meta("id"), "resolved spell can be inspected")
	check(combat_state.players[0].board.has(fighters[0]), "attacking units stay on the battlefield")
	combat_state.players[1].discard.erase(fighters[1])
	combat_state.players[1].board.append(fighters[1])
	combat_state.cards[fighters[0]].ready = true
	combat_state.phase = "combat"
	main.session._turn_manager.submit(0, {"type": "attack", "card": fighters[0], "target": fighters[1]})
	await process_frame
	check(graveyard_list.item_count == 2 and graveyard_list.get_item_metadata(0) == visible_card(main, fighters[0]).get_meta("id"), "destroyed unit appears first in its owner's graveyard")
	check(graveyard_list.get_item_metadata(graveyard_list.get_selected_items()[0]) == visible_card(main, graveyard_spell).get_meta("id"), "live refresh preserves selected card")
	check(visible_card(main, fighters[0]).card_container == main.get_node("PlayerGraveyard"), "destroyed unit view moves to graveyard")
	await key(KEY_ESCAPE)
	check(not main.get_node("%GraveyardPanel").visible, "cancel closes the graveyard")
	main.get_node("%ComputerGraveyardButton").pressed.emit()
	main._on_surrender_pressed()
	check(not main.get_node("%GraveyardPanel").visible, "match end closes graveyard browser")
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	main.get_node("%PlayerGraveyardButton").pressed.emit()
	check(graveyard_list.item_count == 0 and main.get_node("%GraveyardEmpty").visible, "new match clears graveyard list")
	main.get_node("%CloseGraveyard").pressed.emit()
	# Warn before ending either phase while an attack is still available.
	var warning_state: MatchState = main.session._turn_manager.rules.state
	var ready_unit := -1
	for id in warning_state.cards:
		if warning_state.cards[id].owner == 0 and warning_state.cards[id].type == "unit":
			ready_unit = id
			break
	for zone in ["deck", "hand"]:
		warning_state.players[0][zone].erase(ready_unit)
	warning_state.players[0].board.append(ready_unit)
	refresh(main)
	check(visible_card(main, ready_unit).get_node("%UnavailableOverlay").visible, "newly summoned unit is dimmed")
	check(main.get_node("%AdvanceButton").disabled, "unready units do not enable combat")
	main._on_advance_pressed()
	check(warning_state.phase == "main", "combat cannot start without a ready unit")
	warning_state.cards[ready_unit].ready = true
	refresh(main)
	check(not visible_card(main, ready_unit).get_node("%UnavailableOverlay").visible, "ready unit has no dark overlay")
	check(not main.get_node("%AdvanceButton").disabled, "ready unit enables combat")
	check(not main.skip_attack_warning and not main.get_node("%DontAskAgain").button_pressed, "attack warning is enabled by default")
	main._on_end_turn_pressed()
	check(main.get_node("%EndTurnConfirmation").visible and paused and warning_state.turn == 1, "main phase end waits for confirmation")
	check(root.gui_get_focus_owner() == main.get_node("%CancelEndTurn"), "warning focuses No by default")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() == main.get_node("%ConfirmEndTurn"), "keyboard reaches Yes")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() == main.get_node("%DontAskAgain"), "warning keeps keyboard focus inside")
	main._perform({"type": "advance"})
	check(warning_state.phase == "main", "warning blocks underlying match actions")
	await key(KEY_ESCAPE)
	check(not main.get_node("%EndTurnConfirmation").visible and not paused and warning_state.turn == 1, "Escape cancels ending the turn")
	main._on_end_turn_pressed()
	main.get_node("%CancelEndTurn").pressed.emit()
	check(warning_state.active_player == 0 and not paused, "No keeps the current turn")
	main._on_advance_pressed()
	await process_frame
	check(warning_state.phase == "combat", "ready units allow entering combat")
	main._on_advance_pressed()
	check(main.get_node("%EndTurnConfirmation").visible, "End combat also warns about unused attacks")
	main.get_node("%ConfirmEndTurn").pressed.emit()
	check(warning_state.active_player == 1 and not paused, "Yes ends the turn")
	check(not main.skip_attack_warning, "confirmation keeps future warnings enabled by default")
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	warning_state = main.session._turn_manager.rules.state
	for zone in ["deck", "hand"]:
		warning_state.players[0][zone].erase(ready_unit)
	warning_state.players[0].board.append(ready_unit)
	warning_state.cards[ready_unit].ready = true
	refresh(main)
	main._on_end_turn_pressed()
	main.get_node("%DontAskAgain").button_pressed = true
	main.get_node("%CancelEndTurn").pressed.emit()
	check(main.skip_attack_warning, "checkbox remembers the choice even when declining to pass")
	main._on_end_turn_pressed()
	check(warning_state.active_player == 1 and not main.get_node("%EndTurnConfirmation").visible, "remembered preference skips the warning")
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	check(main.skip_attack_warning, "warning preference persists across matches in this session")
	main.skip_attack_warning = false
	main.get_node("%DontAskAgain").button_pressed = false
	# Resolve lethal spells through the real rules for both possible winners.
	for winner in range(2):
		main._on_new_game_pressed()
		main.session._process(MatchSession.OPENING_DURATION)
		if winner == 1:
			main._on_end_turn_pressed()
		var state: MatchState = main.session._turn_manager.rules.state
		var bolt: int = -1
		for id in state.cards:
			if state.cards[id].owner == winner and state.cards[id].type == "spell":
				bolt = id
				break
		for zone in ["deck", "hand", "board", "resources", "discard"]:
			state.players[winner][zone].erase(bolt)
		state.players[winner].hand.append(bolt)
		state.players[winner].energy = 10
		state.players[1 - winner].life = 1
		if winner == 0:
			state.players[0].energy = 0
			refresh(main)
			main.select_card(visible_card(main, bolt))
			check(avatar.disabled, "unaffordable spell cannot target avatar")
			check(visible_card(main, bolt).get_node("%UnavailableOverlay").visible, "unaffordable spell is dimmed")
			state.players[0].energy = 10
			refresh(main)
			check(not avatar.disabled, "affordable spell enables avatar target")
			check(not visible_card(main, bolt).get_node("%UnavailableOverlay").visible, "gaining energy clears the cost overlay")
			if DisplayServer.get_name() == "headless":
				avatar.pressed.emit()
			else:
				var target: Vector2 = avatar.get_global_rect().get_center()
				await motion(target)
				await button(target, true)
				await button(target, false)
		else:
			main.session._turn_manager.submit(winner, {"type": "play", "card": bolt, "target": -1})
		await process_frame
		check(main.get_node("%ResultScreen").visible, "lethal action shows result")
		check(main.get_node("%ResultTitle").text == ("Victory!" if winner == 0 else "Defeat"), "result matches winner")
		check(main.session._turn_manager.rules.get_legal_actions().is_empty(), "finished match blocks further actions")
	main.get_node("%RestartButton").pressed.emit()
	main.session._process(MatchSession.OPENING_DURATION)
	main.computer_delay = 0.02
	await create_timer(0.8).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/duel.png")
	# The same board maps logical seat 1 to the player's controls and bottom zones.
	main._show_menu()
	main.get_node("%MainMenu").hide()
	main.get_node("%HUD").show()
	main.match_active = true
	main.computer_delay = 5.0
	main.session.start_offline(main.deck_library.definitions, 1, main.config, {"resource": 8}, main.enemies[main.get_node("%Difficulty").selected], 1)
	main.session._process(MatchSession.OPENING_DURATION)
	var second_seat: MatchState = main.session._turn_manager.rules.state
	second_seat.active_player = 1
	second_seat.players[0].life = 7
	second_seat.players[1].life = 13
	refresh(main)
	check(main.get_node("%PlayerInfo").text.contains("Life 13") and main.get_node("%ComputerInfo").text.contains("Life 7"), "avatar stats map the second seat to the local player")
	var local_card: Card = visible_card(main, second_seat.players[1].hand[0])
	check(local_card.card_container == main.get_node("PlayerHand") and local_card.show_front, "second seat hand appears face up at the bottom")
	check(main.can_drop(local_card, main.get_node("PlayerResources")), "second seat uses the same drop validation")
	main.select_card(local_card)
	main._on_play_pressed()
	check(second_seat.players[1].energy == 1 and second_seat.players[0].energy == 0, "second seat input resolves for the correct player")
	for container in [main.get_node("PlayerDeck"), main.get_node("ComputerDeck"), main.get_node("ComputerHand")]:
		for card in container.get_node("Cards").get_children():
			check(card.card_name == "" and card.card_info.is_empty() and card.get_meta("id") == -1 and not card.has_node("%Art"), "hidden visual nodes carry no card identity or illustration")
	main._on_surrender_pressed()
	check(second_seat.winner == 0 and main.get_node("%ResultTitle").text == "Defeat", "second seat results use the local perspective")
	main._show_menu()
	check(main.session.view.is_empty() and main.views.is_empty(), "menu releases the session and anonymous cards")
	await _check_friendly_spells(main)
	main.match_seed = 0
	var random_openings := {}
	for match_index in range(6):
		main._on_new_game_pressed()
		random_openings[var_to_str(main.session._turn_manager.rules.state.players)] = true
		check(main.get_node("%DiceRoll").visible and main.session.view.opening, "each random AI match presents its opening dice")
		main._show_menu()
		check(not main.get_node("%DiceRoll").visible, "leaving during the reveal closes the dice screen")
	check(random_openings.size() > 1, "default AI matches use fresh random deals")
	print("DUEL SCENE: %d failures" % failed)
	quit(1 if failed else 0)

## Spells for your own units can be aimed by clicking or by dragging onto them.
func _check_friendly_spells(main: Control) -> void:
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	var rules: RulesEngine = main.session._turn_manager.rules
	var state: MatchState = rules.state
	state.active_player = 0
	state.players[0].energy = 10
	var ids := {}
	for entry in [["soldier", 0, "board"], ["guardian", 0, "board"], ["vanguard", 0, "board"], ["guardian", 1, "board"], ["blessing", 0, "hand"], ["blessing", 0, "hand"], ["bolt", 0, "hand"]]:
		var id := state.cards.size()
		rules._create_card(main.deck_library.definitions[entry[0]], id, entry[1])
		state.players[entry[1]][entry[2]].append(id)
		ids["%s%d%d" % [entry[0], entry[1], id]] = id
	refresh(main)
	await process_frame
	var list: Array = ids.values()
	main.select_card(visible_card(main, list[0]))
	main.select_card(visible_card(main, list[1]))
	check(main.selected == visible_card(main, list[1]).get_meta("id"), "clicking another own unit still changes the selection")
	main.select_card(visible_card(main, list[4]))
	check(main.get_node("%ComputerAvatar").disabled and main.get_node("%PlayButton").disabled, "a spell for own units cannot target the opponent")
	main.select_card(visible_card(main, list[0]))
	check(state.cards[list[0]].attack == 4 and state.players[0].discard.has(list[4]), "clicking an own unit casts the selected spell on it")
	await create_timer(0.6).timeout
	var board: CardContainer = main.get_node("PlayerBoard")
	if DisplayServer.get_name() == "headless":
		visible_card(main, list[2]).global_position = Vector2.ZERO # The headless mouse stays at the origin.
	else:
		await motion(visible_card(main, list[2]).get_global_rect().get_center())
	check(main._drop_action(visible_card(main, list[6]), board) == {"type": "play", "card": visible_card(main, list[6]).get_meta("id"), "target": visible_card(main, list[2]).get_meta("id")} and not main.can_drop(visible_card(main, list[6]), board), "a harmful spell cannot be dropped on own units")
	check(main.drop_card(visible_card(main, list[5]), board) and state.cards[list[2]].health == 4, "dropping a spell on an own unit casts it")
	main.show_card_details(visible_card(main, list[2]))
	check(main.get_node("%DetailStats").text.contains("Life 4 / 4") and main.get_node("%DetailStats").text.contains("Barrier"), "the inspector shows the raised maximum and active keywords")
	main._show_menu()

func motion(point: Vector2) -> void:
	root.warp_mouse(point)
	await process_frame
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	root.push_input(event, true)
	await process_frame
	await process_frame

func button(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame
	await process_frame

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event = InputEventKey.new()
	event.keycode = code
	root.push_input(event, true)
	await process_frame

func refresh(main: Control) -> void:
	main.session._refresh_view()
	main._render()

func visible_card(main: Control, internal_id: int) -> Card:
	return main.views[main.session._projection._tokens[internal_id]]
