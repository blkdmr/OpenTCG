@tool
class_name TurnHand
extends Hand

## Whether the player can interact with this hand during the current turn.
@export var allow_card_movement := true:
	set(value):
		allow_card_movement = value
		_update_card_states()


func _update_card_states() -> void:
	super._update_card_states()
	for card in _held_cards:
		card.can_be_interacted_with = allow_card_movement


func check_card_can_be_dropped(cards: Array) -> bool:
	return allow_card_movement and super.check_card_can_be_dropped(cards)
