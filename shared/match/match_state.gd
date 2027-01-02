class_name MatchState
extends RefCounted

var settings: Dictionary = {}
var players: Array = []
var cards: Dictionary = {}
## Public card definitions, for effects that create cards. Read-only: copies share it.
var catalog: Dictionary = {}
var active_player: int = 0
var phase: String = "main"
var turn: int = 1
var winner: int = -1
var resource_played: bool = false
var opening: bool = false
var opening_rolls: Array = []

## Copies logical data without scene nodes or shared mutable collections.
func copy() -> MatchState:
	var result := MatchState.new()
	result.settings = settings.duplicate()
	result.players = players.duplicate(true)
	result.cards = cards.duplicate(true)
	result.catalog = catalog
	result.active_player = active_player
	result.phase = phase
	result.turn = turn
	result.winner = winner
	result.resource_played = resource_played
	result.opening = opening
	result.opening_rolls = opening_rolls.duplicate()
	return result
