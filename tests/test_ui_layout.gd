extends SceneTree

var failed: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	var main = load("res://game/board/main.tscn").instantiate()
	main.match_seed = 3
	main.deck_library.save_path = "user://test-ui-layout-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	if DisplayServer.get_name() != "headless":
		root.warp_mouse(Vector2.ZERO)
	for resolution in [Vector2i(1920, 1024), Vector2i(1280, 720), Vector2i(2560, 1080), Vector2i(1080, 2340)]:
		root.min_size = resolution
		root.size = resolution
		if DisplayServer.get_name() != "headless":
			await create_timer(0.15).timeout
		await process_frame
		await process_frame
		for screen in ["menu", "dice", "match", "confirmation", "details", "pause", "graveyard", "result", "decks", "online_choice", "online_join", "online_connecting", "online_room", "online_ready"]:
			match screen:
				"menu":
					main._show_menu()
				"dice":
					main._on_new_game_pressed()
					paused = true
				"match":
					main._on_new_game_pressed()
					var state: MatchState = main.session._turn_manager.rules.state
					for player in range(2):
						for id in state.cards:
							if state.cards[id].owner == player and state.cards[id].type == "unit" and state.players[player].board.size() < 4:
								for zone in ["deck", "hand"]:
									state.players[player][zone].erase(id)
								state.players[player].board.append(id)
						for id in state.cards:
							if state.cards[id].owner == player and state.cards[id].type == "spell":
								state.players[player].deck.erase(id)
								state.players[player].hand.erase(id)
								state.players[player].discard.append(id)
								break
						while state.players[player].hand.size() < state.settings.hand:
							state.players[player].hand.append(state.players[player].deck.pop_back())
					state.cards[state.players[0].board[0]].ready = true
					main.session._process(MatchSession.OPENING_DURATION)
					refresh(main)
					if resolution == Vector2i(1920, 1024):
						var width: float = main.get_node("PlayerBoard").size.x
						root.min_size = Vector2i(2560, 1080)
						root.size = Vector2i(2560, 1080)
						if DisplayServer.get_name() != "headless":
							await create_timer(0.15).timeout
						await process_frame
						await process_frame
						var field: Pile = main.get_node("PlayerBoard")
						check(field.size.x > width, "active battlefield expands when the window widens")
						var last_card: Card = field.get_top_cards(1)[0]
						check(absf(field.get_target_pose_for(last_card).position.x + last_card.card_size.x - field.get_global_rect().end.x) < 3, "units reflow across the resized battlefield")
						root.min_size = resolution
						root.size = resolution
						if DisplayServer.get_name() != "headless":
							await create_timer(0.15).timeout
						await process_frame
						await process_frame
				"confirmation":
					main._on_end_turn_pressed()
				"details":
					main._close_end_turn_confirmation()
					main.show_card_details(visible_card(main, main.session._turn_manager.rules.state.players[0].hand[0]))
				"pause":
					main._open_pause_menu()
				"graveyard":
					main._close_pause_menu()
					var state: MatchState = main.session._turn_manager.rules.state
					for player in range(2):
						for zone in ["deck", "hand", "board", "resources"]:
							state.players[player].discard.append_array(state.players[player][zone])
							state.players[player][zone].clear()
					refresh(main)
					main.get_node("%PlayerGraveyardButton").pressed.emit()
				"result":
					main._on_surrender_pressed()
				"decks":
					main._show_menu()
					main._on_manage_decks_pressed()
				"online_choice":
					main.open_online(MultiplayerProvider.new())
				"online_join":
					main._lobby.get_node("%ChooseJoin").pressed.emit()
				"online_connecting":
					var code_input: LineEdit = main._lobby.get_node("%CodeInput")
					code_input.text = "ABCDEFGH"
					code_input.text_changed.emit(code_input.text)
					main._lobby.get_node("%JoinRoom").pressed.emit()
				"online_room":
					main.open_online(MultiplayerProvider.new())
					main._lobby.get_node("%CreateRoom").pressed.emit()
					main._online_provider.local_id = 41
					main._online_provider.host_id = 41
					main._online_provider.members.append(41)
					main._online_provider.room_joined.emit("ABCDEFGH")
				"online_ready":
					main._lobby._remote_id = 907
					main._lobby._compatible = true
					main._lobby._remote_deck = main._lobby._local_deck.duplicate()
					main._lobby.ready_players = [true, true]
					main._lobby._refresh()
			await process_frame
			await process_frame
			var bounds: Rect2 = main.get_viewport_rect()
			var ui: Control = main._lobby if screen.begins_with("online_") else main.get_node({"menu": "%MainMenu", "dice": "%DiceRoll", "match": "%HUD", "confirmation": "%EndTurnConfirmation", "details": "%HUD", "pause": "%PauseMenu", "graveyard": "%HUD", "result": "%ResultScreen", "decks": "%DeckManager"}[screen])
			for node in ui.find_children("*", "Control", true, false):
				var control := node as Control
				if control.is_visible_in_tree() and not main.get_node("%DetailScroll").is_ancestor_of(control) and not main.get_node("UI/HUD/Actions/Column/HintPanel").is_ancestor_of(control) and not main.get_node("%DeckManager").get_node("%PreviewScroll").is_ancestor_of(control):
					check(bounds.encloses(control.get_global_rect()), "%s outside %s at %s: %s" % [control.name, bounds, resolution, control.get_global_rect()])
			check(root.gui_get_focus_owner() != null, "screen has keyboard focus: %s at %s" % [screen, resolution])
			if screen == "match" or screen == "details":
				var actions: Rect2 = main.get_node("UI/HUD/Actions").get_global_rect()
				var cpu: Rect2 = main.get_node("%ComputerStats").get_global_rect()
				var player: Rect2 = main.get_node("%PlayerStats").get_global_rect()
				check(cpu.position.x <= 16 and cpu.position.y <= 16, "CPU panel stays in the top-left corner")
				check(player.position.x <= 16 and player.end.y >= bounds.end.y - 16, "player panel stays in the bottom-left corner")
				check(cpu.size.x >= 380 and cpu.size.y >= 160 and player.size.x >= 380 and player.size.y >= 160, "player panels remain large and separate")
				var enemy_field: Rect2 = main.get_node("ComputerBoard/Outline").get_global_rect()
				var player_field: Rect2 = main.get_node("PlayerBoard/Outline").get_global_rect()
				check(actions.position.x >= bounds.size.x * 0.7 and is_equal_approx(actions.position.y, enemy_field.position.y) and is_equal_approx(actions.end.y, player_field.end.y), "action panel aligns with the top and bottom battlefield borders")
				check(player_field.position.y - enemy_field.end.y >= 24, "battlefield rows have a clear central gap")
				check(player_field.size.x >= 1200, "battlefield uses the space freed by removing the sidebar")
				check(main.card_manager.card_size.x >= 160 and main.card_manager.card_size.y >= 200, "cards remain large enough to read")
				check(main.get_node("%CardDetails").visible == (screen == "details"), "card details open only when requested")
				for prefix in ["Player", "Computer"]:
					var deck: Rect2 = main.get_node(prefix + "Deck").get_global_rect()
					var graveyard: Pile = main.get_node(prefix + "Graveyard")
					check(graveyard.is_visible_in_tree() and graveyard.card_face_up, "graveyard is a real face-up pile on the table")
					check(deck.end.x < graveyard.global_position.x and deck.position.y == graveyard.global_position.y, "deck and graveyard sit side by side, deck on the left")
					check(main.get_node("%" + prefix + "GraveyardButton").get_global_rect() == graveyard.get_node("Outline").get_global_rect(), "graveyard inspection targets its whole visible zone")
					check(not actions.intersects(deck) and not actions.intersects(graveyard.get_global_rect()), "centered controls leave both piles accessible")
					var field: Pile = main.get_node(prefix + "Board")
					check(field.drop_zone.sensor.get_global_rect() == field.get_global_rect(), "drop sensor follows the expanded battlefield")
					var last_card: Card = field.get_top_cards(1)[0]
					check(absf(field.get_target_pose_for(last_card).position.x + last_card.card_size.x - field.get_global_rect().end.x) < 3, "four units spread across the battlefield")
					var hand: Hand = main.get_node(prefix + "Hand")
					for card in hand._held_cards:
						var pose: Dictionary = hand.get_target_pose_for(card)
						var card_bounds: Rect2 = Transform2D(pose.rotation, pose.position + card.card_size / 2) * Rect2(-card.card_size / 2, card.card_size)
						check(bounds.encloses(card_bounds), "full hand stays within the viewport")
						for obstacle in [main.get_node(prefix + "Board/Outline"), main.get_node(prefix + "Resources/Outline"), main.get_node(prefix + "Deck"), graveyard.get_node("Outline"), main.get_node("%ComputerStats"), main.get_node("%PlayerStats"), main.get_node("UI/HUD/Actions")]:
							check(not obstacle.get_global_rect().intersects(card_bounds), "full hand stays clear of " + obstacle.name)
			if screen == "graveyard":
				check(main.get_node("%GraveyardList").item_count == 20, "graveyard lists every card instance")
				var scrollbar: VScrollBar = main.get_node("%GraveyardList").get_v_scroll_bar()
				check(scrollbar.max_value > scrollbar.page, "large graveyards can scroll")
				check(scrollbar.size.x >= 12, "graveyard scrollbar remains visible and usable")
				scrollbar.value = scrollbar.max_value
				refresh(main)
				await process_frame
				check(scrollbar.value > 0, "live refresh preserves graveyard scroll position")
				check(not main.get_node("%GraveyardPanel").get_global_rect().intersects(main.get_node("%CardDetails").get_global_rect()), "graveyard list and card details fit side by side")
			if screen == "menu":
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%OnlineButton"), "keyboard reaches online play")
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%ManageDecksButton"), "keyboard reaches deck management")
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%QuitButton"), "keyboard reaches quit")
			elif screen == "result":
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%MenuButton"), "keyboard reaches return to menu")
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%RestartButton"), "result keeps focus above HUD")
			elif screen == "online_choice":
				await tab_key()
				check(root.gui_get_focus_owner() == main._lobby.get_node("%ChooseJoin"), "keyboard reaches the join path")
			elif screen == "online_join":
				await tab_key()
				check(root.gui_get_focus_owner() == main._lobby.get_node("%Back"), "code entry skips the disabled join action")
			elif screen == "online_ready":
				await tab_key()
				check(root.gui_get_focus_owner() == main._lobby.get_node("%StartMatch"), "ready host can reach the start action with the keyboard")
			if DisplayServer.get_name() != "headless":
				var settle := 0.8
				if not paused:
					for card in main.views.values():
						if card.is_moving_to_destination:
							settle = maxf(settle, card.global_position.distance_to(card.target_destination) / card.moving_speed + 0.1)
				await create_timer(settle).timeout
				await RenderingServer.frame_post_draw
				if screen == "match":
					for prefix in ["Player", "Computer"]:
						for zone in ["Board", "Hand"]:
							var container: CardContainer = main.get_node(prefix + zone)
							for card in container._held_cards:
								var pose: Dictionary = container.get_target_pose_for(card)
								var expected: Vector2 = pose.position + card.pivot_offset - card.pivot_offset.rotated(pose.rotation)
								check(card.global_position.distance_to(expected) < 1, "visible cards settle at their resized layout positions")
				var screenshot: Image = root.get_texture().get_image()
				check(screenshot.get_size() == resolution, "screenshot uses the requested resolution")
				screenshot.save_png("/tmp/duel-%s-%dx%d.png" % [screen, resolution.x, resolution.y])
	print("UI LAYOUT: %d failures" % failed)
	if failed:
		quit(1)
	else:
		main._show_menu()
		main.get_node("%QuitButton").pressed.emit()

func tab_key() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.pressed = true
	root.push_input(event)
	await process_frame
	event = InputEventKey.new()
	event.keycode = KEY_TAB
	root.push_input(event)
	await process_frame

func refresh(main: Control) -> void:
	main.session._refresh_view()
	main._render()

func visible_card(main: Control, internal_id: int) -> Card:
	return main.views[main.session._projection._tokens[internal_id]]
