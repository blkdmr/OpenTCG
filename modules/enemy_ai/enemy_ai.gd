extends Opponent

var deck_path: String
var behavior_path: String
var style: Dictionary = {}
var depth: int = 0
var node_budget: int = 0
var visited: int = 0
var completed_depth: int = 0
var _error: String = ""
var _exhausted: bool = false
var _player: int = 0
var _create_rules: Callable

func _init(deck_csv_path: String, behavior_ini_path: String, create_rules: Callable) -> void:
	_create_rules = create_rules
	deck_path = deck_csv_path
	behavior_path = behavior_ini_path
	var behavior := ConfigFile.new()
	if behavior.load(behavior_path) != OK:
		_error = behavior_path + ": could not read INI configuration."
		return
	for key in ["name", "description"]:
		var value: Variant = behavior.get_value("enemy", key) if behavior.has_section_key("enemy", key) else null
		if not value is String or value.strip_edges().is_empty():
			_error = behavior_path + ": [enemy] %s must be a nonempty string." % key
			return
	display_name = behavior.get_value("enemy", "name")
	description = behavior.get_value("enemy", "description")
	for key in ["depth", "node_budget"]:
		var value: Variant = behavior.get_value("search", key) if behavior.has_section_key("search", key) else null
		if not value is int or value <= 0:
			_error = behavior_path + ": [search] %s must be a positive integer." % key
			return
	depth = behavior.get_value("search", "depth")
	node_budget = behavior.get_value("search", "node_budget")
	for key in ["unit_combat", "spell_removal", "direct_damage", "board_development"]:
		var value: Variant = behavior.get_value("style", key) if behavior.has_section_key("style", key) else null
		if not value is int or value < 0 or value > 100:
			_error = behavior_path + ": [style] %s must be an integer from 0 to 100." % key
			return
		style[key] = value
	var file := FileAccess.open(deck_path, FileAccess.READ)
	if file == null:
		_error = deck_path + ": could not read CSV deck."
		return
	if file.get_csv_line() != PackedStringArray(["card_id", "copies"]):
		_error = deck_path + ": expected CSV header card_id,copies."
		return
	var line := 1
	while file.get_position() < file.get_length():
		line += 1
		var row := file.get_csv_line()
		if row.size() != 2 or row[0].is_empty() or not row[1].is_valid_int() or int(row[1]) <= 0:
			_error = deck_path + ": line %d requires a card ID and positive integer copies." % line
			return
		if deck.has(row[0]):
			_error = deck_path + ": duplicate card ID '%s' on line %d." % [row[0], line]
			return
		deck[row[0]] = int(row[1])

## Returns a file-specific error, or an empty string when the enemy can play.
func validation_error(definitions: Dictionary, starting_hand: int) -> String:
	if _error != "":
		return _error
	var total := 0
	for card_id in deck:
		if not definitions.has(card_id):
			return deck_path + ": unknown card ID '%s'." % card_id
		total += deck[card_id]
	if total < starting_hand + 1:
		return deck_path + ": deck requires at least %d cards." % (starting_hand + 1)
	return ""

## Searches copied public observations; depth counts actions, including phase/turn changes.
## The shared budget counts every simulated action across all iterative depths.
## Immediate root wins return early; otherwise the last completed depth is retained.
func choose_action(observation: MatchState, legal_actions: Array) -> Dictionary:
	visited = 0
	completed_depth = 0
	_exhausted = false
	_player = observation.active_player
	if legal_actions.is_empty():
		return {}
	var best: Dictionary = legal_actions[0]
	for limit in range(1, depth + 1):
		var candidate: Dictionary = legal_actions[0]
		var best_score := -INF
		var alpha := -INF
		var evaluated := 0
		for action in legal_actions:
			if visited >= node_budget:
				_exhausted = true
				break
			var simulation: RulesEngine = _create_rules.call()
			simulation.state = observation.copy()
			simulation.apply_action(simulation.state.active_player, action)
			visited += 1
			if simulation.state.winner == _player:
				return action
			var gains := _style_gains(observation, simulation.state, action, {})
			var score := _search(simulation.state, limit - 1, alpha, INF, gains)
			if _exhausted:
				break
			if evaluated == 0 or score > best_score:
				best_score = score
				candidate = action
			evaluated += 1
			alpha = maxf(alpha, best_score)
		if not _exhausted:
			completed_depth = limit
			best = candidate
		elif completed_depth == 0 and evaluated > 0:
			best = candidate
		if _exhausted:
			break
	return best

