extends Card

## Applies the shared frame and places the card illustration inside it.
func set_faces(front_face: Texture2D, back_face: Texture2D) -> void:
	super.set_faces(front_image, back_face)
	%Art.texture = front_face

func _on_mouse_enter() -> void:
	super._on_mouse_enter()
	get_tree().current_scene.show_card_details(self)

func _on_mouse_exit() -> void:
	super._on_mouse_exit()
	if get_tree().current_scene.inspected == get_meta("id") and not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		get_tree().current_scene._close_card_details()

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and get_tree().current_scene.inspected == get_meta("id"):
		var scroll: ScrollContainer = get_tree().current_scene.get_node("%DetailScroll")
		scroll.scroll_vertical += 64 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -64
		accept_event()
	else:
		super._on_gui_input(event)

func _handle_mouse_pressed() -> void:
	get_tree().current_scene.select_card(self)
	if get_meta("player") == 0 and get_meta("zone") == "hand":
		super._handle_mouse_pressed()
