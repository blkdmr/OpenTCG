extends SceneTree

const MatchRules = preload("res://modules/rules/match_rules.gd")
const CardEffects = preload("res://modules/rules/card_effects.gd")

var failed: int = 0
var checks: int = 0
var definitions: Dictionary = {}

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	for file_name in DirAccess.get_files_at("res://data/cards"):
		definitions[file_name.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/" + file_name))
	for test in ["test_validation", "test_keywords", "test_interactions", "test_effects", "test_deaths", "test_rejections", "test_views", "test_random_games"]:
		if call(test) != true:
			failed += 1
	print("EFFECTS: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

## An empty table in player 0's combat phase, with unknown cards left in both decks.
func table(phase: String = "combat") -> MatchRules:
	var rules := MatchRules.new()
	rules.state = MatchState.new()
	rules.state.catalog = definitions
	rules.state.phase = phase
	rules.state.settings = {"life": 20, "opening": 5, "hand": 10, "board": 4, "energy": 10}
	for player in range(2):
		rules.state.players.append({"life": 20, "energy": 10, "max_energy": 10, "deck": [-101 - player * 100, -102 - player * 100, -103 - player * 100], "hand": [], "board": [], "resources": [], "discard": []})
	return rules

func add(rules: MatchRules, player: int, definition: Dictionary, zone: String = "board") -> int:
	var id := rules.state.cards.size()
	rules._create_card(definition, id, player)
	rules.state.cards[id].ready = zone == "board"
	rules.state.players[player][zone].append(id)
	return id

func unit(attack: int, health: int, keywords: Array = [], effects: Array = []) -> Dictionary:
	return {"name": "soldier", "title": "Test", "type": "unit", "cost": 0, "attack": attack, "health": health, "keywords": keywords, "effects": effects}

func spell(effects: Array) -> Dictionary:
	return {"name": "bolt", "title": "Test", "type": "spell", "cost": 0, "effects": effects}

func attack(rules: MatchRules, id: int, target: int = -1) -> bool:
	return not rules.apply_action(rules.state.active_player, {"type": "attack", "card": id, "target": target}).is_empty()

func play(rules: MatchRules, id: int, target: int = -1) -> bool:
	return not rules.apply_action(rules.state.active_player, {"type": "play", "card": id, "target": target}).is_empty()

func targets(rules: MatchRules, id: int) -> Array:
	var result: Array = []
	for action in rules.get_legal_actions():
		if action.get("card", -2) == id:
			result.append(action.target)
	result.sort()
	return result

func life(rules: MatchRules, id: int) -> int:
	return rules.state.cards[id].health

func test_validation() -> bool:
	check(CardEffects.errors(definitions).is_empty(), "supplied cards are valid: %s" % CardEffects.errors(definitions))
	var used := {}
	for card in definitions.values():
		for keyword in card.get("keywords", []):
			used[keyword] = true
	check(used.size() == CardEffects.KEYWORDS.size(), "supplied cards show every keyword")
	var draw := {"type": "draw", "amount": 1}
	var refused := [
		unit(1, 1, ["unknown"]),
		unit(1, 1, [], [{"amount": 1}]),
		unit(1, 1, [], [{"type": "explode"}]),
		unit(1, 1, [], ["draw"]),
		unit(1, 1, [], [{"type": "draw"}]),
		unit(1, 1, [], [{"type": "draw", "amount": 0}]),
		unit(1, 1, [], [{"type": "draw", "amount": 1.5}]),
		unit(1, 1, [], [{"type": "draw", "amount": "1"}]),
		unit(1, 1, [], [{"type": "draw", "amount": 1, "target": "self"}]),
		unit(1, 1, [], [{"type": "draw", "amount": 1, "trigger": "never"}]),
		unit(1, 1, [], [{"type": "damage", "amount": 1}]),
		unit(1, 1, [], [{"type": "damage", "amount": 1, "target": "chosen_enemy"}]),
		unit(1, 1, [], [{"type": "buff", "attack": 1, "target": "friendly_player"}]),
		unit(1, 1, [], [{"type": "buff", "attack": "1", "target": "self"}]),
		unit(1, 1, [], [{"type": "summon", "card": "missing"}]),
		unit(1, 1, [], [{"type": "summon", "card": "bolt"}]),
		unit(1, 1, [], [{"type": "summon", "card": "soldier", "count": 0}]),
		spell([{"type": "draw", "amount": 1, "trigger": "death"}]),
		spell([{"type": "heal", "amount": 1, "target": "self"}]),
		spell([{"type": "buff", "attack": 1, "target": "chosen_enemy"}]),
		spell([{"type": "damage", "amount": 1, "target": "chosen_enemy"}, {"type": "heal", "amount": 1, "target": "chosen_friendly_unit"}]),
		{"name": "x", "type": "spell", "cost": 0},
		{"name": "x", "type": "spell", "cost": 0, "damage": 1, "effects": [draw]},
		{"name": "x", "type": "spell", "cost": 0, "damage": 1, "keywords": ["haste"]},
		{"name": "x", "type": "resource", "cost": 0, "effects": [draw]},
	]
	for card in refused:
		var all := definitions.duplicate()
		all["test"] = card
		check(CardEffects.errors(all).keys() == ["test"], "refused: %s" % [card])
	var chain := definitions.duplicate()
	chain.first = unit(1, 1, [], [{"type": "summon", "card": "second"}])
	chain.second = unit(1, 1, ["unknown"])
	check(CardEffects.errors(chain).size() == 2, "a card that summons a refused card is refused too")
	return true

func test_keywords() -> bool:
	# Haste and defender, entering play.
	for entry in [[[], false], [["haste"], true], [["haste", "defender"], false]]:
		var rules := table("main")
		var id := add(rules, 0, unit(2, 2, entry[0]), "hand")
		check(play(rules, id) and rules.state.cards[id].ready == entry[1], "entering with %s" % [entry[0]])
		rules.apply_action(0, {"type": "advance"})
		check(attack(rules, id) == entry[1], "attacking at once with %s" % [entry[0]])
	var rules := table()
	var id := add(rules, 0, unit(2, 2, ["defender"]))
	check(targets(rules, id).is_empty(), "a defender cannot attack")
	rules.apply_action(0, {"type": "end"})
	rules.apply_action(1, {"type": "end"})
	check(not rules.state.cards[id].ready, "a defender does not become ready")
	# Who can be attacked.
	rules = table()
	var plain := add(rules, 0, unit(2, 2))
	var evasive := add(rules, 0, unit(2, 2, ["evasive"]))
	var hidden := add(rules, 1, unit(1, 1, ["stealth"]))
	check(targets(rules, plain) == [-1], "a stealthy unit neither is a target nor protects its player")
	var other := add(rules, 1, unit(1, 5))
	check(targets(rules, plain) == [other] and targets(rules, evasive) == [-1, other], "only evasive units ignore defenders")
	var taunt := add(rules, 1, unit(1, 5, ["taunt"]))
	check(targets(rules, plain) == [taunt] and targets(rules, evasive) == [taunt], "taunt also stops evasive units")
	rules.state.cards[taunt].keywords = ["taunt", "stealth"]
	check(targets(rules, plain) == [other], "stealth suspends taunt")
	# Stealth ends with the first attack.
	rules.state.active_player = 1
	rules.state.players[0].board.clear()
	check(attack(rules, hidden) and rules.state.cards[hidden].keywords.is_empty(), "attacking reveals a stealthy unit")
	# Barrier.
	rules = table()
	id = add(rules, 0, unit(3, 3))
	var barrier := add(rules, 1, unit(2, 2, ["barrier"]))
	attack(rules, id, barrier)
	check(life(rules, barrier) == 2 and rules.state.cards[barrier].keywords.is_empty() and life(rules, id) == 1, "barrier prevents one hit and is used up")
	rules.state.cards[id].ready = true
	attack(rules, id, barrier)
	check(rules.state.players[1].discard == [barrier], "the second hit counts")
	# Lifesteal, attacking and defending, never above the starting life.
	rules = table()
	rules.state.players[0].life = 10
	rules.state.players[1].life = 19
	id = add(rules, 0, unit(3, 9, ["lifesteal"]))
	other = add(rules, 1, unit(4, 9, ["lifesteal"]))
	attack(rules, id, other)
	check(rules.state.players[0].life == 13 and rules.state.players[1].life == 20, "both sides gain the combat damage they deal, up to the limit")
	# Lethal, attacking and defending.
	rules = table()
	id = add(rules, 0, unit(1, 1, ["lethal"]))
	other = add(rules, 1, unit(0, 30))
	attack(rules, id, other)
	check(rules.state.players[1].discard == [other] and life(rules, id) == 1, "lethal destroys any unit")
	rules = table()
	id = add(rules, 0, unit(0, 30))
	other = add(rules, 1, unit(1, 1, ["lethal"]))
	attack(rules, id, other)
	check(rules.state.players[0].discard == [id], "lethal works while defending")
	rules = table()
	attack(rules, add(rules, 0, unit(1, 1, ["lethal"])))
	check(rules.state.players[1].life == 19, "lethal does not affect players")
	# Pierce.
	rules = table()
	id = add(rules, 0, unit(5, 1, ["pierce"]))
	other = add(rules, 1, unit(1, 2, ["pierce"]))
	attack(rules, id, other)
	check(rules.state.players[1].life == 17 and rules.state.players[0].life == 20, "only the attacker's excess damage reaches the player")
	# First strike.
	for entry in [[["first_strike"], [], false, true], [[], ["first_strike"], true, false], [["first_strike"], ["first_strike"], true, true], [[], [], true, true]]:
		rules = table()
		id = add(rules, 0, unit(2, 2, entry[0]))
		other = add(rules, 1, unit(2, 2, entry[1]))
		attack(rules, id, other)
		check([rules.state.players[0].discard.has(id), rules.state.players[1].discard.has(other)] == [entry[2], entry[3]], "strike order with %s against %s" % [entry[0], entry[1]])
	rules = table()
	id = add(rules, 0, unit(2, 2, ["first_strike"]))
	other = add(rules, 1, unit(1, 5))
	attack(rules, id, other)
	check(life(rules, id) == 1 and life(rules, other) == 3, "a survivor strikes back")
	# Double attack, renewed every turn.
	rules = table()
	id = add(rules, 0, unit(2, 2, ["double_attack"]))
	for turn in range(2):
		check(attack(rules, id) and attack(rules, id) and not attack(rules, id), "exactly two attacks each turn")
		rules.apply_action(0, {"type": "end"})
		rules.apply_action(1, {"type": "end"})
		rules.apply_action(0, {"type": "advance"})
	check(rules.state.players[1].life == 12, "every attack dealt damage")
	# Ward and stealth against spells.
	rules = table("main")
	id = add(rules, 0, definitions.bolt, "hand")
	var removal := add(rules, 0, spell([{"type": "damage", "amount": 1, "target": "chosen_enemy_unit"}]), "hand")
	check(targets(rules, removal).is_empty(), "a spell that needs a unit cannot be played without one")
	add(rules, 1, unit(1, 3, ["ward"]))
	add(rules, 1, unit(1, 3, ["stealth"]))
	other = add(rules, 1, unit(1, 3))
	check(targets(rules, id) == [-1, other] and targets(rules, removal) == [other], "ward and stealth stop enemy spells from choosing a unit")
	var area := add(rules, 0, definitions.storm, "hand")
	check(play(rules, area) and rules.state.players[1].board.all(func(unit_id: int) -> bool: return life(rules, unit_id) == 1), "area damage reaches every unit")
	rules = table("main")
	other = add(rules, 0, unit(1, 3, ["ward", "stealth"]))
	id = add(rules, 0, definitions.blessing, "hand")
	check(targets(rules, id) == [other], "ward and stealth allow friendly spells")
	# Regeneration, only on its owner's turn.
	rules = table()
	id = add(rules, 0, unit(1, 5, ["regeneration"]))
	rules.state.cards[id].health = 2
	rules.apply_action(0, {"type": "end"})
	check(life(rules, id) == 2, "no regeneration on the opponent's turn")
	rules.apply_action(1, {"type": "end"})
	check(life(rules, id) == 5, "regeneration on its owner's turn")
	return true

func test_interactions() -> bool:
	var rules := table()
	rules.state.players[0].life = 10
	var id := add(rules, 0, unit(9, 9, ["lifesteal", "lethal", "pierce"]))
	var other := add(rules, 1, unit(0, 1, ["barrier"]))
	attack(rules, id, other)
	check(rules.state.players[0].life == 10 and rules.state.players[1].life == 20 and life(rules, other) == 1, "prevented damage triggers no keyword")
	rules = table()
	id = add(rules, 0, unit(0, 5, ["lethal"]))
	other = add(rules, 1, unit(0, 5, ["barrier"]))
	attack(rules, id, other)
	check(rules.state.cards[other].keywords == ["barrier"] and life(rules, other) == 5, "zero damage does not use up a barrier")
	rules.state.cards[other].keywords = []
	rules.state.cards[id].ready = true
	attack(rules, id, other)
	check(life(rules, other) == 5, "lethal needs damage")
	rules = table()
	id = add(rules, 0, unit(2, 1, ["first_strike", "double_attack"]))
	other = add(rules, 1, unit(5, 4))
	check(attack(rules, id, other) and rules.state.players[0].discard == [id], "a unit that dies does not keep its second attack")
	check(targets(rules, id).is_empty(), "dead units have no actions")
	return true

func test_effects() -> bool:
	var rules := table("main")
	rules.state.players[0].life = 15
	rules.state.players[1].life = 15
	var own := add(rules, 0, unit(2, 6))
	var enemy := add(rules, 1, unit(2, 6))
	for unit_id in [own, enemy]:
		rules.state.cards[unit_id].health = 3
	var id := add(rules, 0, spell([
		{"type": "damage", "amount": 1, "target": "all_units"},
		{"type": "damage", "amount": 2, "target": "enemy_player"},
		{"type": "heal", "amount": 50, "target": "friendly_player"},
		{"type": "heal", "amount": 50, "target": "friendly_units"},
		{"type": "buff", "attack": -5, "health": 1, "target": "enemy_units"},
		{"type": "draw", "amount": 2},
		{"type": "summon", "card": "soldier", "count": 9},
	]), "hand")
	check(targets(rules, id) == [-1] and play(rules, id), "effects without a choice are played without a target")
	check(rules.state.players[1].life == 13 and rules.state.players[0].life == 20, "player damage and limited healing")
	check(life(rules, own) == 6, "units heal up to their maximum")
	check(life(rules, enemy) == 3 and rules.state.cards[enemy].max_health == 7 and rules.state.cards[enemy].attack == 0, "buffs change the maximum and attack never goes below zero")
	check(rules.state.players[0].hand == [-103, -102], "drawn cards enter the hand in order")
	check(rules.state.players[0].board.size() == 4, "summoning stops when the battlefield is full")
	var summoned: int = rules.state.players[0].board[1]
	check(rules.state.cards[summoned].owner == 0 and not rules.state.cards[summoned].ready and rules.state.cards[summoned].max_health == 2, "summoned units follow the normal entry rules")
	check(definitions.soldier.health == 2 and not definitions.soldier.has("owner"), "definitions are never changed")
	# A chosen unit that died is skipped and the rest still resolves.
	rules = table("main")
	enemy = add(rules, 1, unit(2, 1))
	id = add(rules, 0, spell([{"type": "damage", "amount": 1, "target": "chosen_enemy_unit"}, {"type": "buff", "health": 5, "target": "chosen_enemy_unit"}, {"type": "draw", "amount": 1}]), "hand")
	check(play(rules, id, enemy) and rules.state.players[1].discard == [enemy] and rules.state.players[0].hand.size() == 1, "later effects cannot save a unit that left play")
	# Effects stop at the end of the match.
	rules = table("main")
	rules.state.players[1].life = 1
	rules.state.players[0].deck.clear()
	id = add(rules, 0, spell([{"type": "damage", "amount": 1, "target": "enemy_player"}, {"type": "draw", "amount": 1}]), "hand")
	var events := rules.apply_action(0, {"type": "play", "card": id, "target": -1})
	check(rules.state.winner == 0 and events.back() == {"type": "finished", "winner": 0}, "a win stops the remaining effects")
	rules = table("main")
	rules.state.players[0].deck.resize(1)
	play(rules, add(rules, 0, spell([{"type": "draw", "amount": 5}]), "hand"))
	check(rules.state.winner == 1, "drawing from an empty deck loses")
	# Supplied abilities.
	rules = table("main")
	check(play(rules, add(rules, 0, definitions.captain, "hand")) and rules.state.players[0].board.size() == 2, "Captain summons a Soldier")
	own = rules.state.players[0].board[1]
	check(play(rules, add(rules, 0, definitions.blessing, "hand"), own) and rules.state.cards[own].attack == 4 and life(rules, own) == 4, "Blessing improves the chosen unit")
	return true

func test_deaths() -> bool:
	# Deaths resolve in order, the active side first, and can cause more deaths.
	var rules := table()
	rules.state.players[0].life = 10
	var ping := [{"trigger": "death", "type": "damage", "amount": 1, "target": "all_units"}]
	var id := add(rules, 0, unit(5, 1, [], ping))
	var martyr := add(rules, 0, definitions.martyr)
	rules.state.cards[martyr].health = 1
	var other := add(rules, 1, unit(1, 1, [], ping))
	var far := add(rules, 1, unit(1, 3))
	var events := rules.apply_action(0, {"type": "attack", "card": id, "target": other})
	var deaths: Array = events.filter(func(event: Dictionary) -> bool: return event.type == "death").map(func(event: Dictionary) -> int: return event.card)
	check(deaths == [id, other, martyr], "chained deaths keep their order: %s" % [deaths])
	check(rules.state.players[0].life == 13 and life(rules, far) == 1, "every death effect resolves once")
	# A tie goes to the player who acted.
	for player in range(2):
		rules = table()
		rules.state.active_player = player
		for data in rules.state.players:
			data.life = 0
		rules._check_winner()
		check(rules.state.winner == player, "the active player wins a tie")
	# Units that revive each other forever are stopped.
	var all := definitions.duplicate()
	all.phoenix = unit(0, 1, [], [{"trigger": "death", "type": "summon", "card": "phoenix"}, {"trigger": "death", "type": "damage", "amount": 1, "target": "all_units"}])
	check(CardEffects.errors(all).is_empty(), "a card may summon itself")
	rules = table("main")
	rules.state.catalog = all
	for player in range(2):
		add(rules, player, all.phoenix)
	id = add(rules, 0, definitions.bolt, "hand")
	check(play(rules, id, rules.state.players[1].board[0]), "an endless chain still returns")
	check(rules.state.cards.size() < 110 and rules.state.winner == -1, "the chain is cut at the limit")
	check(rules.state.players.all(func(data: Dictionary) -> bool: return data.board.all(func(unit_id: int) -> bool: return life(rules, unit_id) > 0)), "no dead unit stays in play")
	return true

func test_rejections() -> bool:
	var rules := table("main")
	var own := add(rules, 0, unit(1, 1))
	var enemy := add(rules, 1, unit(1, 1, ["ward"]))
	var blessing := add(rules, 0, definitions.blessing, "hand")
	var bolt := add(rules, 0, definitions.bolt, "hand")
	var before := var_to_str(rules.state.cards) + var_to_str(rules.state.players)
	check(not play(rules, blessing) and not play(rules, blessing, enemy) and not play(rules, bolt, own) and not play(rules, bolt, enemy), "wrong targets are refused")
	check(before == var_to_str(rules.state.cards) + var_to_str(rules.state.players), "refused actions change nothing")
	return true

func test_views() -> bool:
	var rules := table("main")
	rules.state.opening_rolls = [6, 1]
	var catalog := var_to_str(definitions)
	var own := add(rules, 0, unit(1, 3, ["barrier"]))
	var enemy := add(rules, 1, unit(1, 3))
	var blessing := add(rules, 0, definitions.blessing, "hand")
	var captain := add(rules, 0, definitions.captain, "hand")
	var secret := add(rules, 1, definitions.storm, "hand")
	# Real decks: the unknown cards of the fixture have no data to show.
	for player in range(2):
		rules.state.players[player].deck = []
		for i in range(3):
			add(rules, player, definitions.soldier, "deck")
	var projections := [MatchProtocol.new(), MatchProtocol.new()]
	for step in range(3):
		if step == 1:
			check(play(rules, blessing, own), "friendly target accepted")
		elif step == 2:
			check(play(rules, captain), "summoning accepted")
		for player in range(2):
			var view: Dictionary = projections[player].build_view(rules, player, step)
			check(MatchProtocol.decode_view(MatchProtocol.encode_view(view)) == view, "view round trip after step %d" % step)
			check(not view.has("catalog"), "the catalog is not sent")
			for card in view.cards.values():
				check(not card.has("effects") and not card.has("attacked"), "views hold presentation fields only")
			for hidden in [secret] if player == 0 else rules.state.players[0].hand:
				check(not projections[player]._tokens.has(hidden), "hidden cards stay hidden")
			for action in view.actions:
				check(rules.get_legal_actions().has(projections[player].internal_action(action)), "projected actions stay legal")
			var token: int = projections[player]._tokens[own]
			check(view.cards[token].keywords == ["barrier"] and view.cards[token].max_health == (3 if step == 0 else 5), "keywords and maximum life are public")
			view.cards[token].keywords.clear()
			check(rules.state.cards[own].keywords == ["barrier"], "changing a view cannot change the match")
			for bad in ["barrier", [1], range(40)]:
				var malformed := view.duplicate(true)
				malformed.cards[token].keywords = bad
				check(not MatchProtocol.is_valid_view(malformed), "malformed keywords are refused")
	check(rules.state.players[0].board.size() == 3, "both seats saw the summoned unit")
	# An observation is enough to simulate, without touching the match.
	var simulation := MatchRules.new()
	simulation.state = rules.get_observation(0)
	var total := rules.state.cards.size()
	simulation._apply_effect({"type": "summon", "card": "soldier"}, captain, -1)
	check(simulation.state.players[0].board.size() == 4 and rules.state.cards.size() == total, "simulated summons stay in the simulation")
	check(enemy >= 0 and catalog == var_to_str(definitions), "the shared catalog is never changed")
	return true

func test_random_games() -> bool:
	var deck := {}
	for card_name in definitions:
		deck[card_name] = 8 if card_name == "resource" else 1
	var actions_played := 0
	var summons := 0
	for seed_value in range(60):
		var rules := MatchRules.new()
		rules.start(definitions, seed_value, null, deck, deck)
		var replay := MatchRules.new()
		replay.start(definitions, seed_value, null, deck, deck)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		while rules.state.winner == -1 and actions_played < 50000:
			var player: int = rules.state.active_player
			var legal := rules.get_legal_actions()
			var action: Dictionary = legal[rng.randi_range(0, legal.size() - 1)]
			check(not rules.apply_action(player, action).is_empty(), "every offered action is accepted")
			replay.apply_action(player, action)
			actions_played += 1
			var unique := {}
			var total := 0
			for data in rules.state.players:
				check(data.board.size() <= rules.state.settings.board, "the battlefield limit holds")
				for zone in ["deck", "hand", "board", "resources", "discard"]:
					total += data[zone].size()
					for id in data[zone]:
						unique[id] = true
			check(total == unique.size() and total == rules.state.cards.size(), "every card is in exactly one zone")
		check(var_to_str(rules.state.cards) == var_to_str(replay.state.cards) and var_to_str(rules.state.players) == var_to_str(replay.state.players), "same seed and actions, same match")
		summons += rules.state.cards.size() - 50
	check(actions_played < 50000 and summons > 0, "random matches end and summon units")
	return true