func _search(state: MatchState, remaining: int, alpha: float, beta: float, gains: Dictionary) -> float:
	if remaining == 0 or state.winner != -1:
		return _evaluate(state, _player, gains)
	var rules: RulesEngine = _create_rules.call()
	rules.state = state
	var actions := rules.get_legal_actions()
	if actions.is_empty():
		return _evaluate(state, _player, gains)
	var maximizing := state.active_player == _player
	var best := -INF if maximizing else INF
	for action in actions:
		if visited >= node_budget:
			_exhausted = true
			return best
		var simulation: RulesEngine = _create_rules.call()
		simulation.state = state.copy()
		simulation.apply_action(state.active_player, action)
		visited += 1
		var next_gains := _style_gains(state, simulation.state, action, gains)
		var score := _search(simulation.state, remaining - 1, alpha, beta, next_gains)
		if _exhausted:
			return best
		if maximizing:
			best = maxf(best, score)
			alpha = maxf(alpha, best)
		else:
			best = minf(best, score)
			beta = minf(beta, best)
		if alpha >= beta:
			break
	return best

# Track only useful results of our own actions, separately for each search branch.
func _style_gains(before: MatchState, after: MatchState, action: Dictionary, gains: Dictionary) -> Dictionary:
	if before.active_player != _player:
		return gains
	var category := ""
	if action.type == "attack":
		category = "direct_damage" if action.target == -1 else "unit_combat"
	elif action.type == "play":
		var card: Dictionary = before.cards[action.card]
		if card.type == "unit":
			category = "board_development"
		elif card.type == "spell":
			category = _spell_category(before, after, action.target)
	if category == "":
		return gains
	var result := gains.duplicate()
	var useful := maxf(0.0, _material(after, _player) - _material(before, _player))
	result[category] = minf(10.0, float(gains.get(category, 0.0)) + useful)
	return result

# Judges a spell by its result, so that new kinds of spells need no change here.
func _spell_category(before: MatchState, after: MatchState, target: int) -> String:
	if target != -1:
		return "board_development" if before.cards[target].owner == _player else "spell_removal"
	if after.players[1 - _player].life < before.players[1 - _player].life:
		return "direct_damage"
	if _board_value(after, 1 - _player) < _board_value(before, 1 - _player):
		return "spell_removal"
	return "board_development" if _board_value(after, _player) > _board_value(before, _player) else ""

func _evaluate(state: MatchState, player: int, gains: Dictionary = {}) -> float:
	if state.winner != -1:
		return INF if state.winner == player else -INF
	var score := _material(state, player)
	for category in gains:
		score += 0.5 * (style[category] / 100.0) * gains[category]
	return score

func _material(state: MatchState, player: int) -> float:
	var score := 0.0
	for i in range(2):
		var data: Dictionary = state.players[i]
		var value: float = data.life * 5.0 + data.hand.size()
		value += data.max_energy * 3.0 + data.energy * 0.5
		value += _board_value(state, i)
		score += value if i == player else -value
	return score

# Each remaining keyword adds a little, so the AI prefers keeping or removing such units.
func _board_value(state: MatchState, player: int) -> float:
	var value := 0.0
	for id in state.players[player].board:
		var card: Dictionary = state.cards[id]
		value += (card.attack + card.health) * 2.0 + card.get("keywords", []).size()
	return value
