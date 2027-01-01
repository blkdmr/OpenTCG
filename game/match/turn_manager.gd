class_name TurnManager
extends Node

signal phase_changed(phase: String)
signal action_resolved(events: Array)
signal match_finished(winner: int)

var rules: RulesEngine

func _init(engine: RulesEngine) -> void:
	rules = engine

## Ends the match by concession, including during the opponent's turn.
func surrender(player_id: int) -> void:
	if rules.state.winner != -1:
		return
	rules.state.winner = 1 - player_id
	action_resolved.emit([{"type": "finished", "winner": rules.state.winner}])
	match_finished.emit(rules.state.winner)

## Submits human and AI actions through the same validator.
func submit(player_id: int, action: Dictionary) -> bool:
	var events := rules.apply_action(player_id, action)
	if events.is_empty():
		return false
	for event in events:
		if event.type == "phase":
			phase_changed.emit(event.phase)
	action_resolved.emit(events)
	if rules.state.winner != -1:
		match_finished.emit(rules.state.winner)
	return true
