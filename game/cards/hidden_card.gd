extends Card

func _on_mouse_enter() -> void:
	super._on_mouse_enter()
	get_tree().current_scene._close_card_details()
