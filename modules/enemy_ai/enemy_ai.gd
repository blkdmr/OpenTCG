extends Opponent

const Behavior = preload("behavior.gd")

## Most that one style category can collect along a simulated sequence.
const MAX_GAIN: float = 10.0
## Card fields that never change what a card does.
const PRESENTATION: Array[String] = ["id", "title", "front_image", "effect_text", "flavour_text"]
enum Bound { EXACT, LOWER, UPPER }

var deck_path: String
var behavior_path: String
## Style intensities outside phases.
var style: Dictionary = {}
var depth: int = 0
var node_budget: int = 0
var visited: int = 0
var completed_depth: int = 0
var _error: String = ""
var _exhausted: bool = false
var _player: int = 0
var _create_rules: Callable
var _behavior: Behavior
## Values of the phase that applies to the current decision.
var _settings: Dictionary = {}
## Positions already searched in this decision, mapped to [score, Bound].
var _known: Dictionary = {}

func _init(deck_csv_path: String, behavior_ini_path: String, create_rules: Callable) -> void:
	_create_rules = create_rules
	deck_path = deck_csv_path
	behavior_path = behavior_ini_path
	_behavior = Behavior.new(behavior_path)
	_error = _behavior.error
	if _error != "":
		return
	display_name = _behavior.display_name
	description = _behavior.description
	depth = _behavior.depth
	node_budget = _behavior.node_budget
	style = _behavior.base.style
	_settings = _behavior.base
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
	return _behavior.reference_error(definitions)

## Searches copied public observations; depth counts actions, including phase/turn changes.
## The shared budget counts every simulated action across all iterative depths.
## Immediate root wins return early; otherwise the last completed depth is retained.
func choose_action(observation: MatchState, legal_actions: Array) -> Dictionary:
	visited = 0
	completed_depth = 0
	_exhausted = false
	_player = observation.active_player
	_settings = _behavior.settings_for(observation, _player)
	_known.clear()
	if legal_actions.is_empty():
		return {}
	var actions := _distinct(observation, legal_actions)
	var best: Dictionary = actions[0]
	for limit in range(1, depth + 1):
		var candidate: Dictionary = actions[0]
		var best_score := -INF
		var alpha := -INF
		var evaluated := 0
		for action in actions:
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
			# Starting from the best action so far lets the deeper search skip more.
		elif completed_depth == 0 and evaluated > 0:
			best = candidate
		if _exhausted:
			break
	return best

func _search(state: MatchState, remaining: int, alpha: float, beta: float, gains: Dictionary) -> float:
	if state.winner != -1:
		return _evaluate(state, _player, gains)
	var maximizing := state.active_player == _player
	var best := -INF if maximizing else INF
	var key: Array = []
	var lowest := alpha
	var highest := beta
	if remaining == 0:
		# Fighting on is optional.
		best = _evaluate(state, _player, gains)
		if maximizing:
			alpha = maxf(alpha, best)
		else:
			beta = minf(beta, best)
		if alpha >= beta or not _can_fight(state):
			return best
	else:
		key = _position_key(state, remaining, gains)
		var known: Array = _known.get(key, [])
		if not known.is_empty():
			if known[1] == Bound.EXACT or (known[1] == Bound.LOWER and known[0] >= beta) or (known[1] == Bound.UPPER and known[0] <= alpha):
				return known[0]
	var rules: RulesEngine = _create_rules.call()
	rules.state = state
	var actions := rules.get_legal_actions()
	if remaining == 0:
		actions = actions.filter(func(action: Dictionary) -> bool: return action.type == "attack" or (action.type == "advance" and state.phase == "main"))
	elif actions.is_empty():
		return _evaluate(state, _player, gains)
	for action in _distinct(state, actions):
		if visited >= node_budget:
			_exhausted = true
			return best
		var simulation: RulesEngine = _create_rules.call()
		simulation.state = state.copy()
		simulation.apply_action(state.active_player, action)
		visited += 1
		var next_gains := _style_gains(state, simulation.state, action, gains)
		var score := _search(simulation.state, maxi(0, remaining - 1), alpha, beta, next_gains)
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
	if remaining > 0:
		_known[key] = [best, Bound.UPPER if best <= lowest else (Bound.LOWER if best >= highest else Bound.EXACT)]
	return best

# At full depth only fights continue, so that no position is judged halfway through one.
func _can_fight(state: MatchState) -> bool:
	for id in state.players[state.active_player].board:
		if state.cards[id].ready:
			return true
	return false

