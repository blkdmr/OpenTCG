class_name EasyAI
extends OpponentAI

func choose_action(_observation: MatchState, legal_actions: Array) -> Dictionary:
	return legal_actions[rng.randi_range(0, legal_actions.size() - 1)] if not legal_actions.is_empty() else {}
