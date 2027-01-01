extends RulesEngine

const CardEffects = preload("card_effects.gd")

## Stops cards that keep triggering each other from freezing the match.
const MAX_EFFECTS: int = 100

var definitions: Dictionary
var events: Array = []

## Creates independently shuffled decks using a local seeded generator.
func start(card_definitions: Dictionary, match_seed: int, config: MatchConfig = null, player_deck: Dictionary = {}, opponent_deck: Dictionary = {}) -> void:
	definitions = card_definitions
	state = MatchState.new()
	state.catalog = definitions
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
				_create_card(definitions[name], next_id, player)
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
					for target in _spell_targets(card, player, enemy):
						actions.append({"type": "play", "card": id, "target": target})
	elif state.phase == "combat":
		for id in player.board:
			if state.cards[id].ready and not CardEffects.has_keyword(state.cards[id], "defender"):
				for target in _attack_targets(state.cards[id], enemy):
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
	var queue: Array = []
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
					_enter_board(action.card)
				"spell":
					player.discard.append(action.card)
			if card.type != "resource":
				for effect in CardEffects.effects_of(card, "play"):
					queue.append({"effect": effect, "card": action.card, "target": action.target})
		"attack":
			_attack(action.card, action.target)
		"advance":
			if state.phase == "main":
				state.phase = "combat"
				events.append({"type": "phase", "phase": "combat"})
			else:
				_end_turn()
		"end":
			_end_turn()
	_resolve(queue)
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

func _create_card(definition: Dictionary, id: int, player_id: int) -> void:
	var card := definition.duplicate(true)
	card.merge({"id": id, "owner": player_id, "ready": false}, true)
	if card.type == "unit":
		card.max_health = card.health
	state.cards[id] = card

func _enter_board(id: int) -> void:
	var card: Dictionary = state.cards[id]
	state.players[card.owner].board.append(id)
	card.ready = CardEffects.has_keyword(card, "haste") and not CardEffects.has_keyword(card, "defender")

func _spell_targets(card: Dictionary, player: Dictionary, enemy: Dictionary) -> Array:
	var chosen := CardEffects.chosen_target(card)
	if chosen == "":
		return [-1]
	if chosen == "chosen_friendly_unit":
		return player.board
	var targets: Array = enemy.board.filter(func(id: int) -> bool: return not CardEffects.has_keyword(state.cards[id], "stealth") and not CardEffects.has_keyword(state.cards[id], "ward"))
	return [-1] + targets if chosen == "chosen_enemy" else targets

## Units protect their player, except while hidden by stealth.
func _attack_targets(attacker: Dictionary, enemy: Dictionary) -> Array:
	var visible: Array = enemy.board.filter(func(id: int) -> bool: return not CardEffects.has_keyword(state.cards[id], "stealth"))
	var taunting := visible.filter(func(id: int) -> bool: return CardEffects.has_keyword(state.cards[id], "taunt"))
	if not taunting.is_empty():
		return taunting
	if visible.is_empty() or CardEffects.has_keyword(attacker, "evasive"):
		visible.append(-1)
	return visible

func _attack(id: int, target: int) -> void:
	var attacker: Dictionary = state.cards[id]
	attacker.ready = CardEffects.has_keyword(attacker, "double_attack") and not attacker.get("attacked", false)
	attacker.attacked = true
	_remove_keyword(attacker, "stealth")
	if target == -1:
		_strike(attacker, -1)
		return
	var defender: Dictionary = state.cards[target]
	var attacker_first := CardEffects.has_keyword(attacker, "first_strike")
	var defender_first := CardEffects.has_keyword(defender, "first_strike")
	if defender_first and not attacker_first:
		_strike(defender, id)
		if attacker.health > 0:
			_strike(attacker, target)
	else:
		_strike(attacker, target)
		if defender.health > 0 or not attacker_first or defender_first:
			_strike(defender, id)

## Deals one unit's combat damage. Reads back what _damage() really did, so that a
## prevented or modified hit gives the keywords the right amount.
func _strike(source: Dictionary, target: int) -> void:
	var victim: Dictionary = state.players[1 - source.owner]
	var before: int = victim.life if target == -1 else int(state.cards[target].health)
	_damage(target, int(source.attack), victim)
	var dealt: int = before - (victim.life if target == -1 else int(state.cards[target].health))
	if dealt <= 0:
		return
	if CardEffects.has_keyword(source, "lifesteal"):
		_heal(source.owner, -1, dealt)
	if target == -1:
		return
	if CardEffects.has_keyword(source, "pierce") and source.owner == state.active_player:
		victim.life -= maxi(0, dealt - before)
	if CardEffects.has_keyword(source, "lethal"):
		state.cards[target].health = mini(0, int(state.cards[target].health))

