extends RulesModule

const MatchRules = preload("match_rules.gd")


func create_rules() -> RulesEngine:
	return MatchRules.new()
