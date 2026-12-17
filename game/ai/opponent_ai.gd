class_name OpponentAI
extends RefCounted

var profile: AIProfile = AIProfile.new()
var rng := RandomNumberGenerator.new()

## Chooses a legal action using only the supplied observation.
func choose_action(_observation: MatchState, legal_actions: Array) -> Dictionary:
	return legal_actions[0] if not legal_actions.is_empty() else {}

func _evaluate(state: MatchState, player: int) -> float:
	if state.winner != -1:
		return 10000.0 if state.winner == player else -10000.0
	var score := 0.0
	for i in range(2):
		var data: Dictionary = state.players[i]
		var value: float = data.life * profile.life_weight + data.hand.size() * profile.hand_weight
		value += data.max_energy * profile.resource_weight + data.energy * profile.energy_weight
		for id in data.board:
			value += (state.cards[id].attack + state.cards[id].health) * profile.board_weight
		score += value if i == player else -value
	return score
