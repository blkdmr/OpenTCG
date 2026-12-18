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
	main.deck_library.save_path = "user://test-ui-layout-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	for resolution in [Vector2i(1920, 1024), Vector2i(1280, 720), Vector2i(2560, 1080), Vector2i(1080, 2340)]:
		root.size = resolution
		await process_frame
		await process_frame
		for screen in ["menu", "match", "result", "decks"]:
			match screen:
				"menu":
					main._show_menu()
				"match":
					main._on_new_game_pressed()
					main.show_card_details(main.views[main.turn_manager.rules.state.players[0].hand[0]])
				"result":
					main._on_surrender_pressed()
				"decks":
					main._show_menu()
					main._on_manage_decks_pressed()
			await process_frame
			await process_frame
			var bounds: Rect2 = main.get_viewport_rect()
			var ui: Control = main.get_node({"menu": "%MainMenu", "match": "%HUD", "result": "%ResultScreen", "decks": "%DeckManager"}[screen])
			for node in ui.find_children("*", "Control", true, false):
				var control := node as Control
				if control.is_visible_in_tree() and not main.get_node("%DetailScroll").is_ancestor_of(control) and not main.get_node("%DeckManager").get_node("%PreviewScroll").is_ancestor_of(control):
					check(bounds.encloses(control.get_global_rect()), "%s outside %s at %s: %s" % [control.name, bounds, resolution, control.get_global_rect()])
			check(root.gui_get_focus_owner() != null, "screen has keyboard focus: %s at %s" % [screen, resolution])
			if screen == "match":
				check(main.get_node("UI/HUD/Actions").get_global_rect().end.y <= main.get_node("UI/HUD/HintPanel").global_position.y, "action panel stays above hints")
			if screen == "menu":
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%ManageDecksButton"), "keyboard reaches deck management")
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%QuitButton"), "keyboard reaches quit")
			elif screen == "result":
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%MenuButton"), "keyboard reaches return to menu")
				await tab_key()
				check(root.gui_get_focus_owner() == main.get_node("%RestartButton"), "result keeps focus above HUD")
			if DisplayServer.get_name() != "headless":
				await create_timer(0.8).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("/tmp/duel-%s-%dx%d.png" % [screen, resolution.x, resolution.y])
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
