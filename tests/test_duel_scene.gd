extends SceneTree

var failed: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main = load("res://game/board/main.tscn").instantiate()
	main.deck_library.save_path = "user://test-duel-scene-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	await process_frame
	check(main.get_node("%MainMenu").visible and main.views.is_empty(), "menu opens before dealing")
	check(not main.get_node("%HUD").visible, "HUD hidden in menu")
	check(root.gui_get_focus_owner() == main.get_node("%NewGameButton"), "menu has initial keyboard focus")
	main.get_node("%NewGameButton").pressed.emit()
	check(not main.get_node("%MainMenu").visible and main.get_node("%HUD").visible, "start opens table")
	main.computer_delay = 0.02
	await create_timer(0.8).timeout
	check(main.views.size() == 40, "40 visual cards")
	check(main.turn_manager.rules.state.players[0].hand.size() == 6, "first turn draw visible")
	check(main.get_node("%ComputerAvatar").disabled, "CPU avatar needs a selected legal card")
	check(main.get_node("%PlayerAvatar").disabled, "own avatar cannot be targeted by friendly damage")
	for prefix in ["Player", "Computer"]:
		check(main.get_node("%" + prefix + "Info").text.contains("Life 20\nEnergy 0/0"), "avatar panel shows initial life and energy")
	for id in main.turn_manager.rules.state.players[1].hand:
		check(not main.views[id].show_front and not main.views[id].can_be_interacted_with, "enemy hand hidden and protected")
	var unit: Card
	for id in main.turn_manager.rules.state.players[0].hand:
		if main.turn_manager.rules.state.cards[id].type == "unit":
			unit = main.views[id]
	check(unit != null, "opening hand has a unit to inspect")
	if unit != null:
		check(unit.size == unit.card_size, "card mouse area matches its visible size")
		if DisplayServer.get_name() == "headless":
			unit.mouse_entered.emit()
		else:
			await motion(unit.global_position + unit.card_size / 2)
		check(main.get_node("%CardDetails").visible and main.inspected == unit.get_meta("id"), "hover opens card details")
		var data: Dictionary = main.turn_manager.rules.state.cards[unit.get_meta("id")]
		check(main.get_node("%DetailTitle").text == data.title, "inspector shows hovered card")
		var effect: String = data.effect_text
		data.effect_text = "A long effect that must remain readable. ".repeat(80)
		main.show_card_details(unit)
		await process_frame
		await process_frame
		check(main.get_node("%DetailEffect").text == data.effect_text, "long effect remains complete")
		var scroll: ScrollContainer = main.get_node("%DetailScroll")
		check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "long descriptions can scroll")
		check(main.get_viewport_rect().encloses(main.get_node("%CardDetails").get_global_rect()), "inspector stays inside viewport")
		data.effect_text = effect
		data.health -= 1
		main._render()
		check(unit.get_node("%Health").text == "HP %d" % data.health, "card shows current life after damage")
		check(main.get_node("%DetailStats").text.contains("Life %d / %d" % [data.health, unit.card_info.health]), "open inspector refreshes current life")
		data.health += 1
		main._render()
		if DisplayServer.get_name() != "headless":
			await create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/duel-card-details.png")
		var hidden: Card = main.views[main.turn_manager.rules.state.players[1].hand[0]]
		hidden.mouse_entered.emit()
		check(not main.get_node("%CardDetails").visible and main.inspected == -1, "hover never reveals an enemy hand")
		main.show_card_details(unit)
		main.get_node("UI/HUD/CardDetails/Column/Header/CloseDetails").pressed.emit()
		main._render()
		check(not main.get_node("%CardDetails").visible, "closed inspector stays closed on refresh")
	var resource: Card
	for id in main.turn_manager.rules.state.players[0].hand:
		if main.turn_manager.rules.state.cards[id].type == "resource":
			resource = main.views[id]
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
		check(main.turn_manager.rules.state.players[0].energy == 1, "click selection pays through rules")
		check(resource.card_container == main.get_node("PlayerResources"), "view follows logical zone")
		check(main.get_node("%PlayerInfo").text.contains("Energy 1/1"), "avatar panel updates energy after resource play")
	main._on_end_turn_pressed()
	check(main.turn_manager.rules.state.active_player == 1, "computer begins")
	main._on_new_game_pressed()
	await create_timer(0.3).timeout
	check(main.turn_manager.rules.state.active_player == 0 and main.turn_manager.rules.state.turn == 1, "restart cancels pending AI")
	check(main.views.size() == 40, "restart replaces visual cards")
	main._on_end_turn_pressed()
	await create_timer(2.0).timeout
	check(main.turn_manager.rules.state.active_player == 0, "computer finishes its turn")
	check(main.get_node("%AdvanceButton").disabled == false, "human controls restored")
	check(root.gui_get_focus_owner() != null, "keyboard focus restored after AI turn")
	main.computer_delay = 0.2
	main._on_end_turn_pressed()
	main.get_node("%SurrenderButton").pressed.emit()
	await process_frame
	check(main.turn_manager.rules.state.winner == 1, "surrender works during AI turn")
	check(main.get_node("%ResultScreen").visible and main.get_node("%ResultTitle").text == "Defeat", "surrender shows defeat screen")
	check(main.get_node("%ResultMessage").text.begins_with("You surrendered"), "concession explained")
	check(root.gui_get_focus_owner() == main.get_node("%RestartButton"), "result has keyboard focus")
	check(main.get_node("%AdvanceButton").disabled and main.get_node("%SurrenderButton").disabled, "finished match controls disabled")
	var finished := var_to_str(main.turn_manager.rules.state.players)
	await create_timer(0.3).timeout
	check(finished == var_to_str(main.turn_manager.rules.state.players), "surrender cancels pending AI")
	main.get_node("%RestartButton").pressed.emit()
	await process_frame
	check(main.turn_manager.rules.state.winner == -1 and main.views.size() == 40, "replay creates fresh match")
	check(not main.get_node("%ResultScreen").visible and main.get_node("%HUD").visible, "replay closes result overlay")
	main._on_surrender_pressed()
	main.get_node("%MenuButton").pressed.emit()
	await process_frame
	check(main.get_node("%MainMenu").visible and main.views.is_empty(), "return to menu clears table")
	check(root.gui_get_focus_owner() == main.get_node("%NewGameButton"), "menu focus restored")
	for difficulty in range(3):
		main.get_node("%Difficulty").select(difficulty)
		main.get_node("%Difficulty").item_selected.emit(difficulty)
		main.get_node("%NewGameButton").pressed.emit()
		check(main.opponent.get_script() == [EasyAI, NormalAI, HardAI][difficulty], "menu selects matching AI")
		main._on_surrender_pressed()
		main.get_node("%MenuButton").pressed.emit()
	# Direct attacks use the avatar only when no enemy creature blocks them.
	main._on_new_game_pressed()
	var combat_state: MatchState = main.turn_manager.rules.state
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
	main._render()
	main.select_card(main.views[fighters[0]])
	check(main.get_node("%ComputerAvatar").disabled, "enemy creature blocks direct avatar attacks")
	combat_state.players[1].board.erase(fighters[1])
	combat_state.players[1].discard.append(fighters[1])
	main._render()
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
	# Resolve lethal spells through the real rules for both possible winners.
	for winner in range(2):
		main._on_new_game_pressed()
		if winner == 1:
			main._on_end_turn_pressed()
		var state: MatchState = main.turn_manager.rules.state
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
			main._render()
			main.select_card(main.views[bolt])
			check(avatar.disabled, "unaffordable spell cannot target avatar")
			state.players[0].energy = 10
			main._render()
			check(not avatar.disabled, "affordable spell enables avatar target")
			if DisplayServer.get_name() == "headless":
				avatar.pressed.emit()
			else:
				var target: Vector2 = avatar.get_global_rect().get_center()
				await motion(target)
				await button(target, true)
				await button(target, false)
		else:
			main.turn_manager.submit(winner, {"type": "play", "card": bolt, "target": -1})
		await process_frame
		check(main.get_node("%ResultScreen").visible, "lethal action shows result")
		check(main.get_node("%ResultTitle").text == ("Victory!" if winner == 0 else "Defeat"), "result matches winner")
		check(main.turn_manager.rules.get_legal_actions().is_empty(), "finished match blocks further actions")
	main.get_node("%RestartButton").pressed.emit()
	main.computer_delay = 0.02
	await create_timer(0.8).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/duel.png")
	print("DUEL SCENE: %d failures" % failed)
	quit(1 if failed else 0)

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
