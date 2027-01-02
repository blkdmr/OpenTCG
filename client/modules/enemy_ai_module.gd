@abstract
class_name EnemyAIModule
extends GameModule
## Entry script of the "enemy_ai" slot.


## Returns {"enemies": Array of Opponent, "errors": Array of String} from the folders in
## `directory`. Simulate with engines from `create_rules`, so the AI follows the
## installed rules.
@abstract func discover(definitions: Dictionary, starting_hand: int, directory: String, create_rules: Callable) -> Dictionary
