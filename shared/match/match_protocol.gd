class_name MatchProtocol
extends RefCounted

const VERSION: int = 4
## Limit for a message to a client, which may carry a whole view.
const MAX_MESSAGE_BYTES: int = 256 * 1024
## Limit for a message to the server.
const MAX_REQUEST_BYTES: int = 64 * 1024
const MAX_DECK_CARDS: int = 200
const MAX_TOKEN_LENGTH: int = 8192
## Match ID of the messages exchanged before a match.
const LOBBY: String = "lobby"
const CODE_ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const CODE_LENGTH: int = 8
const MAX_KEYWORDS: int = 32
const FIRST_TOKEN: int = 0x40000000

var _tokens: Dictionary = {}
var _internal_ids: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

## Describes the rule configuration used by snapshots and lobby compatibility checks.
static func configuration(config: MatchConfig) -> Dictionary:
	return {"life": config.starting_life, "opening": config.starting_hand, "hand": config.hand_limit, "board": config.board_limit, "energy": config.energy_limit}

## Fingerprints the public catalog, configuration and rules version, never either
## player's chosen deck.
static func content_fingerprint(definitions: Dictionary, config: MatchConfig, rules_id: String) -> String:
	return JSON.stringify({"rules": rules_id, "cards": definitions, "settings": configuration(config)}, "", true).sha256_text()

## Projects one perspective without deck identities, hidden hands, or internal IDs.
## Use one projection instance per observer for the lifetime of a match.
func build_view(rules: RulesEngine, player_id: int, revision: int) -> Dictionary:
	var state := rules.state
	var result := {"version": VERSION, "revision": revision, "local_player": player_id, "settings": state.settings.duplicate(), "active_player": state.active_player, "phase": state.phase, "turn": state.turn, "winner": state.winner, "opening": state.opening, "opening_rolls": state.opening_rolls.duplicate(), "players": [], "cards": {}, "actions": []}
	for player in range(2):
		var data: Dictionary = state.players[player]
		var visible := {"life": data.life, "energy": data.energy, "max_energy": data.max_energy, "deck_count": data.deck.size(), "hand_count": data.hand.size(), "hand": [], "board": [], "resources": [], "discard": []}
		for zone in ["hand", "board", "resources", "discard"]:
			if zone == "hand" and player != player_id:
				continue
			for id in data[zone]:
				if not _tokens.has(id):
					var token := _rng.randi_range(FIRST_TOKEN, 0x7fffffff)
					while _internal_ids.has(token):
						token = _rng.randi_range(FIRST_TOKEN, 0x7fffffff)
					_tokens[id] = token
					_internal_ids[token] = id
				var token: int = _tokens[id]
				var card := {"id": token}
				for field in ["name", "title", "type", "cost", "owner", "ready", "attack", "health", "max_health", "keywords", "damage", "effect_text", "flavour_text"]:
					if state.cards[id].has(field):
						var value = state.cards[id][field]
						card[field] = value.duplicate() if value is Array else value
				result.cards[token] = card
				visible[zone].append(token)
		result.players.append(visible)
	if state.active_player == player_id:
		for action in rules.get_legal_actions():
			var visible: Dictionary = action.duplicate()
			for field in ["card", "target"]:
				if visible.has(field) and visible[field] != -1:
					visible[field] = _tokens[visible[field]]
			result.actions.append(visible)
	return result

## Converts a previously validated visible action back to rule IDs on the authority.
func internal_action(action: Dictionary) -> Dictionary:
	var result := action.duplicate()
	for field in ["card", "target"]:
		if result.has(field) and result[field] != -1:
			result[field] = _internal_ids[result[field]]
	return result

## Serializes the same plain snapshot used in memory, enforcing the application limit.
static func encode_view(view: Dictionary) -> PackedByteArray:
	if not is_valid_view(view):
		return PackedByteArray()
	var data := var_to_bytes(view)
	return data if data.size() <= MAX_MESSAGE_BYTES else PackedByteArray()

