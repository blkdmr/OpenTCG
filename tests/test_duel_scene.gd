extends SceneTree

var failed: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://game/board/main.tscn")
	await scene_changed
	var main = current_scene
	main.computer_delay = 0.02
	await create_timer(0.8).timeout
	check(main.views.size() == 40, "40 visual cards")
	check(main.turn_manager.rules.state.players[0].hand.size() == 6, "first turn draw visible")
	for id in main.turn_manager.rules.state.players[1].hand:
		check(not main.views[id].show_front and not main.views[id].can_be_interacted_with, "enemy hand hidden and protected")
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
	main._on_end_turn_pressed()
	check(main.turn_manager.rules.state.active_player == 1, "computer begins")
	main._on_new_game_pressed()
	await create_timer(0.3).timeout
	check(main.turn_manager.rules.state.active_player == 0 and main.turn_manager.rules.state.turn == 1, "restart cancels pending AI")
	check(main.views.size() == 40, "restart replaces visual cards")
	main._on_end_turn_pressed()
	await create_timer(2.0).timeout
	check(main.turn_manager.rules.state.active_player == 0, "computer finishes its turn")
	check(main.get_node("AdvanceButton").disabled == false, "human controls restored")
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
