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
	_run.call_deferred()

func _run() -> void:
	for card_name in ["resource", "soldier", "guardian", "bolt"]:
		definitions[card_name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/%s.json" % card_name))
	check(test_views(), "projection tests complete")
	check(await test_session(), "session tests complete")
	print("MATCH SESSION: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)

func test_views() -> bool:
	var rules := MatchRules.new()
	rules.start(definitions, 42, MatchConfig.new(), {"resource": 8}, {"bolt": 6})
	for card in rules.state.cards.values():
		check(card.name == ("resource" if card.owner == 0 else "bolt"), "both supplied decks are used independently")
	check(rules.state.players[0].deck.size() == 3 - int(rules.state.active_player == 0) and rules.state.players[1].deck.size() == 1 - int(rules.state.active_player == 1), "asymmetric decks draw correctly for either starter")
	rules.start(definitions, 42)
	for player in range(2):
		for zone in ["board", "resources", "discard"]:
			var id: int = rules.state.players[player].deck.pop_back()
			rules.state.players[player][zone].append(id)
	var projections := [MatchProtocol.new(), MatchProtocol.new()]
	for player in range(2):
		var projection: MatchProtocol = projections[player]
		var view := projection.build_view(rules, player, 7)
		check(MatchProtocol.is_valid_view(view), "each perspective produces a valid snapshot")
		check(view.opening_rolls == rules.state.opening_rolls, "both perspectives expose the same public dice results")
		check(view == projection.build_view(rules, player, 7), "tokens stay stable within a perspective")
		check(view.players[player].hand.size() == rules.state.players[player].hand.size(), "own hand is visible")
		check(view.players[1 - player].hand.is_empty(), "opponent hand contains no tokens")
		for seat in range(2):
			check(not view.players[seat].has("deck") and view.players[seat].deck_count == rules.state.players[seat].deck.size(), "decks expose counts only")
			check(view.players[seat].hand_count == rules.state.players[seat].hand.size(), "opponent hand count is public")
			for zone in ["board", "resources", "discard"]:
				check(view.players[seat][zone].size() == rules.state.players[seat][zone].size(), "all public zones are visible")
		for token in view.cards:
			var card: Dictionary = view.cards[token]
			var id: int = projection._internal_ids[token]
			check(token >= MatchProtocol.FIRST_TOKEN and card.id == token and token != id, "visible IDs are opaque tokens")
			check(card.name == rules.state.cards[id].name, "visible card data matches the authority")
			check(not card.has("copies") and not card.has("front_image"), "snapshots contain only presentation fields")
		for id in rules.state.players[0].deck + rules.state.players[1].deck + rules.state.players[1 - player].hand:
			check(not projection._tokens.has(id), "hidden cards never receive observer tokens")
		check(not view.has("seed") and not view.has("rng"), "snapshots contain no random state")
		var original := rules.state.copy()
		view.players[player].life = 1
		check(rules.state.players[player].life == original.players[player].life, "view mutation cannot change authority")
		view = projection.build_view(rules, player, 7)
		var encoded := MatchProtocol.encode_view(view)
		check(not encoded.is_empty() and MatchProtocol.decode_view(encoded) == view, "snapshot round trip preserves tokens and values")
		for action in view.actions:
			check(rules.get_legal_actions().has(projection.internal_action(action)), "every projected action translates to a legal rule action")
		var malformed := view.duplicate(true)
		malformed.opening_rolls = [0, 7]
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject out-of-range dice")
		malformed = view.duplicate(true)
		malformed.opening_rolls = [4, 4]
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject unresolved opening ties")
		malformed = view.duplicate(true)
		malformed.players[1 - player].hand = [view.cards.keys()[0]]
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject hidden hand identities")
		malformed = view.duplicate(true)
		malformed.players[0].deck = [0, 1]
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject hidden deck order")
		malformed = view.duplicate(true)
		malformed.cards[view.cards.keys()[0]].id = 0
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject internal card IDs")
		malformed = view.duplicate(true)
		malformed.cards[view.cards.keys()[0]].cost = "invalid"
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject malformed card fields")
		malformed = view.duplicate(true)
		malformed.cards[view.cards.keys()[0]].effect_text = "x".repeat(MatchProtocol.MAX_MESSAGE_BYTES)
		check(MatchProtocol.encode_view(malformed).is_empty(), "reject oversized outgoing snapshots")
		check(MatchProtocol.decode_view(var_to_bytes(malformed)).is_empty(), "reject oversized incoming snapshots")
	check(MatchProtocol.decode_view(var_to_bytes({"version": 999})).is_empty(), "reject incomplete snapshots")
	var shared_id: int = rules.state.players[0].board[0]
	check(projections[0]._tokens[shared_id] != projections[1]._tokens[shared_id], "perspectives have independent token assignments")
	return true

func test_session() -> bool:
	var session := MatchSession.new()
	session.create_rules = MatchRules.new
	root.add_child(session)
	session.computer_delay = 0.02
	var config := MatchConfig.new()
	var enemy := EnemyAI.new("res://data/enemies/normal/deck.csv", "res://data/enemies/normal/behavior.ini", MatchRules.new)
	var rejections: Array = []
	session.action_rejected.connect(func(reason: String) -> void: rejections.append(reason))
	for folder in ["easy", "normal", "hard"]:
		enemy = EnemyAI.new("res://data/enemies/%s/deck.csv" % folder, "res://data/enemies/%s/behavior.ini" % folder, MatchRules.new)
		session.start_offline(definitions, 3, config, {}, enemy)
		check(session.view.opening and not session.input_enabled and session.available_actions.is_empty() and session._ai_timer.is_stopped(), "opening dice block moves and AI decisions")
		check(not session.submit_action({"type": "end"}) and session.revision == 0, "a turn cannot end during the dice scene")
		session._process(MatchSession.OPENING_DURATION)
		check(not session.view.opening and session.input_enabled, "the dice scene completes before gameplay starts")
		check(session._opponent == enemy, "session uses the configured enemy instance")
		var before := var_to_str(session._turn_manager.rules.state.players)
		check(not session.submit_action({"type": "play", "card": 0, "target": -1}), "internal IDs cannot be submitted by the board")
		check(session.revision == 1 and before == var_to_str(session._turn_manager.rules.state.players), "rejection leaves the match unchanged")
		for action in session.view.actions:
			if action.type == "play":
				check(session.submit_action(action), "local opaque action resolves through the authority")
				check(session.revision == 2, "accepted action advances the revision once")
				check(not session.submit_action(action), "reusing an action after its card moved cannot apply twice")
				break
		check(session.submit_action({"type": "end"}), "human can hand the turn to AI")
		check(session.view.actions.is_empty(), "no human actions during AI turn")
		check(not session._ai_timer.is_stopped(), "AI is scheduled from the active turn")
		var revision := session.revision
		session._schedule_ai()
		paused = true
		await create_timer(0.06).timeout
		check(session.revision == revision, "offline pause freezes AI delay")
		paused = false
		for attempt in range(100):
			if session.view.active_player == session.local_player:
				break
			await create_timer(0.02).timeout
		check(session.view.active_player == session.local_player and session._ai_timer.is_stopped(), "AI completes its turn with one timer")
		check(session.view.turn == 3, "AI did not run duplicate turns")
		check(session.submit_action({"type": "end"}), "another AI delay can start")
		session.surrender()
		revision = session.revision
		await create_timer(0.06).timeout
		check(session.view.winner == 1 and session.revision == revision and session._ai_timer.is_stopped(), "surrender cancels pending AI work")
	check(not rejections.is_empty(), "invalid actions emit rejection signals")
	session.start_offline(definitions, 3, config, {}, enemy)
	var initial := var_to_str(session._turn_manager.rules.state.players)
	session._process(MatchSession.OPENING_DURATION)
	session.submit_action({"type": "end"})
	session.start_offline(definitions, 3, config, {}, enemy)
	await create_timer(0.06).timeout
	check(initial == var_to_str(session._turn_manager.rules.state.players) and session.revision == 0, "restart cancels old waits and preserves seeded rules")
	session._process(MatchSession.OPENING_DURATION)
	session.submit_action({"type": "end"})
	session.close()
	await create_timer(0.06).timeout
	check(session.view.is_empty() and session._turn_manager == null and session._ai_timer == null, "leaving releases authority and pending AI work")
	session.start_offline(definitions, 3, config, {"resource": 8}, enemy, 1)
	check(session.local_player == 1 and session.view.players[1].hand_count == 5, "local player may occupy the second seat")
	check(session._ai_timer.is_stopped(), "the opening AI turn waits for the dice scene")
	session._process(MatchSession.OPENING_DURATION)
	check(not session._ai_timer.is_stopped(), "AI starts automatically when the other seat takes the first turn")
	for attempt in range(100):
		if session.view.active_player == 1:
			break
		await create_timer(0.02).timeout
	check(session.view.active_player == 1 and session.view.players[1].hand_count == 6 and not session.view.actions.is_empty(), "second seat receives input after the opening AI turn")
	for card in session._turn_manager.rules.state.cards.values():
		if card.owner == 1:
			check(card.name == "resource", "custom human deck follows the local seat")
	var configured := EnemyAI.new("res://data/enemies/normal/deck.csv", "res://data/enemies/normal/behavior.ini", MatchRules.new)
	configured.deck = {"bolt": 7}
	for player in range(2):
		check(session.start_offline(definitions, 3, config, {"resource": 8}, configured, player), "valid enemy configuration starts from either seat")
		var counts := [0, 0]
		for card in session._turn_manager.rules.state.cards.values():
			counts[card.owner] += 1
			check(card.name == ("resource" if card.owner == player else "bolt"), "configured enemy and human decks follow their respective seats")
		check(counts[player] == 8 and counts[1 - player] == 7, "neither deck silently falls back to the catalog defaults")
	configured.deck = {"unavailable": 8}
	check(not session.start_offline(definitions, 3, config, {}, configured), "session rejects an enemy deck outside the catalog")
	check(session.view.is_empty() and session._turn_manager == null and rejections.back().contains("unknown card ID"), "invalid enemy leaves offline authority inactive and emits its configuration error")
	configured.deck = {"bolt": 5}
	check(not session.start_offline(definitions, 3, config, {}, configured) and rejections.back().contains("at least 6"), "session rejects an enemy deck too small for the opening")
	session.start_offline(definitions, 1, config, {}, enemy)
	check(session.view.active_player == 1 and session._ai_timer.is_stopped(), "AI may win the opening roll but waits for its reveal")
	session._process(MatchSession.OPENING_DURATION)
	check(not session._ai_timer.is_stopped(), "AI begins after winning the opening roll")
	session.close()
	session.queue_free()
	await process_frame
	return true
