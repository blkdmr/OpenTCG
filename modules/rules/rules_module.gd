extends RulesModule

const MatchRules = preload("match_rules.gd")
const CardEffects = preload("card_effects.gd")


func create_rules() -> RulesEngine:
	return MatchRules.new()


func card_errors(definitions: Dictionary) -> Dictionary:
	return CardEffects.errors(definitions)
