extends Control

@export var computer_delay: float = 0.6
@export var config: MatchConfig
@export var ai_profile: AIProfile
@export var match_seed: int = 1

var turn_manager: TurnManager
var opponent: OpponentAI
var selected: int = -1
var generation: int = 0
var views: Dictionary = {}
var zones: Array = []

@onready var card_manager: CardManager = $CardManager

func _ready() -> void:
	turn_manager = TurnManager.new()
	add_child(turn_manager)
	turn_manager.action_resolved.connect(_on_action_resolved)
	zones = [[$PlayerDeck, $PlayerHand, $PlayerBoard, $PlayerResources, $PlayerDiscard], [$ComputerDeck, $ComputerHand, $ComputerBoard, $ComputerResources, $ComputerDiscard]]
	$Difficulty.add_item("Facile")
	$Difficulty.add_item("Normale")
	$Difficulty.add_item("Difficile")
	$Difficulty.select(1)
	_on_new_game_pressed()

func _on_new_game_pressed() -> void:
	generation += 1
	selected = -1
	views.clear()
	for side in zones:
		for container in side:
			container.clear_cards()
	var definitions := {}
	for name in card_manager.card_factory.preloaded_cards:
		definitions[name] = card_manager.card_factory.preloaded_cards[name].info
	turn_manager.rules.start(definitions, match_seed, config)
	opponent = [EasyAI.new(), NormalAI.new(), HardAI.new()][$Difficulty.selected]
	if ai_profile != null:
		opponent.profile = ai_profile
	opponent.rng.seed = match_seed + 1
	for id in turn_manager.rules.state.cards:
		var data: Dictionary = turn_manager.rules.state.cards[id]
		var card: Card = card_manager.card_factory.create_card(data.name, zones[data.owner][0])
		card.set_meta("id", id)
		views[id] = card
	_render()

func _on_action_resolved(_events: Array) -> void:
	selected = -1
	_render.call_deferred()

func _render() -> void:
	var state := turn_manager.rules.state
	zones[0][1].allow_card_movement = state.active_player == 0 and state.winner == -1
	var zone_names := ["deck", "hand", "board", "resources", "discard"]
	for player in range(2):
		for i in range(zone_names.size()):
			var container: CardContainer = zones[player][i]
			for id in state.players[player][zone_names[i]]:
				var card: Card = views[id]
				if card.card_container != container:
					card.card_container.remove_card(card)
					container.add_card(card)
				card.set_meta("player", player)
				card.set_meta("zone", zone_names[i])
			container.update_card_ui()
	for id in views:
		var card: Card = views[id]
		var data: Dictionary = state.cards[id]
		var zone: String = card.get_meta("zone")
		card.show_front = zone != "deck" and (zone != "hand" or data.owner == 0)
		card.can_be_interacted_with = state.active_player == 0 and state.winner == -1 and (zone == "board" or (zone == "hand" and data.owner == 0))
		var stats: Label = card.get_node("Stats")
		stats.visible = card.show_front
		stats.text = "%s\nCosto %d" % [data.title, data.cost]
		if data.type == "unit":
			stats.text += "\n%d/%d%s" % [data.attack, data.health, " ✓" if data.ready else ""]
		card.modulate = Color(1, 0.85, 0.4) if id == selected else Color.WHITE
	for player in range(2):
		var prefix := "Player" if player == 0 else "Computer"
		var data: Dictionary = state.players[player]
		get_node(prefix + "Info").text = "%s: %d vita | Energia %d/%d | Mazzo %d | Mano %d" % ["Tu" if player == 0 else "Computer", data.life, data.energy, data.max_energy, data.deck.size(), data.hand.size()]
	$Status.text = "Turno %d — %s — %s" % [state.turn, "Tu" if state.active_player == 0 else "Computer", {"main": "Principale", "combat": "Combattimento"}.get(state.phase, state.phase)]
	if state.winner != -1:
		$Status.text = "Hai vinto!" if state.winner == 0 else "Ha vinto il computer"
	var human: bool = state.active_player == 0 and state.winner == -1
	$AdvanceButton.disabled = not human
	$EndTurnButton.disabled = not human
	_update_selection_controls()
	$Difficulty.disabled = state.winner == -1 and state.turn > 1

func select_card(card: Card) -> void:
	var id: int = card.get_meta("id")
	var state := turn_manager.rules.state
	if state.active_player != 0 or state.winner != -1:
		return
	if state.cards[id].owner == 1:
		_submit_selected(id)
	else:
		selected = id
		$Hint.text = "Selezionata: %s. Gioca sul tuo campo o scegli un bersaglio nemico." % state.cards[id].title
		for key in views:
			views[key].modulate = Color(1, 0.85, 0.4) if key == id else Color.WHITE
		_update_selection_controls()

func _update_selection_controls() -> void:
	$PlayButton.disabled = true
	$EnemyButton.disabled = true
	var rules := turn_manager.rules
	if selected == -1 or rules.state.active_player != 0:
		return
	var legal := rules.get_legal_actions()
	var play := {"type": "play", "card": selected, "target": -1}
	var attack := {"type": "attack", "card": selected, "target": -1}
	$PlayButton.disabled = not legal.has(play)
	$EnemyButton.disabled = not (legal.has(attack) or (rules.state.cards[selected].type == "spell" and legal.has(play)))

func _selected_action(target: int) -> Dictionary:
	var state := turn_manager.rules.state
	return {"type": "attack" if state.phase == "combat" else "play", "card": selected, "target": target}

func _submit_selected(target: int) -> void:
	if selected != -1:
		_perform(_selected_action(target))

func _perform(action: Dictionary) -> void:
	if turn_manager.submit(0, action):
		$Hint.text = "Azione eseguita"
		if turn_manager.rules.state.active_player == 1:
			_run_computer(generation)
	else:
		$Hint.text = "Azione non consentita: controlla fase, energia e bersaglio."

func _run_computer(token: int) -> void:
	while token == generation and turn_manager.rules.state.active_player == 1 and turn_manager.rules.state.winner == -1:
		await get_tree().create_timer(computer_delay).timeout
		if token != generation:
			return
		var rules := turn_manager.rules
		var action := opponent.choose_action(rules.get_observation(1), rules.get_legal_actions())
		turn_manager.submit(1, action)

func can_drop(card: Card, container: CardContainer) -> bool:
	if turn_manager.rules.state.active_player != 0 or card.get_meta("player") != 0:
		return false
	var action := _drop_action(card, container)
	return turn_manager.rules.get_legal_actions().has(action)

func _drop_action(card: Card, container: CardContainer) -> Dictionary:
	var data: Dictionary = turn_manager.rules.state.cards[card.get_meta("id")]
	var target := -1
	if container == $ComputerBoard:
		for id in turn_manager.rules.state.players[1].board:
			if views[id].get_global_rect().has_point(get_global_mouse_position()):
				target = id
	elif not ((container == $PlayerBoard and data.type == "unit") or (container == $PlayerResources and data.type == "resource")):
		return {}
	return {"type": "attack" if turn_manager.rules.state.phase == "combat" else "play", "card": data.id, "target": target}

func drop_card(card: Card, container: CardContainer) -> bool:
	var action := _drop_action(card, container)
	if not can_drop(card, container):
		return false
	_perform(action)
	return true

func _on_play_pressed() -> void:
	_submit_selected(-1)

func _on_advance_pressed() -> void:
	_perform({"type": "advance"})

func _on_end_turn_pressed() -> void:
	_perform({"type": "end"})

func _on_enemy_pressed() -> void:
	_submit_selected(-1)
