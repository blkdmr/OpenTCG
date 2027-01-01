@abstract
class_name RulesEngine
extends RefCounted
## Decides what is legal and what it does. Keeps MatchState's shape: the board and the
## network protocol read its two players, zones, card types and phases.

var state: MatchState


## Shuffles both decks with the seed, rolls the dice and deals the opening hands.
## An empty deck stands for the copies listed in the card definitions.
@abstract func start(card_definitions: Dictionary, match_seed: int, config: MatchConfig = null, player_deck: Dictionary = {}, opponent_deck: Dictionary = {}) -> void


## Returns only actions legal for the active player in the current phase.
@abstract func get_legal_actions() -> Array


## Returns the resulting events, or none when the action is refused and nothing changed.
## Must also work when only `state` was assigned, which is how the AI simulates.
@abstract func apply_action(player_id: int, action: Dictionary) -> Array


## Copies the state for one player, without hidden hands or deck order.
@abstract func get_observation(player_id: int) -> MatchState
