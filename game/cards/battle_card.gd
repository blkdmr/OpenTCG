extends Card

## Applies the shared frame and places the card illustration inside it.
func set_faces(front_face: Texture2D, back_face: Texture2D) -> void:
	super.set_faces(front_image, back_face)
	%Art.texture = front_face

func _on_mouse_enter() -> void:
	super._on_mouse_enter()
	get_tree().current_scene.show_card_details(self)

func _handle_mouse_pressed() -> void:
	get_tree().current_scene.select_card(self)
	if get_meta("player") == 0 and get_meta("zone") == "hand":
		super._handle_mouse_pressed()