## Keeps one of the actions that differ only in which identical copy of a card they use.
func _distinct(state: MatchState, actions: Array) -> Array:
	var copies := {}
	var originals := {}
	var seen := {}
	var result: Array = []
	for action in actions:
		if action.type in ["play", "attack"]:
			for id in [action.card, action.target]:
				if not originals.has(id):
					originals[id] = copies.get_or_add(_traits(id, state), id)
			var key := Vector2i(originals[action.card], originals[action.target])
			if seen.has(key):
				continue
			seen[key] = true
		result.append(action)
	return result

# What a card is and its current condition, whichever copy it is. Unknown cards and
# players have only their ID.
func _traits(id: int, state: MatchState) -> Variant:
	var card: Dictionary = state.cards.get(id, {})
	if card.is_empty():
		return id
	var traits := card.duplicate()
	for field in PRESENTATION:
		traits.erase(field)
	return traits

## Identical for positions reached by playing the same actions in another order.
func _position_key(state: MatchState, remaining: int, gains: Dictionary) -> Array:
	var key := [remaining, state.active_player, state.phase, state.turn, state.resource_played, gains]
	for data in state.players:
		key.append_array([data.life, data.energy, data.max_energy, data.deck.size()])
		for zone in ["hand", "board"]:
			var cards: Array = data[zone].map(_traits.bind(state))
			if cards.size() > 1:
				cards.sort_custom(func(a: Variant, b: Variant) -> bool: return hash(a) < hash(b))
			key.append(cards)
		for zone in ["resources", "discard"]:
			var ids: Array = data[zone].duplicate()
			ids.sort()
			key.append(ids)
	return key

# Track only useful results of our own actions, separately for each search branch.
func _style_gains(before: MatchState, after: MatchState, action: Dictionary, gains: Dictionary) -> Dictionary:
	if before.active_player != _player:
		return gains
	var category := ""
	var bonus := 0.0
	if action.type == "attack":
		category = "direct_damage" if action.target == -1 else "unit_combat"
	elif action.type == "play":
		var card: Dictionary = before.cards[action.card]
		bonus = _settings.cards.get(card.name, 0.0)
		if card.type == "unit":
			category = "board_development"
		elif card.type == "spell":
			category = _spell_category(before, after, action.target)
	if category == "" and bonus == 0.0:
		return gains
	var result := gains.duplicate()
	if category != "":
		var useful := maxf(0.0, _material(after, _player) - _material(before, _player))
		result[category] = minf(MAX_GAIN, float(gains.get(category, 0.0)) + useful)
	if bonus != 0.0:
		result.cards = float(gains.get("cards", 0.0)) + bonus
	return result

# Judges a spell by its result, so that new kinds of spells need no change here.
func _spell_category(before: MatchState, after: MatchState, target: int) -> String:
	if target != -1:
		return "board_development" if before.cards[target].owner == _player else "spell_removal"
	if after.players[1 - _player].life < before.players[1 - _player].life:
		return "direct_damage"
	if _board_value(after, 1 - _player, false) < _board_value(before, 1 - _player, false):
		return "spell_removal"
	return "board_development" if _board_value(after, _player, true) > _board_value(before, _player, true) else ""

func _evaluate(state: MatchState, player: int, gains: Dictionary = {}) -> float:
	if state.winner != -1:
		return INF if state.winner == player else -INF
	var score := _material(state, player)
	for category in gains:
		if category == "cards":
			score += gains.cards
		else:
			score += 0.5 * _settings.impact * (_settings.style[category] / 100.0) * gains[category]
	return score

func _material(state: MatchState, player: int) -> float:
	var weights: Dictionary = _settings.weights
	var score := 0.0
	for i in range(2):
		var own := i == player
		var data: Dictionary = state.players[i]
		var value: float = data.life * (weights.own_life if own else weights.enemy_life) + data.hand.size() * weights.hand
		value += data.max_energy * weights.max_energy + data.energy * weights.energy
		value += _board_value(state, i, own)
		score += value if own else -value
	return score

func _board_value(state: MatchState, seat: int, own: bool) -> float:
	var weight: float = _settings.weights.own_units if own else _settings.weights.enemy_units
	var value := 0.0
	for id in state.players[seat].board:
		var card: Dictionary = state.cards[id]
		value += (card.attack + card.health) * weight
		# Remaining keywords make a unit worth keeping or removing.
		for keyword in card.get("keywords", []):
			value += _settings.keywords.get(keyword, 1.0)
		if not own:
			value += _settings.targets.get(card.name, 0.0)
	return value
