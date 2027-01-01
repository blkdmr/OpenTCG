extends RefCounted
## The vocabulary of card abilities: reads and checks the "keywords" and "effects" of a
## card definition. match_rules.gd gives them their meaning.

const KEYWORDS: Array[String] = ["haste", "taunt", "evasive", "defender", "barrier", "lifesteal", "lethal", "pierce", "first_strike", "double_attack", "stealth", "ward", "regeneration"]
const TRIGGERS: Array[String] = ["play", "death"]
## Targets picked by the player. Only spells can use them.
const CHOSEN: Array[String] = ["chosen_enemy", "chosen_enemy_unit", "chosen_friendly_unit"]
const PLAYERS: Array[String] = ["enemy_player", "friendly_player"]
const UNITS: Array[String] = ["enemy_units", "friendly_units", "all_units"]
## Fields each effect type accepts besides "type" and "trigger".
const FIELDS: Dictionary = {
	"damage": ["amount", "target"],
	"heal": ["amount", "target"],
	"draw": ["amount"],
	"buff": ["attack", "health", "target"],
	"summon": ["card", "count"],
}


static func has_keyword(card: Dictionary, keyword: String) -> bool:
	return card.get("keywords", []).has(keyword)


## Returns the card's effects for a trigger. A spell with only "damage" is shorthand for
## that much damage to a chosen enemy.
static func effects_of(card: Dictionary, trigger: String) -> Array:
	if card.has("effects"):
		return card.effects.filter(func(effect: Dictionary) -> bool: return effect.get("trigger", "play") == trigger)
	if card.type == "spell" and trigger == "play":
		return [{"type": "damage", "amount": card.get("damage", 0), "target": "chosen_enemy"}]
	return []


## Returns which kind of target the player must pick, or "" when there is nothing to pick.
static func chosen_target(card: Dictionary) -> String:
	for effect in effects_of(card, "play"):
		if CHOSEN.has(effect.get("target", "")):
			return effect.target
	return ""


## Returns the cards that cannot be played as written, mapped to the reason. Cards that
## summon a refused card are refused too.
static func errors(definitions: Dictionary) -> Dictionary:
	var result := {}
	var changed := true
	while changed:
		changed = false
		for card_name in definitions:
			if result.has(card_name):
				continue
			var error := _card_error(definitions[card_name], definitions, result)
			if error != "":
				result[card_name] = error
				changed = true
	return result


static func _card_error(card: Dictionary, definitions: Dictionary, refused: Dictionary) -> String:
	var type: String = str(card.get("type", ""))
	if card.has("keywords"):
		if type != "unit" or not card.keywords is Array:
			return "only units can have keywords, as a list."
		for keyword in card.keywords:
			if not KEYWORDS.has(keyword):
				return "unknown keyword '%s'." % keyword
	if not card.has("effects"):
		return "a spell needs effects or damage." if type == "spell" and not card.has("damage") else ""
	if type not in ["unit", "spell"] or not card.effects is Array:
		return "only units and spells can have effects, as a list."
	if card.has("damage"):
		return "use either damage or effects, not both."
	var chosen := ""
	for effect in card.effects:
		if not effect is Dictionary or not FIELDS.has(effect.get("type")):
			return "every effect needs a type: %s." % ", ".join(FIELDS.keys())
		for field in effect:
			if field not in ["type", "trigger"] and not FIELDS[effect.type].has(field):
				return "%s does not use the field '%s'." % [effect.type, field]
		var trigger = effect.get("trigger", "play")
		if not TRIGGERS.has(trigger) or (type == "spell" and trigger != "play"):
			return "invalid trigger '%s'." % trigger
		for field in ["amount", "count"]:
			if FIELDS[effect.type].has(field) and (field == "amount" or effect.has(field)) and not (_is_whole(effect.get(field)) and effect[field] > 0):
				return "%s needs a positive whole %s." % [effect.type, field]
		if effect.type == "buff" and not (_is_whole(effect.get("attack", 0)) and _is_whole(effect.get("health", 0))):
			return "buff needs whole attack and health changes."
		if effect.type == "summon":
			var summoned = effect.get("card")
			if not definitions.has(summoned) or refused.has(summoned) or definitions[summoned].get("type") != "unit":
				return "cannot summon '%s': not a valid unit." % summoned
		if not FIELDS[effect.type].has("target"):
			continue
		var target = effect.get("target")
		var allowed: Array = UNITS + (CHOSEN if type == "spell" else ["self"] as Array[String])
		if effect.type == "buff":
			allowed.erase("chosen_enemy")
		else:
			allowed += PLAYERS
		if not allowed.has(target):
			return "invalid %s target '%s' for a %s." % [effect.type, target, type]
		if CHOSEN.has(target):
			if chosen != "" and chosen != target:
				return "all chosen targets of a spell must be of the same kind."
			chosen = target
	return ""


static func _is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value == floorf(value))
