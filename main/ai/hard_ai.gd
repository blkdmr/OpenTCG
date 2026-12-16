class_name HardAI
extends OpponentAI

var visited: int = 0

func choose_action(observation: MatchState, legal_actions: Array) -> Dictionary:
	visited = 0
	var best: Dictionary = {}
	var best_score := -INF
	# Breadth-first expansion gives every first action a chance before deeper plans.
	var frontier: Array = []
	for action in legal_actions:
		frontier.append({"state": observation, "action": action, "first": action, "depth": 1})
	while not frontier.is_empty() and visited < profile.search_budget:
		var branch: Dictionary = frontier.pop_front()
		var simulation := MatchRules.new()
		simulation.state = branch.state.copy()
		simulation.apply_action(observation.active_player, branch.action)
		visited += 1
		var score := _evaluate(simulation.state, observation.active_player)
		if score > best_score:
			best_score = score
			best = branch.first
		if branch.depth < profile.search_depth and simulation.state.winner == -1 and simulation.state.active_player == observation.active_player:
			for action in simulation.get_legal_actions():
				frontier.append({"state": simulation.state, "action": action, "first": branch.first, "depth": branch.depth + 1})
	return best
