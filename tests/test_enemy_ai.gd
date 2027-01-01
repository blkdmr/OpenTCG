extends SceneTree

const MatchRules = preload("res://modules/rules/match_rules.gd")
const EnemyAI = preload("res://modules/enemy_ai/enemy_ai.gd")
const EnemyAIModuleScript = preload("res://modules/enemy_ai/enemy_ai_module.gd")

var failed: int = 0
var checks: int = 0
var definitions: Dictionary = {}
var fixture_root: String = "user://enemy-ai-tests-" + str(Time.get_ticks_usec())
var behavior_text: String = FileAccess.get_file_as_string("res://data/enemies/normal/behavior.ini")
var deck_text: String = FileAccess.get_file_as_string("res://data/enemies/normal/deck.csv")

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
	for file_name in DirAccess.get_files_at("res://data/cards"):
		var card_name := file_name.get_basename()
		definitions[card_name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/%s.json" % card_name))
	for test in ["test_configuration", "test_search", "test_budget", "test_hidden_information", "test_file_tuning", "test_styles", "test_style_results", "test_spell_categories"]:
		if call(test) != true:
			failed += 1
	for folder in DirAccess.get_directories_at(fixture_root):
		var path := fixture_root.path_join(folder)
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file))
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(fixture_root)
	print("ENEMY AI: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

func discover(directory: String = "res://data/enemies") -> Dictionary:
	var module := EnemyAIModuleScript.new()
	var result := module.discover(definitions, 5, directory, MatchRules.new)
	module.free()
	return result

func write_enemy(folder: String, ini: String, csv: String) -> EnemyAI:
	var path := fixture_root.path_join(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path.path_join("behavior.ini"), FileAccess.WRITE)
	file.store_string(ini)
	file.close()
	file = FileAccess.open(path.path_join("deck.csv"), FileAccess.WRITE)
	file.store_string(csv)
	file.close()
	return EnemyAI.new(path.path_join("deck.csv"), path.path_join("behavior.ini"), MatchRules.new)

func position() -> MatchRules:
	var rules := MatchRules.new()
	rules.state = MatchState.new()
	rules.state.settings = {"life": 20, "opening": 5, "hand": 10, "board": 4, "energy": 10}
	for player in range(2):
		var deck: Array = []
		for i in range(10):
			deck.append(-100 - player * 100 - i)
		rules.state.players.append({"life": 20, "energy": 0, "max_energy": 0, "deck": deck, "hand": [], "board": [], "resources": [], "discard": []})
	return rules

func add_card(rules: MatchRules, player: int, card_name: String, zone: String) -> int:
	var id := rules.state.cards.size()
	var card: Dictionary = definitions[card_name].duplicate()
	card.merge({"id": id, "owner": player, "ready": true}, true)
	rules.state.cards[id] = card
	rules.state.players[player][zone].append(id)
	return id

func test_configuration() -> bool:
	var discovered := discover()
	check(discovered.errors.is_empty() and discovered.enemies.size() == 10, "all neutral enemies and seven characters load")
	var expected := {
		"easy": [2, 128, [0, 0, 0, 0]],
		"easy_ember": [2, 128, [10, 0, 100, 20]],
		"easy_rook": [2, 128, [100, 0, 0, 30]],
		"hard": [8, 4096, [0, 0, 0, 0]],
		"hard_bastion": [8, 4096, [100, 20, 10, 100]],
		"hard_vex": [8, 4096, [10, 100, 80, 20]],
		"normal": [4, 1024, [0, 0, 0, 0]],
		"normal_alder": [4, 1024, [30, 10, 0, 100]],
		"normal_mira": [4, 1024, [0, 100, 10, 40]],
		"normal_warden": [4, 1024, [20, 10, 20, 60]],
	}
	check(discovered.enemies.map(func(enemy: EnemyAI) -> String: return enemy.behavior_path.get_base_dir().get_file()) == expected.keys(), "discovery sorts characters by folder name")
	for enemy: EnemyAI in discovered.enemies:
		var folder := enemy.behavior_path.get_base_dir().get_file()
		var settings: Array = expected[folder]
		check(enemy.depth == settings[0] and enemy.node_budget == settings[1], "character uses its difficulty's search limits")
		if folder != "normal_warden":
			check(enemy.deck == {"resource": 8, "soldier": 4, "guardian": 4, "bolt": 4}, "characters share the same starter deck")
		check([enemy.style.unit_combat, enemy.style.spell_removal, enemy.style.direct_damage, enemy.style.board_development] == settings[2], "character loads its distinct configured style")
		check(enemy.validation_error(definitions, 20).contains("at least 21"), "enemy minimum deck size follows opening settings")
	for folder in ["easy", "hard", "normal"]:
		write_enemy(folder, FileAccess.get_file_as_string("res://data/enemies/%s/behavior.ini" % folder), deck_text)
	write_enemy("fourth", behavior_text.replace('name="Normal"', 'name="Fourth"'), deck_text)
	discovered = discover(fixture_root)
	check(discovered.enemies.size() == 4 and discovered.enemies[1].display_name == "Fourth", "a fourth folder is discovered without code changes")
	for row in [
		["", "header"], ["name,copies\nresource,8\n", "header"],
		["card_id,copies\nresource,0\n", "positive integer"],
		["card_id,copies\nresource,-1\n", "positive integer"],
		["card_id,copies\nresource,1.5\n", "positive integer"],
		["card_id,copies\nresource,2,3\n", "line 2"],
		["card_id,copies\nresource,6\nresource,2\n", "duplicate"],
		["card_id,copies\nmissing,8\n", "unknown card ID"],
		["card_id,copies\nresource,5\n", "at least 6"],
	]:
		var enemy := write_enemy("invalid", behavior_text, row[0])
		var error := enemy.validation_error(definitions, 5)
		check(error.begins_with(enemy.deck_path) and error.contains(row[1]), "invalid CSV reports its file and problem: " + row[1])
	for entry in [
		["enemy", "name", ""], ["enemy", "description", 42], ["enemy", "name", null],
		["search", "depth", 0], ["search", "depth", -1], ["search", "depth", 1.5],
		["search", "node_budget", 0], ["search", "node_budget", "1024"], ["search", "node_budget", null],
		["style", "unit_combat", -1], ["style", "spell_removal", 101],
		["style", "direct_damage", 50.0], ["style", "board_development", "50"],
		["style", "unit_combat", null], ["style", "spell_removal", true],
	]:
		var config := ConfigFile.new()
		config.parse(behavior_text)
		if entry[2] == null:
			config.erase_section_key(entry[0], entry[1])
		else:
			config.set_value(entry[0], entry[1], entry[2])
		var enemy := write_enemy("invalid", config.encode_to_text(), deck_text)
		var error := enemy.validation_error(definitions, 5)
		check(error.begins_with(enemy.behavior_path) and error.contains(entry[1]), "invalid INI reports its file and field: " + entry[1])
	var missing := EnemyAI.new(fixture_root + "/missing.csv", "res://data/enemies/normal/behavior.ini", MatchRules.new)
	check(missing.validation_error(definitions, 5).contains("missing.csv: could not read"), "unreadable CSV is rejected")
	missing = EnemyAI.new("res://data/enemies/normal/deck.csv", fixture_root + "/missing.ini", MatchRules.new)
	check(missing.validation_error(definitions, 5).contains("missing.ini: could not read"), "unreadable INI is rejected")
	discovered = discover(fixture_root)
	check(discovered.enemies.size() == 4 and discovered.errors.size() == 1 and discovered.errors[0].contains("behavior.ini"), "invalid enemy is excluded with a file-specific error")
	check(discover(fixture_root + "/missing").errors.size() == 1, "unreadable discovery directory is reported")
	return true

func test_search() -> bool:
	var enemy := write_enemy("search", behavior_text, deck_text)
	var rules := position()
	var bolt := add_card(rules, 0, "bolt", "hand")
	rules.state.players[0].energy = 2
	rules.state.players[1].life = 3
	check(enemy.choose_action(rules.state, rules.get_legal_actions()) == {"type": "play", "card": bolt, "target": -1}, "minimax finds an immediate victory")
	check(enemy._evaluate(rules.state, 0) == -enemy._evaluate(rules.state, 1), "evaluation is enemy material minus player material")
	var shallow := write_enemy("shallow", behavior_text.replace("depth=4", "depth=1"), deck_text)
	rules = position()
	bolt = add_card(rules, 0, "bolt", "hand")
	var blocker := add_card(rules, 1, "guardian", "board")
	rules.state.cards[blocker].health = 3
	for i in range(2):
		var attacker := add_card(rules, 0, "soldier", "board")
		rules.state.cards[attacker].attack = 4
	rules.state.players[0].energy = 2
	rules.state.players[1].life = 8
	var greedy := shallow.choose_action(rules.state, rules.get_legal_actions())
	var planned := enemy.choose_action(rules.state, rules.get_legal_actions())
	check(greedy == {"type": "play", "card": bolt, "target": -1}, "one-action evaluation prefers face damage in the combination fixture")
	check(planned == {"type": "play", "card": bolt, "target": blocker}, "minimax clears a blocker to set up a four-action victory")
	check(enemy.completed_depth == 4, "combination search completes all four action plies")
	for i in range(4):
		var action := enemy.choose_action(rules.state, rules.get_legal_actions())
		rules.apply_action(0, action)
	check(rules.state.winner == 0, "consecutive same-player actions remain maximizing and complete the combination")
	rules = position()
	bolt = add_card(rules, 0, "bolt", "hand")
	var threat := add_card(rules, 1, "soldier", "board")
	rules.state.players[0].energy = 2
	rules.state.players[0].life = 3
	check(shallow.choose_action(rules.state, rules.get_legal_actions()).target == -1, "one-action evaluation misses the visible lethal response")
	enemy = write_enemy("defense", behavior_text.replace("depth=4", "depth=5"), deck_text)
	check(enemy.choose_action(rules.state, rules.get_legal_actions()) == {"type": "play", "card": bolt, "target": threat}, "minimax defends against an opponent's visible response")
	var deeper := write_enemy("deeper", behavior_text.replace("depth=4", "depth=6"), deck_text)
	add_card(rules, 1, "soldier", "board")
	rules.state.players[0].life = 6
	var defense := deeper.choose_action(rules.state, rules.get_legal_actions())
	check(defense.type == "play" and defense.target != -1, "consecutive opponent attacks remain minimizing")
	check(deeper.completed_depth == 6, "search reaches the second opposing attack")
	for category in enemy.style:
		enemy.style[category] = 100
	rules.state.winner = 0
	check(enemy._evaluate(rules.state, 0) == INF and enemy._evaluate(rules.state, 1) == -INF, "terminal wins and losses override all styles")
	return true

func test_budget() -> bool:
	var rules := position()
	add_card(rules, 0, "soldier", "hand")
	add_card(rules, 0, "resource", "hand")
	rules.state.players[0].energy = 2
	var actions := rules.get_legal_actions()
	var original := rules.state.copy()
	var shallow := write_enemy("shallow", behavior_text.replace("depth=4", "depth=1"), deck_text)
	var immediate := shallow.choose_action(rules.state, actions)
	for budget in [1, 2, actions.size(), actions.size() + 1, 64, 1024]:
		var enemy := write_enemy("budget", behavior_text.replace("node_budget=1024", "node_budget=%d" % budget), deck_text)
		var chosen := enemy.choose_action(rules.state, actions)
		var visited := enemy.visited
		var completed := enemy.completed_depth
		check(actions.has(chosen), "budgeted search returns a supplied legal action")
		check(visited <= budget, "simulation budget is shared across iterative depths")
		check(chosen == enemy.choose_action(rules.state, actions) and visited == enemy.visited and completed == enemy.completed_depth, "same observation and configuration give identical decisions and work")
		check(original.players == rules.state.players and original.cards == rules.state.cards and original.settings == rules.state.settings, "search leaves original collections unchanged")
		check(original.active_player == rules.state.active_player and original.phase == rules.state.phase and original.turn == rules.state.turn and original.winner == rules.state.winner and original.resource_played == rules.state.resource_played and original.opening == rules.state.opening and original.opening_rolls == rules.state.opening_rolls, "search leaves original turn and phase flags unchanged")
		if budget < actions.size():
			check(completed == 0 and chosen == actions[0], "partial first iteration uses the best immediate action already evaluated")
		if budget == actions.size() + 1:
			check(completed == 1 and chosen == immediate, "incomplete deeper iteration preserves the last completed result")
	var enemy := write_enemy("budget", behavior_text.replace("node_budget=1024", "node_budget=2"), deck_text)
	var reordered: Array = [actions[1], actions[0], actions[2], actions[3]]
	check(enemy.choose_action(rules.state, reordered) == actions[0], "partial immediate fallback compares evaluated actions instead of always using the first")
	check(enemy.choose_action(rules.state, []).is_empty() and enemy.visited == 0, "no legal actions means no simulation")
	rules = position()
	var tied := write_enemy("tied", behavior_text.replace("depth=4", "depth=1"), deck_text)
	check(tied.choose_action(rules.state, rules.get_legal_actions()) == {"type": "advance"}, "equal scores follow stable supplied action order")
	return true

func test_hidden_information() -> bool:
	var enemy := write_enemy("search", behavior_text, deck_text)
	for category in enemy.style:
		enemy.style[category] = 100
	var rules := MatchRules.new()
	rules.start(definitions, 3)
	for player in range(2):
		rules.state.active_player = player
		var view := rules.get_observation(player)
		var actions := rules.get_legal_actions()
		var chosen := enemy.choose_action(view, actions)
		for seat in range(2):
			for zone in ["deck", "hand"]:
				if zone == "hand" and seat == player:
					continue
				rules.state.players[seat][zone].reverse()
				for id in rules.state.players[seat][zone]:
					rules.state.cards[id].name = "changed_hidden_identity"
		var changed := rules.get_observation(player)
		check(var_to_str(view.players) == var_to_str(changed.players) and var_to_str(view.cards) == var_to_str(changed.cards), "hidden identity and order changes preserve the observation for either seat")
		check(chosen == enemy.choose_action(changed, actions), "hidden identities and deck order do not affect decisions")
		for seat in range(2):
			check(view.players[seat].deck.size() == rules.state.players[seat].deck.size(), "observation preserves deck counts")
		check(view.players[1 - player].hand.size() == rules.state.players[1 - player].hand.size(), "observation preserves unknown hand placeholders")
	rules = position()
	var unknown: int = rules.state.players[1].deck.back()
	rules.apply_action(0, {"type": "end"})
	check(rules.state.players[1].hand.has(unknown) and not rules.state.cards.has(unknown), "future draws remain unknown")
	check(rules.get_legal_actions() == [{"type": "advance"}, {"type": "end"}], "unknown hand cards cannot generate play actions")
	unknown = rules.state.players[0].deck.back()
	rules.apply_action(1, {"type": "end"})
	check(rules.state.players[0].hand.has(unknown) and not rules.state.cards.has(unknown), "future enemy draws also remain unknown")
	check(rules.get_legal_actions().has(enemy.choose_action(rules.state, rules.get_legal_actions())), "search crosses unknown draws without inventing playable cards")
	rules = position()
	rules.state.settings.hand = 1
	rules.state.players[1].hand = [-300]
	unknown = rules.state.players[1].deck.back()
	rules.apply_action(0, {"type": "end"})
	check(rules.state.players[1].hand == [-300] and rules.state.players[1].discard.has(unknown), "unknown overdraw enters discard without revealing an identity")
	check(rules.get_legal_actions().has(enemy.choose_action(rules.state, rules.get_legal_actions())), "search supports a full unknown hand and unknown discard")
	rules = position()
	rules.state.players[1].deck.clear()
	for i in range(2):
		if rules.state.winner == -1:
			rules.apply_action(0, enemy.choose_action(rules.state, rules.get_legal_actions()))
	check(rules.state.winner == 0, "empty simulated deck uses the real deck-out rule")
	return true

func test_file_tuning() -> bool:
	var rules := position()
	var soldier := add_card(rules, 0, "soldier", "hand")
	add_card(rules, 0, "resource", "hand")
	rules.state.players[0].energy = 2
	var normal := write_enemy("normal", behavior_text, deck_text)
	var shallow := write_enemy("shallow", behavior_text.replace("depth=4", "depth=1"), deck_text)
	check(shallow.choose_action(rules.state, rules.get_legal_actions()) == {"type": "play", "card": soldier, "target": -1}, "neutral style preserves original board development")
	normal.choose_action(rules.state, rules.get_legal_actions())
	check(shallow.completed_depth == 1 and normal.completed_depth > shallow.completed_depth and normal.visited > shallow.visited, "editing depth changes actual search work")
	var limited := write_enemy("limited", behavior_text.replace("node_budget=1024", "node_budget=1"), deck_text)
	limited.choose_action(rules.state, rules.get_legal_actions())
	check(limited.visited == 1 and limited.completed_depth == 0, "editing node budget changes the simulation limit")
	return true

func test_styles() -> bool:
	# Equal decks and search settings: only the style changes.
	for player in range(2):
		var rules := position()
		rules.state.active_player = player
		var bolt := add_card(rules, player, "bolt", "hand")
		var guardian := add_card(rules, player, "guardian", "hand")
		var target := add_card(rules, 1 - player, "soldier", "board")
		rules.state.cards[target].health = 3
		rules.state.players[player].energy = 3
		var choices: Dictionary = {}
		for category in ["direct_damage", "spell_removal", "board_development"]:
			var enemy := write_enemy("style", behavior_text.replace("depth=4", "depth=1").replace(category + "=0", category + "=100"), deck_text)
			choices[category] = enemy.choose_action(rules.state, rules.get_legal_actions())
			check(enemy.completed_depth == 1, "style comparison completes the same depth")
		check(choices.direct_damage == {"type": "play", "card": bolt, "target": -1}, "direct style prefers face damage")
		check(choices.spell_removal == {"type": "play", "card": bolt, "target": target}, "removal style prefers clearing the unit")
		check(choices.board_development == {"type": "play", "card": guardian, "target": -1}, "development style prefers deploying a unit")

		rules = position()
		rules.state.active_player = player
		rules.state.phase = "combat"
		var ids: Array = []
		for stats in [[2, 6], [4, 2], [3, 5], [2, 7]]:
			var owner: int = player if ids.size() < 2 else 1 - player
			var id := add_card(rules, owner, "soldier", "board")
			rules.state.cards[id].attack = stats[0]
			rules.state.cards[id].health = stats[1]
			ids.append(id)
		var neutral := write_enemy("neutral", behavior_text, deck_text)
		var fighter := write_enemy("fighter", behavior_text.replace("unit_combat=0", "unit_combat=100"), deck_text)
		check(neutral.choose_action(rules.state, rules.get_legal_actions()) == {"type": "attack", "card": ids[0], "target": ids[2]}, "neutral combat uses the first unit")
		check(fighter.choose_action(rules.state, rules.get_legal_actions()) == {"type": "attack", "card": ids[1], "target": ids[2]}, "combat preference changes the attack sequence")
		check(neutral.completed_depth == 4 and fighter.completed_depth == 4, "combat comparison completes the same depth and budget")
		# Every extreme style must still win immediately and stop a visible lethal.
		for category in fighter.style:
			var enemy := write_enemy("priority", behavior_text.replace("depth=4", "depth=5").replace(category + "=0", category + "=100"), deck_text)
			rules = position()
			rules.state.active_player = player
			bolt = add_card(rules, player, "bolt", "hand")
			target = add_card(rules, 1 - player, "soldier", "board")
			rules.state.players[player].energy = 2
			rules.state.players[1 - player].life = 3
			check(enemy.choose_action(rules.state, rules.get_legal_actions()) == {"type": "play", "card": bolt, "target": -1}, "immediate victory overrides each extreme style")
			rules.state.players[1 - player].life = 20
			rules.state.players[player].life = 3
			check(enemy.choose_action(rules.state, rules.get_legal_actions()) == {"type": "play", "card": bolt, "target": target}, "visible lethal defense overrides each extreme style")
	return true

func test_style_results() -> bool:
	var enemy := write_enemy("results", behavior_text, deck_text)
	var rules := position()
	var bolt := add_card(rules, 0, "bolt", "hand")
	var target := add_card(rules, 1, "guardian", "board")
	rules.state.players[0].energy = 2
	var action := {"type": "play", "card": bolt, "target": target}
	var before := rules.state.copy()
	rules.apply_action(0, action)
	var gains := enemy._style_gains(before, rules.state, action, {})
	check(gains == {"spell_removal": 4.0}, "partial spell damage credits material after card and energy costs")
	var base := enemy._evaluate(rules.state, 0)
	for intensity in [0, 50, 100]:
		enemy.style.spell_removal = intensity
		check(enemy._evaluate(rules.state, 0, gains) == base + 2.0 * intensity / 100.0, "style intensity scales useful results")
	enemy.style.direct_damage = 100
	check(enemy._evaluate(rules.state, 0, gains) == base + 2.0, "unrelated intensity does not affect a removal")
	check(enemy._style_gains(before, rules.state, action, {"spell_removal": 9.0}) == {"spell_removal": 10.0}, "category gains saturate")
	check(gains == {"spell_removal": 4.0}, "branch accumulation leaves sibling gains unchanged")
	for damage in [0, 1, 3, 30]:
		rules.state = before.copy()
		rules.state.cards[target].health = 1
		rules.state.cards[bolt].damage = damage
		var start := rules.state.copy()
		rules.apply_action(0, action)
		var result := enemy._style_gains(start, rules.state, action, {})
		check(result.spell_removal == (0.0 if damage == 0 else 4.0), "zero effect earns nothing and overkill earns no extra")
	rules = position()
	var attacker := add_card(rules, 0, "soldier", "board")
	target = add_card(rules, 1, "guardian", "board")
	rules.state.phase = "combat"
	before = rules.state.copy()
	action = {"type": "attack", "card": attacker, "target": target}
	rules.apply_action(0, action)
	check(enemy._style_gains(before, rules.state, action, {}) == {"unit_combat": 0.0}, "losing a unit for insufficient damage earns no bonus")
	check(enemy._style_gains(before, rules.state, action, {"direct_damage": 10.0}) == {"direct_damage": 10.0, "unit_combat": 0.0}, "categories accumulate independently")
	rules = position()
	attacker = add_card(rules, 0, "soldier", "board")
	bolt = add_card(rules, 0, "bolt", "hand")
	target = add_card(rules, 1, "soldier", "board")
	rules.state.cards[attacker].health = 10
	rules.state.cards[target].attack = 1
	rules.state.cards[target].health = 3
	rules.state.players[0].energy = 2
	before = rules.state.copy()
	action = {"type": "play", "card": bolt, "target": target}
	rules.apply_action(0, action)
	var removal_gains := enemy._style_gains(before, rules.state, action, {})
	var spell_material := enemy._material(rules.state, 0)
	rules.state = before.copy()
	rules.state.phase = "combat"
	before = rules.state.copy()
	action = {"type": "attack", "card": attacker, "target": target}
	rules.apply_action(0, action)
	var combat_gains := enemy._style_gains(before, rules.state, action, {})
	check(spell_material == enemy._material(rules.state, 0), "two methods can remove the same unit with equal final material")
	check(removal_gains == {"spell_removal": 6.0} and combat_gains == {"unit_combat": 6.0}, "equal material retains the method used to obtain it")
	enemy.style.spell_removal = 100
	enemy.style.unit_combat = 0
	check(enemy._evaluate(rules.state, 0, removal_gains) > enemy._evaluate(rules.state, 0, combat_gains), "removal preference distinguishes equal-material methods")
	enemy.style.spell_removal = 0
	enemy.style.unit_combat = 100
	check(enemy._evaluate(rules.state, 0, combat_gains) > enemy._evaluate(rules.state, 0, removal_gains), "combat preference distinguishes equal-material methods")
	var opponent_before := rules.state.copy()
	opponent_before.active_player = 1
	check(enemy._style_gains(opponent_before, rules.state, action, gains) == gains, "opposing actions never earn our style bonus")
	rules = position()
	var resource := add_card(rules, 0, "resource", "hand")
	before = rules.state.copy()
	action = {"type": "play", "card": resource, "target": -1}
	rules.apply_action(0, action)
	check(enemy._style_gains(before, rules.state, action, {}) == {}, "resource development belongs only to the material base")
	before = rules.state.copy()
	action = {"type": "advance"}
	rules.apply_action(0, action)
	check(enemy._style_gains(before, rules.state, action, {}) == {}, "phase changes earn no style bonus")
	for category in enemy.style:
		enemy.style[category] = 100
	check(enemy._evaluate(rules.state, 0, {"unit_combat": 10.0, "spell_removal": 10.0, "direct_damage": 10.0, "board_development": 10.0}) == enemy._material(rules.state, 0) + 20.0, "total style bonus is bounded")
	return true

func test_spell_categories() -> bool:
	var enemy := write_enemy("categories", behavior_text, deck_text)
	var cases := [["storm", -1, "spell_removal"], ["blessing", 1, "board_development"], ["bolt", -1, "direct_damage"], ["bolt", 2, "spell_removal"]]
	for entry in cases:
		var rules := position()
		var spell := add_card(rules, 0, entry[0], "hand")
		add_card(rules, 0, "soldier", "board")
		add_card(rules, 1, "soldier", "board")
		rules.state.players[0].energy = 10
		var before := rules.state.copy()
		var action := {"type": "play", "card": spell, "target": entry[1]}
		check(not rules.apply_action(0, action).is_empty(), "%s is legal" % entry[0])
		check(enemy._style_gains(before, rules.state, action, {}).keys() == [entry[2]], "%s counts as %s" % [entry[0], entry[2]])
	# The AI receives only the state, which must be enough to simulate a summon.
	var rules := position()
	rules.state.catalog = definitions
	var captain := add_card(rules, 0, "captain", "hand")
	rules.state.players[0].energy = 4
	var before := var_to_str(rules.state.cards)
	check(enemy.choose_action(rules.get_observation(0), rules.get_legal_actions()) == {"type": "play", "card": captain, "target": -1}, "the AI plays a unit that summons another")
	check(before == var_to_str(rules.state.cards), "simulated summons leave the match unchanged")
	return true
