extends SceneTree

const MatchRules = preload("res://modules/rules/match_rules.gd")
const EnemyAI = preload("res://modules/enemy_ai/enemy_ai.gd")

var failed: int = 0
var checks: int = 0
var definitions: Dictionary = {}

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	if OS.get_cmdline_user_args().has("--verify-failure"):
		check(false, "Intentional runner failure")
		quit(1)
		return
	for name in ["resource", "soldier", "guardian", "bolt"]:
		definitions[name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/%s.json" % name))
	for test in ["test_rules", "test_ai", "test_shuffle", "test_random_games"]:
		if call(test) != true:
			failed += 1
	print("DUEL TESTS: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

func fresh() -> MatchRules:
	var rules := MatchRules.new()
	rules.start(definitions, 3)
	return rules

func put(rules: MatchRules, player: int, name: String, zone: String) -> int:
	for id in rules.state.cards:
		var card: Dictionary = rules.state.cards[id]
		if card.owner == player and card.name == name and not rules.state.players[player][zone].has(id):
			for source in ["deck", "hand", "board", "resources", "discard"]:
				rules.state.players[player][source].erase(id)
			rules.state.players[player][zone].append(id)
			return id
	return -1

func test_rules() -> bool:
	var starters := [0, 0]
	for match_seed in range(256):
		var opening := MatchRules.new()
		opening.start(definitions, match_seed)
		var rolls := opening.state.opening_rolls
		check(rolls[0] >= 1 and rolls[0] <= 6 and rolls[1] >= 1 and rolls[1] <= 6 and rolls[0] != rolls[1], "opening dice are in range and ties are rerolled")
		check(opening.state.active_player == (0 if rolls[0] > rolls[1] else 1), "the higher die determines the first player")
		starters[opening.state.active_player] += 1
		check(opening.state.players[opening.state.active_player].hand.size() == 6 and opening.state.players[1 - opening.state.active_player].hand.size() == 5, "only the dice winner takes the first draw")
	check(starters[0] > 0 and starters[1] > 0, "either seat can win the opening roll")
	var rules := fresh()
	check(rules.state.players[0].hand.size() == 6 and rules.state.players[1].hand.size() == 5, "opening and first draw")
	var before := var_to_str(rules.state.cards) + var_to_str(rules.state.players)
	check(rules.apply_action(1, {"type": "end"}).is_empty(), "wrong player rejected")
	check(before == var_to_str(rules.state.cards) + var_to_str(rules.state.players), "rejection is atomic")
	var resource := put(rules, 0, "resource", "hand")
	check(not rules.apply_action(0, {"type": "play", "card": resource, "target": -1}).is_empty(), "resource legal")
	check(rules.state.players[0].energy == 1, "resource gives immediate energy")
	check(rules.state.players[0].resources.has(resource) and not rules.state.players[0].discard.has(resource), "active resources stay out of the graveyard")
	resource = put(rules, 0, "resource", "hand")
	check(rules.apply_action(0, {"type": "play", "card": resource, "target": -1}).is_empty(), "one resource per turn")
	var soldier := put(rules, 0, "soldier", "hand")
	check(rules.apply_action(0, {"type": "play", "card": soldier, "target": -1}).is_empty(), "insufficient energy")
	rules.state.players[0].energy = 5
	rules.apply_action(0, {"type": "play", "card": soldier, "target": -1})
	check(not rules.state.cards[soldier].ready, "summoning sickness")
	check(rules.state.players[0].board.has(soldier) and not rules.state.players[0].discard.has(soldier), "living units stay on the battlefield")
	var defender := put(rules, 1, "soldier", "board")
	rules.state.phase = "combat"
	rules.state.cards[soldier].ready = true
	check(rules.apply_action(0, {"type": "attack", "card": soldier, "target": -1}).is_empty(), "enemy board blocks face attacks")
	rules.apply_action(0, {"type": "attack", "card": soldier, "target": defender})
	check(rules.state.players[0].discard.has(soldier) and rules.state.players[1].discard.has(defender), "simultaneous deaths")
	rules = fresh()
	for i in range(4):
		put(rules, 0, "soldier", "board")
	rules.state.players[0].energy = 10
	var guardian := put(rules, 0, "guardian", "hand")
	check(rules.apply_action(0, {"type": "play", "card": guardian, "target": -1}).is_empty(), "full board")
	var bolt := put(rules, 0, "bolt", "hand")
	check(rules.apply_action(0, {"type": "play", "card": bolt, "target": guardian}).is_empty(), "friendly spell target rejected")
	rules.state.players[1].life = 3
	rules.apply_action(0, {"type": "play", "card": bolt, "target": -1})
	check(rules.state.winner == 0, "lethal spell")
	check(rules.state.players[0].discard.has(bolt), "resolved spell enters its owner's graveyard")
	rules = fresh()
	bolt = put(rules, 0, "bolt", "hand")
	defender = put(rules, 1, "soldier", "board")
	rules.state.players[0].energy = 2
	rules.apply_action(0, {"type": "play", "card": bolt, "target": defender})
	check(rules.state.players[0].discard.has(bolt) and rules.state.players[1].discard.has(defender), "spell and destroyed target enter their respective graveyards")
	rules = fresh()
	while rules.state.players[1].hand.size() < 10:
		put(rules, 1, "resource" if rules.state.players[1].hand.size() < 8 else "soldier", "hand")
	var remaining: int = rules.state.players[1].deck.size()
	var overflow: int = rules.state.players[1].deck.back()
	rules.apply_action(0, {"type": "end"})
	check(rules.state.players[1].hand.size() == 10 and rules.state.players[1].deck.size() == remaining - 1, "overdraw discarded")
	check(rules.state.players[1].discard.has(overflow), "overdraw enters the graveyard")
	for id in rules.state.players[0].deck.duplicate():
		rules.state.players[0].deck.erase(id)
		rules.state.players[0].discard.append(id)
	rules.apply_action(1, {"type": "end"})
	check(rules.state.winner == 1, "deck out loss")
	return true

func test_ai() -> bool:
	var rules := fresh()
	put(rules, 0, "bolt", "hand")
	rules.state.players[0].energy = 2
	rules.state.players[1].life = 3
	var view := rules.get_observation(0)
	for id in rules.state.players[1].hand + rules.state.players[0].deck + rules.state.players[1].deck:
		check(not view.cards.has(id), "hidden card excluded")
	var normal := EnemyAI.new("res://data/enemies/normal/deck.csv", "res://data/enemies/normal/behavior.ini", MatchRules.new)
	var immediate := MatchRules.new()
	immediate.state = rules.state.copy()
	immediate.apply_action(0, normal.choose_action(view, rules.get_legal_actions()))
	check(immediate.state.winner == 0, "normal finds lethal")
	put(rules, 0, "bolt", "hand")
	rules.state.players[0].energy = 4
	rules.state.players[1].life = 6
	for id in rules.state.players[0].hand.duplicate():
		if rules.state.cards[id].name != "bolt":
			rules.state.players[0].hand.erase(id)
			rules.state.players[0].discard.append(id)
	var hard := EnemyAI.new("res://data/enemies/hard/deck.csv", "res://data/enemies/hard/behavior.ini", MatchRules.new)
	var action := hard.choose_action(rules.get_observation(0), rules.get_legal_actions())
	check(action.type == "play" and rules.state.cards[action.card].name == "bolt", "hard starts two-action lethal")
	rules.apply_action(0, action)
	action = hard.choose_action(rules.get_observation(0), rules.get_legal_actions())
	rules.apply_action(0, action)
	check(rules.state.winner == 0 and hard.visited <= 4096, "hard finishes plan within budget")
	return true

func test_random_games() -> bool:
	var total := 0
	for seed_value in range(250):
		var rules := MatchRules.new()
		rules.start(definitions, seed_value)
		var replay := MatchRules.new()
		replay.start(definitions, seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		while rules.state.winner == -1:
			var player: int = rules.state.active_player
			var actions := rules.get_legal_actions()
			var action: Dictionary = actions[rng.randi_range(0, actions.size() - 1)]
			rules.apply_action(player, action)
			replay.apply_action(player, action)
			var ids: Array = []
			for data in rules.state.players:
				for zone in ["deck", "hand", "board", "resources", "discard"]:
					ids.append_array(data[zone])
			var unique := {}
			for id in ids:
				unique[id] = true
			check(ids.size() == 40 and unique.size() == 40, "card conservation")
			check(var_to_str(rules.state.players) == var_to_str(replay.state.players) and var_to_str(rules.state.cards) == var_to_str(replay.state.cards), "deterministic replay")
			total += 1
			if total > 50000:
				check(false, "automatic games terminate")
				return true
	print("Automatic legal actions: ", total)
	check(total >= 10000, "at least 10000 legal actions")
	return true

func test_shuffle() -> bool:
	var counts := {}
	var config := MatchConfig.new()
	config.starting_hand = 1
	var sample: Dictionary = definitions.resource.duplicate()
	sample.copies = 4
	for seed_value in range(24000):
		var rules := MatchRules.new()
		rules.start({"resource": sample}, seed_value, config)
		var hand: Array = rules.state.players[0].hand.duplicate()
		hand.reverse()
		var order: String = str(rules.state.players[0].deck + hand)
		counts[order] = counts.get(order, 0) + 1
	var chi_square := 0.0
	for count in counts.values():
		chi_square += pow(count - 1000.0, 2) / 1000.0
	check(counts.size() == 24 and chi_square < 41.6, "four-card shuffle distribution")
	print("Shuffle chi-square: ", chi_square)
	return true
