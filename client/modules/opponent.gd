@abstract
class_name Opponent
extends RefCounted
## One computer player that the menu can offer.

var display_name: String = ""
var description: String = ""
## Card IDs mapped to copies.
var deck: Dictionary = {}


## Returns why this opponent cannot play, or an empty string.
@abstract func validation_error(definitions: Dictionary, starting_hand: int) -> String


## Returns one of `legal_actions`. The observation hides the player's hand and both decks.
@abstract func choose_action(observation: MatchState, legal_actions: Array) -> Dictionary
