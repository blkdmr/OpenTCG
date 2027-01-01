@abstract
class_name RulesModule
extends GameModule
## Entry script of the "rules" slot.


## Returns a new engine. Matches and AI simulations each ask for their own.
@abstract func create_rules() -> RulesEngine
