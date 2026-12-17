class_name NormalAI
extends OpponentAI

func choose_action(observation: MatchState, legal_actions: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	for action in legal_actions:
		var simulation := MatchRules.new()
		simulation.state = observation.copy()
		simulation.apply_action(observation.active_player, action)
		var score := _evaluate(simulation.state, observation.active_player)
		if score > best_score:
			best_score = score
			best = action
	return best
