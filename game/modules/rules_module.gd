@abstract
class_name RulesModule
extends GameModule
## Entry script of the "rules" slot.


## Returns a new engine. Matches and AI simulations each ask for their own.
@abstract func create_rules() -> RulesEngine


## Returns the cards these rules cannot play, mapped to the reason. The game reports them
## and leaves them out. Override it when the rules read card fields that can be wrong.
func card_errors(_definitions: Dictionary) -> Dictionary:
	return {}