## Resolves effects in order. Units that die add their own effects at the end of the queue.
func _resolve(queue: Array) -> void:
	var resolved := 0
	queue.append_array(_bury())
	_check_winner()
	while not queue.is_empty() and state.winner == -1:
		if resolved == MAX_EFFECTS:
			# Only a real match has definitions: AI simulations must not fill the log.
			if not definitions.is_empty():
				push_warning("Stopped an action after %d card effects." % MAX_EFFECTS)
			return
		resolved += 1
		var next: Dictionary = queue.pop_front()
		_apply_effect(next.effect, next.card, next.target)
		queue.append_array(_bury())
		_check_winner()

func _apply_effect(effect: Dictionary, source: int, chosen: int) -> void:
	var player_id: int = state.cards[source].owner
	events.append({"type": "effect", "card": source, "effect": effect.type})
	match effect.type:
		"draw":
			for i in range(int(effect.amount)):
				if state.winner == -1:
					_draw(player_id)
		"summon":
			for i in range(int(effect.get("count", 1))):
				if state.players[player_id].board.size() < state.settings.board and state.catalog.has(effect.card):
					# Negative IDs stand for hidden cards in observations.
					var id := 0
					for used in state.cards:
						id = maxi(id, used + 1)
					_create_card(state.catalog[effect.card], id, player_id)
					_enter_board(id)
		_:
			for target in _effect_targets(effect.target, player_id, source, chosen):
				match effect.type:
					"damage":
						_damage(target[1], int(effect.amount), state.players[target[0]])
					"heal":
						_heal(target[0], target[1], int(effect.amount))
					"buff":
						var card: Dictionary = state.cards[target[1]]
						card.max_health = card.get("max_health", card.health) + int(effect.get("health", 0))
						card.health += int(effect.get("health", 0))
						card.attack = maxi(0, int(card.attack) + int(effect.get("attack", 0)))

## Returns [player, unit] pairs, where unit -1 is the player. Units that already left the
## battlefield are not included.
func _effect_targets(target: String, player_id: int, source: int, chosen: int) -> Array:
	var sides: Array = []
	match target:
		"enemy_player":
			return [[1 - player_id, -1]]
		"friendly_player":
			return [[player_id, -1]]
		"enemy_units":
			sides = [1 - player_id]
		"friendly_units":
			sides = [player_id]
		"all_units":
			sides = [player_id, 1 - player_id]
		_:
			var unit := source if target == "self" else chosen
			if unit == -1:
				return [[1 - player_id, -1]]
			var side: int = state.cards[unit].owner
			return [[side, unit]] if state.players[side].board.has(unit) else []
	var result: Array = []
	for side in sides:
		for id in state.players[side].board:
			result.append([side, id])
	return result

## Moves dead units to the graveyard and returns their effects, the active side first.
func _bury() -> Array:
	var queue: Array = []
	for player_id in [state.active_player, 1 - state.active_player]:
		var data: Dictionary = state.players[player_id]
		for id in data.board.duplicate():
			if state.cards[id].health <= 0:
				data.board.erase(id)
				data.discard.append(id)
				events.append({"type": "death", "card": id})
				for effect in CardEffects.effects_of(state.cards[id], "death"):
					queue.append({"effect": effect, "card": id, "target": -1})
	return queue

## The active player wins when both reach zero life together.
func _check_winner() -> void:
	if state.winner != -1:
		return
	for player_id in [1 - state.active_player, state.active_player]:
		if state.players[player_id].life <= 0:
			state.winner = 1 - player_id
			return

## Target -1 is the player given as `enemy`, who may also be the one acting.
func _damage(target: int, amount: int, enemy: Dictionary) -> void:
	if target == -1:
		enemy.life -= amount
	elif amount > 0 and CardEffects.has_keyword(state.cards[target], "barrier"):
		_remove_keyword(state.cards[target], "barrier")
	else:
		state.cards[target].health -= amount

func _heal(player_id: int, target: int, amount: int) -> void:
	if target == -1:
		var data: Dictionary = state.players[player_id]
		data.life = maxi(data.life, mini(data.life + amount, state.settings.life))
	else:
		var card: Dictionary = state.cards[target]
		card.health = mini(int(card.health) + amount, int(card.get("max_health", card.health)))

## Replaces the list, which copies of the card may share.
func _remove_keyword(card: Dictionary, keyword: String) -> void:
	if CardEffects.has_keyword(card, keyword):
		card.keywords = card.keywords.filter(func(value: String) -> bool: return value != keyword)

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
		var card: Dictionary = state.cards[id]
		card.ready = not CardEffects.has_keyword(card, "defender")
		card.attacked = false
		if CardEffects.has_keyword(card, "regeneration"):
			card.health = card.get("max_health", card.health)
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
