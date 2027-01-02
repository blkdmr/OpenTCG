@tool
extends Pile

func _ready() -> void:
	super._ready()
	if not Engine.is_editor_hint() and layout == PileDirection.RIGHT:
		resized.connect(_update_field_layout)
		_update_field_layout()

func _update_field_layout() -> void:
	stack_display_gap = int((size.x - card_manager.card_size.x) / 3)
	drop_zone.set_sensor_size_flexibly(size, Vector2.ZERO)
	update_card_ui()

func check_card_can_be_dropped(cards: Array) -> bool:
	return super.check_card_can_be_dropped(cards) and get_tree().current_scene.can_drop(cards[0], self)

func move_cards(cards: Array, _index: int = -1, _with_history: bool = true) -> bool:
	return get_tree().current_scene.drop_card(cards[0], self) if not cards.is_empty() else false
