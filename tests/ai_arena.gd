extends SceneTree
## Plays AI opponents against each other and prints the results. A manual balancing tool,
## not a regression test. Every seed is played twice, with the seats swapped.
##
##   godot --headless --path . --script tests/ai_arena.gd -- a=easy_ember b=normal games=100
##
## Options: a, b (folders in data/enemies, or complete paths), games, seed (the first one), deck (a folder whose
## deck both use), script_a and script_b (another AI script with the same constructor).

const MatchRules = preload("res://modules/rules/match_rules.gd")
const MAX_ACTIONS: int = 1000

var options: Dictionary = {"a": "normal", "b": "normal", "games": "20", "seed": "1", "deck": "", "script_a": "res://modules/enemy_ai/enemy_ai.gd", "script_b": "res://modules/enemy_ai/enemy_ai.gd"}
var definitions: Dictionary = {}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=", true, 1)
		if parts.size() != 2 or not options.has(parts[0]):
			_fail("Unknown option '%s'. Use name=value with: %s." % [argument, ", ".join(options.keys())])
			return
		options[parts[0]] = parts[1]
	for file_name in DirAccess.get_files_at("res://data/cards"):
		if file_name.ends_with(".json"):
			definitions[file_name.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/" + file_name))
	var config: MatchConfig = load("res://data/match_config.tres")
	var sides: Array = []
	for side in ["a", "b"]:
		var folder := _folder(options[side])
		var deck_folder := folder if options.deck == "" else _folder(options.deck)
		var enemy: Opponent = load(options["script_" + side]).new(deck_folder + "deck.csv", folder + "behavior.ini", MatchRules.new)
		var error := enemy.validation_error(definitions, config.starting_hand)
		if error != "":
			_fail(error)
			return
		sides.append({"enemy": enemy, "wins": 0, "decisions": 0, "time": 0, "slowest": 0, "nodes": 0, "depth": 0, "face": 0, "trade": 0, "removal": 0, "burn": 0, "unit": 0})
	var unfinished := 0
	var turns := 0
	var games := maxi(2, int(options.games))
	games += games % 2
	for game in range(games):
		# The seat of side A.
		var seat := game % 2
		var rules := MatchRules.new()
		rules.start(definitions, int(options.seed) + floori(game / 2.0), config, sides[seat].enemy.deck, sides[1 - seat].enemy.deck)
		for step in range(MAX_ACTIONS):
			if rules.state.winner != -1:
				break
			_act(rules, sides[rules.state.active_player if seat == 0 else 1 - rules.state.active_player])
		turns += rules.state.turn
		if rules.state.winner == -1:
			unfinished += 1
		else:
			sides[rules.state.winner if seat == 0 else 1 - rules.state.winner].wins += 1
	print("%d games, %d unfinished, %.1f turns on average" % [games, unfinished, float(turns) / games])
	for i in range(2):
		var side: Dictionary = sides[i]
		var decisions := maxf(1.0, side.decisions)
		print("%s %-15s wins %5.1f%% | ms avg %.1f max %.1f | nodes %.0f depth %.2f | per game: face %.1f trade %.1f removal %.1f burn %.1f units %.1f" % ["AB"[i], options["ab"[i]], 100.0 * side.wins / games, side.time / decisions / 1000.0, side.slowest / 1000.0, side.nodes / decisions, side.depth / decisions, float(side.face) / games, float(side.trade) / games, float(side.removal) / games, float(side.burn) / games, float(side.unit) / games])
	quit()


func _act(rules: MatchRules, side: Dictionary) -> void:
	var player := rules.state.active_player
	var legal := rules.get_legal_actions()
	var start := Time.get_ticks_usec()
	var action: Dictionary = side.enemy.choose_action(rules.get_observation(player), legal)
	var elapsed := Time.get_ticks_usec() - start
	side.decisions += 1
	side.time += elapsed
	side.slowest = maxi(side.slowest, elapsed)
	side.nodes += side.enemy.visited
	side.depth += side.enemy.completed_depth
	if action.type == "attack":
		side["face" if action.target == -1 else "trade"] += 1
	elif action.type == "play":
		var card: Dictionary = rules.state.cards[action.card]
		if card.type == "unit":
			side.unit += 1
		elif card.type == "spell" and action.target != -1 and rules.state.cards[action.target].owner != player:
			side.removal += 1
		elif card.type == "spell" and action.target == -1 and card.has("damage"):
			side.burn += 1
	if rules.apply_action(player, action).is_empty():
		push_error("Illegal action: %s" % action)
		rules.apply_action(player, {"type": "end"})


func _folder(value: String) -> String:
	return value.trim_suffix("/") + "/" if value.contains("/") else "res://data/enemies/%s/" % value


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
