extends RefCounted
## Reads and checks a behavior.ini file. enemy_ai.gd gives the values their meaning.

const STYLES: Array[String] = ["unit_combat", "spell_removal", "direct_damage", "board_development"]
const DEFAULT_IMPACT: float = 1.0
const DEFAULT_WEIGHTS: Dictionary = {
	"own_life": 5.0,
	"enemy_life": 5.0,
	"own_units": 2.0,
	"enemy_units": 2.0,
	"hand": 1.0,
	"max_energy": 3.0,
	"energy": 0.5,
}
## Lowest and highest value accepted in each section that holds preferences.
const RANGES: Dictionary = {
	"style": [0, 100],
	"weights": [0, 100],
	"keywords": [-20, 20],
	"cards": [-20, 20],
	"targets": [0, 20],
}
const IMPACT_RANGE: Array = [0, 10]
const CONDITIONS: Array[String] = ["own_life_below", "enemy_life_below", "turn_from", "energy_from"]
const PHASE_PREFIX: String = "phase."

var error: String = ""
var display_name: String = ""
var description: String = ""
var depth: int = 0
var node_budget: int = 0
## Values used when no phase applies: "style", "impact", "weights", "keywords", "cards"
## and "targets".
var base: Dictionary = {"style": {}, "impact": DEFAULT_IMPACT, "weights": DEFAULT_WEIGHTS.duplicate(), "keywords": {}, "cards": {}, "targets": {}}
## In file order: {"conditions": Dictionary, "settings": Dictionary shaped like `base`}.
var phases: Array = []

var _path: String


func _init(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		error = path + ": could not read INI configuration."
		return
	error = _read(file)


## Returns the values of the first phase whose conditions all hold, or `base`.
func settings_for(state: MatchState, player: int) -> Dictionary:
	for phase in phases:
		var conditions: Dictionary = phase.conditions
		if conditions.has("own_life_below") and state.players[player].life >= conditions.own_life_below:
			continue
		if conditions.has("enemy_life_below") and state.players[1 - player].life >= conditions.enemy_life_below:
			continue
		if conditions.has("turn_from") and state.turn < conditions.turn_from:
			continue
		if conditions.has("energy_from") and state.players[player].max_energy < conditions.energy_from:
			continue
		return phase.settings
	return base


## Returns an error when the file names a card or keyword that the game does not have.
func reference_error(definitions: Dictionary) -> String:
	var keywords := {}
	for card_id in definitions:
		for keyword in definitions[card_id].get("keywords", []):
			keywords[keyword] = true
	for settings in [base] + phases.map(func(phase: Dictionary) -> Dictionary: return phase.settings):
		for section in ["cards", "targets"]:
			for card_id in settings[section]:
				if not definitions.has(card_id):
					return "%s: %s names an unknown card ID '%s'." % [_path, section, card_id]
		for keyword in settings.keywords:
			if not keywords.has(keyword):
				return "%s: keywords names '%s', which no card has." % [_path, keyword]
	return ""


func _read(file: ConfigFile) -> String:
	for key in ["name", "description"]:
		var value: Variant = _value(file, "enemy", key)
		if not value is String or value.strip_edges().is_empty():
			return _path + ": [enemy] %s must be a nonempty string." % key
	display_name = file.get_value("enemy", "name")
	description = file.get_value("enemy", "description")
	for key in ["depth", "node_budget"]:
		var value: Variant = _value(file, "search", key)
		if not value is int or value <= 0:
			return _path + ": [search] %s must be a positive integer." % key
	depth = file.get_value("search", "depth")
	node_budget = file.get_value("search", "node_budget")
	for key in STYLES:
		if _value(file, "style", key) == null:
			return _path + ": [style] %s must be an integer from 0 to 100." % key
	# Phases start from the complete base values, so they are read afterwards.
	var phase_sections: Array = []
	for section in file.get_sections():
		if section.begins_with(PHASE_PREFIX):
			phase_sections.append(section)
		elif RANGES.has(section):
			for key in file.get_section_keys(section):
				var problem := _set_value(base, section, key, file.get_value(section, key))
				if problem != "":
					return _path + ": [%s] %s" % [section, problem]
		elif section not in ["enemy", "search"]:
			return _path + ": unknown section [%s]." % section
	for section in ["enemy", "search"]:
		for key in file.get_section_keys(section):
			if key not in ["name", "description", "depth", "node_budget"]:
				return _path + ": [%s] has an unknown field '%s'." % [section, key]
	for section in phase_sections:
		var problem := _read_phase(file, section)
		if problem != "":
			return _path + ": [%s] %s" % [section, problem]
	return ""


func _read_phase(file: ConfigFile, section: String) -> String:
	var conditions := {}
	var settings := base.duplicate(true)
	for key in file.get_section_keys(section):
		var value: Variant = file.get_value(section, key)
		if CONDITIONS.has(key):
			if not value is int or value <= 0:
				return "%s must be a positive integer." % key
			conditions[key] = value
			continue
		var parts := key.split("/")
		if parts.size() != 2 or not RANGES.has(parts[0]):
			return "has an unknown field '%s'." % key
		var problem := _set_value(settings, parts[0], parts[1], value)
		if problem != "":
			return parts[0] + "/" + problem
	if conditions.is_empty():
		return "needs at least one condition: %s." % ", ".join(CONDITIONS)
	phases.append({"conditions": conditions, "settings": settings})
	return ""


func _set_value(settings: Dictionary, section: String, key: String, value: Variant) -> String:
	if section == "style" and key == "impact":
		if not _in_range(value, IMPACT_RANGE):
			return "impact must be a number from %d to %d." % IMPACT_RANGE
		settings.impact = float(value)
		return ""
	if (section == "style" and not STYLES.has(key)) or (section == "weights" and not DEFAULT_WEIGHTS.has(key)):
		return "%s is not a known field." % key
	if not _in_range(value, RANGES[section]) or (section == "style" and not value is int):
		return "%s must be %s from %d to %d." % ([key, "an integer" if section == "style" else "a number"] + RANGES[section])
	settings[section][key] = value if section == "style" else float(value)
	return ""


static func _in_range(value: Variant, limits: Array) -> bool:
	return (value is int or value is float) and value >= limits[0] and value <= limits[1]


static func _value(file: ConfigFile, section: String, key: String) -> Variant:
	return file.get_value(section, key) if file.has_section_key(section, key) else null