## Decodes plain values only; object deserialization is never enabled.
static func decode_view(data: PackedByteArray) -> Dictionary:
	if data.is_empty() or data.size() > MAX_MESSAGE_BYTES:
		return {}
	var view = bytes_to_var(data)
	return view if is_valid_view(view) else {}

## Encodes a bounded application envelope, independent of the chosen service.
static func encode_message(type: String, match_id: String, request_id: int, revision: int, payload: Dictionary) -> PackedByteArray:
	var message := {"version": VERSION, "type": type, "match_id": match_id, "request_id": request_id, "revision": revision, "payload": payload}
	if not is_valid_message(message):
		return PackedByteArray()
	var data := var_to_bytes(message)
	return data if data.size() <= MAX_MESSAGE_BYTES else PackedByteArray()

## Validates the envelope before any lobby or authoritative rules are invoked.
static func decode_message(data: PackedByteArray) -> Dictionary:
	if data.size() < 8 or data.size() > MAX_MESSAGE_BYTES or data.decode_u32(0) != TYPE_DICTIONARY:
		return {}
	var message = bytes_to_var(data)
	return message if is_valid_message(message) else {}

static func is_valid_code(code: Variant) -> bool:
	if not code is String or code.length() != CODE_LENGTH:
		return false
	for letter in code:
		if not CODE_ALPHABET.contains(letter):
			return false
	return true

## Rejects nonpositive, noninteger or excessive quantities before shared deck validation.
static func is_valid_deck(cards: Variant) -> bool:
	if not cards is Dictionary:
		return false
	var total := 0
	for card_name in cards:
		if not card_name is String or card_name.is_empty() or not cards[card_name] is int or cards[card_name] <= 0 or cards[card_name] > MAX_DECK_CARDS:
			return false
		total += cards[card_name]
	return total <= MAX_DECK_CARDS

static func is_valid_message(message: Variant) -> bool:
	if not message is Dictionary or message.size() != 6 or not message.get("version") is int or message.version != VERSION:
		return false
	if not message.get("match_id") is String or message.match_id.is_empty() or message.match_id.length() > 64:
		return false
	for field in ["version", "request_id", "revision"]:
		if not message.get(field) is int or message[field] < 0:
			return false
	if not message.get("payload") is Dictionary:
		return false
	if not message.get("type") is String:
		return false
	var payload: Dictionary = message.payload
	match message.get("type"):
		"hello":
			return payload.size() == 2 and payload.get("fingerprint") is String and payload.fingerprint.length() == 64 and payload.get("token") is String and payload.token.length() <= MAX_TOKEN_LENGTH
		"welcome":
			return payload.size() == 1 and payload.get("username") is String
		"queue", "create_room":
			return payload.size() == 1 and is_valid_deck(payload.get("cards"))
		"join_room":
			return payload.size() == 2 and is_valid_deck(payload.get("cards")) and is_valid_code(payload.get("code"))
		"waiting":
			return payload.size() == 1 and payload.get("code") is String and (payload.code == "" or is_valid_code(payload.code))
		"error", "cancelled":
			return payload.size() == 1 and payload.get("reason") is String
		"start":
			return payload.size() == 1 and ((payload.get("ack") is bool and payload.ack) or is_valid_view(payload.get("view")))
		"update", "finished":
			return payload.size() == 1 and is_valid_view(payload.get("view"))
		"reject":
			return payload.size() == 2 and payload.get("reason") is String and is_valid_view(payload.get("view"))
		"action":
			if payload.size() != 1 or not payload.get("action") is Dictionary:
				return false
			var action: Dictionary = payload.action
			if not action.get("type") is String:
				return false
			if action.get("type") in ["advance", "end"]:
				return action.size() == 1
			return action.size() == 3 and action.get("type") in ["play", "attack"] and action.get("card") is int and action.card >= FIRST_TOKEN and action.get("target") is int and (action.target == -1 or action.target >= FIRST_TOKEN)
		"surrender", "resync_request":
			return payload.is_empty()
	return false

