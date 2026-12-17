class_name TurnManager
extends Node

signal phase_changed(phase: String)
signal action_resolved(events: Array)
signal match_finished(winner: int)

var rules := MatchRules.new()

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
