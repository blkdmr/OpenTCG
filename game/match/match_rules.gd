class_name MatchRules
extends RefCounted

var state: MatchState
var definitions: Dictionary
var events: Array = []

## Creates independently shuffled decks using a local seeded generator.
func start(card_definitions: Dictionary, match_seed: int, config: MatchConfig = null, player_deck: Dictionary = {}, opponent_deck: Dictionary = {}) -> void:
	definitions = card_definitions
	state = MatchState.new()
	events = []
	if config == null:
		config = MatchConfig.new()
	state.settings = {"life": config.starting_life, "opening": config.starting_hand, "hand": config.hand_limit, "board": config.board_limit, "energy": config.energy_limit}
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	var next_id := 0
	var names := definitions.keys()
	names.sort()
	for player in range(2):
		var data := {"life": state.settings.life, "energy": 0, "max_energy": 0, "deck": [], "hand": [], "board": [], "resources": [], "discard": []}
		var deck := player_deck if player == 0 else opponent_deck
		for name in names:
			var copies := int(deck.get(name, 0)) if not deck.is_empty() else int(definitions[name].copies)
			for count in range(copies):
				var card: Dictionary = definitions[name].duplicate(true)
				card.merge({"id": next_id, "owner": player, "ready": false}, true)
				state.cards[next_id] = card
				data.deck.append(next_id)
				next_id += 1
		for i in range(data.deck.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var saved: int = data.deck[i]
			data.deck[i] = data.deck[j]
			data.deck[j] = saved
		state.players.append(data)
		for i in range(state.settings.opening):
			_draw(player)
	state.opening_rolls = [rng.randi_range(1, 6), rng.randi_range(1, 6)]
	while state.opening_rolls[0] == state.opening_rolls[1]:
		state.opening_rolls = [rng.randi_range(1, 6), rng.randi_range(1, 6)]
	state.active_player = 0 if state.opening_rolls[0] > state.opening_rolls[1] else 1
	_begin_turn()

## Returns only actions legal for the active player in the current phase.
func get_legal_actions() -> Array:
	if state.winner != -1 or state.opening:
		return []
	var actions: Array = []
	var player: Dictionary = state.players[state.active_player]
	var enemy: Dictionary = state.players[1 - state.active_player]
	if state.phase == "main":
		for id in player.hand:
			if not state.cards.has(id):
				continue
			var card: Dictionary = state.cards[id]
			if card.type == "resource":
				if not state.resource_played and player.max_energy < state.settings.energy:
					actions.append({"type": "play", "card": id, "target": -1})
			elif card.cost <= player.energy:
				if card.type == "unit" and player.board.size() < state.settings.board:
					actions.append({"type": "play", "card": id, "target": -1})
				elif card.type == "spell":
					for target in [-1] + enemy.board:
						actions.append({"type": "play", "card": id, "target": target})
	elif state.phase == "combat":
		for id in player.board:
			if state.cards[id].ready:
				var targets: Array = enemy.board if not enemy.board.is_empty() else [-1]
				for target in targets:
					actions.append({"type": "attack", "card": id, "target": target})
	actions.append({"type": "advance"})
	actions.append({"type": "end"})
	return actions

## Validates the complete action before committing costs or state changes.
## Rejected actions return no events and leave the state untouched.
func apply_action(player_id: int, action: Dictionary) -> Array:
	if player_id != state.active_player or not get_legal_actions().has(action):
		return []
	events = [{"type": "action", "player": player_id, "action": action.duplicate()}]
	var player: Dictionary = state.players[player_id]
	var enemy: Dictionary = state.players[1 - player_id]
	match action.type:
		"play":
			var card: Dictionary = state.cards[action.card]
			player.hand.erase(action.card)
			player.energy -= int(card.cost)
			match card.type:
				"resource":
					player.resources.append(action.card)
					player.max_energy += 1
					player.energy += 1
					state.resource_played = true
				"unit":
					player.board.append(action.card)
					card.ready = false
				"spell":
					_damage(action.target, int(card.damage), enemy)
					player.discard.append(action.card)
		"attack":
			var attacker: Dictionary = state.cards[action.card]
			attacker.ready = false
			if action.target != -1:
				attacker.health -= int(state.cards[action.target].attack)
			_damage(action.target, int(attacker.attack), enemy)
		"advance":
			if state.phase == "main":
				state.phase = "combat"
				events.append({"type": "phase", "phase": "combat"})
			else:
				_end_turn()
		"end":
			_end_turn()
	for data in state.players:
		for id in data.board.duplicate():
			if state.cards[id].health <= 0:
				data.board.erase(id)
				data.discard.append(id)
				events.append({"type": "death", "card": id})
	for i in range(2):
		if state.players[i].life <= 0:
			state.winner = 1 - i
	if state.winner != -1:
		events.append({"type": "finished", "winner": state.winner})
	return events

## Supplies public cards and the observer's hand, hiding both deck orders.
func get_observation(player_id: int) -> MatchState:
	var view := state.copy()
	for i in range(2):
		for zone in ["deck", "hand"]:
			if zone == "hand" and i == player_id:
				continue
			var hidden: Array = view.players[i][zone]
			for j in range(hidden.size()):
				view.cards.erase(hidden[j])
				hidden[j] = -100 - i * 100 - j - (50 if zone == "hand" else 0)
	return view

func _damage(target: int, amount: int, enemy: Dictionary) -> void:
	if target == -1:
		enemy.life -= amount
	else:
		state.cards[target].health -= amount

func _draw(player_id: int) -> void:
	var player: Dictionary = state.players[player_id]
	if player.deck.is_empty():
		state.winner = 1 - player_id
		return
	var id: int = player.deck.pop_back()
	if player.hand.size() >= state.settings.hand:
		player.discard.append(id)
	else:
		player.hand.append(id)

func _begin_turn() -> void:
	var player: Dictionary = state.players[state.active_player]
	state.resource_played = false
	player.energy = player.max_energy
	for id in player.board:
		state.cards[id].ready = true
	state.phase = "begin"
	events.append({"type": "phase", "phase": "begin"})
	state.phase = "draw"
	events.append({"type": "phase", "phase": "draw"})
	_draw(state.active_player)
	state.phase = "main"
	events.append({"type": "phase", "phase": "main"})

func _end_turn() -> void:
	state.phase = "end"
	events.append({"type": "phase", "phase": "end"})
	state.active_player = 1 - state.active_player
	state.turn += 1
	_begin_turn()