## Rejects malformed snapshots before presentation can access their fields.
static func is_valid_view(view: Variant) -> bool:
	if not view is Dictionary or view.size() != 13:
		return false
	for field in ["version", "revision", "local_player", "active_player", "turn", "winner"]:
		if not view.get(field) is int:
			return false
	if view.version != VERSION or view.revision < 0 or view.turn < 1 or view.local_player not in [0, 1] or view.active_player not in [0, 1] or view.winner not in [-1, 0, 1] or view.get("phase") not in ["main", "combat"]:
		return false
	if not view.get("opening") is bool or not view.get("opening_rolls") is Array or view.opening_rolls.size() != 2:
		return false
	for roll in view.opening_rolls:
		if not roll is int or roll < 1 or roll > 6:
			return false
	if view.opening_rolls[0] == view.opening_rolls[1] or (view.turn == 1 and view.active_player != (0 if view.opening_rolls[0] > view.opening_rolls[1] else 1)):
		return false
	if view.opening and (view.turn != 1 or view.phase != "main" or view.winner != -1):
		return false
	if not view.get("settings") is Dictionary or view.settings.size() != 5:
		return false
	for field in ["life", "opening", "hand", "board", "energy"]:
		if not view.settings.get(field) is int or view.settings[field] < 1:
			return false
	if not view.get("players") is Array or view.players.size() != 2 or not view.get("cards") is Dictionary or not view.get("actions") is Array:
		return false
	var seen := {}
	for player in range(2):
		var data = view.players[player]
		if not data is Dictionary or data.size() != 9:
			return false
		for field in ["life", "energy", "max_energy", "deck_count", "hand_count"]:
			if not data.get(field) is int or (field != "life" and data[field] < 0):
				return false
		for zone in ["hand", "board", "resources", "discard"]:
			if not data.get(zone) is Array:
				return false
			if zone == "hand" and (data.hand.size() != (data.hand_count if player == view.local_player else 0)):
				return false
			for token in data[zone]:
				if not token is int or token < FIRST_TOKEN or token > 0x7fffffff or seen.has(token) or not view.cards.has(token):
					return false
				var card = view.cards[token]
				if not card is Dictionary or not card.get("id") is int or card.id != token or not card.get("owner") is int or card.owner != player or not card.get("name") is String or not card.get("title") is String or card.get("type") not in ["unit", "resource", "spell"] or not card.get("ready") is bool:
					return false
				for field in card:
					if field not in ["id", "owner", "name", "title", "type", "ready", "cost", "attack", "health", "max_health", "keywords", "damage", "effect_text", "flavour_text"]:
						return false
				for field in ["cost", "attack", "health", "max_health", "damage"]:
					var required: bool = field == "cost" or (card.type == "unit" and field in ["attack", "health"])
					if not required and not card.has(field):
						continue
					if not (card.get(field) is int or card.get(field) is float) or not is_finite(float(card[field])):
						return false
				if card.has("keywords"):
					if not card.keywords is Array or card.keywords.size() > MAX_KEYWORDS:
						return false
					for keyword in card.keywords:
						if not keyword is String or keyword.length() > 32:
							return false
				for field in ["effect_text", "flavour_text"]:
					if card.has(field) and not card[field] is String:
						return false
				seen[token] = true
	if seen.size() != view.cards.size() or ((view.opening or view.active_player != view.local_player or view.winner != -1) and not view.actions.is_empty()):
		return false
	for action in view.actions:
		if not action is Dictionary or action.get("type") not in ["play", "attack", "advance", "end"]:
			return false
		if action.type in ["advance", "end"]:
			if action.size() != 1:
				return false
		elif action.size() != 3 or not action.get("card") is int or not action.get("target") is int or not seen.has(action.card) or (action.target != -1 and not seen.has(action.target)):
			return false
	return true
