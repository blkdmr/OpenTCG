extends Card

func _handle_mouse_pressed() -> void:
	get_tree().current_scene.select_card(self)
	if get_meta("player") == 0 and get_meta("zone") == "hand":
		super._handle_mouse_pressed()
