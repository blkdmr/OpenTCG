@tool
extends Pile

func check_card_can_be_dropped(cards: Array) -> bool:
	return super.check_card_can_be_dropped(cards) and get_tree().current_scene.can_drop(cards[0], self)

func move_cards(cards: Array, _index: int = -1, _with_history: bool = true) -> bool:
	return get_tree().current_scene.drop_card(cards[0], self) if not cards.is_empty() else false
