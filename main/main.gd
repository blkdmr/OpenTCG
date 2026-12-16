extends Control

@export_range(1, 10) var starting_hand_size: int = 5
@export_range(0.1, 3.0) var computer_delay: float = 0.6

var player_turn := true

@onready var card_manager: CardManager = $CardManager
@onready var player_hand: TurnHand = $PlayerHand
@onready var computer_hand: TurnHand = $ComputerHand
@onready var deck: Pile = $Deck
@onready var discard: Pile = $Discard
@onready var piles: Array[Pile] = [$Table/Pile1, $Table/Pile2, $Table/Pile3, $Table/Pile4]
@onready var actions: VBoxContainer = $Actions
@onready var status: Label = $Status


func _ready() -> void:
	for i in range(piles.size()):
		actions.get_node("Play%dButton" % (i + 1)).pressed.connect(_on_play_pressed.bind(piles[i]))
	for container in [player_hand, computer_hand, deck]:
		container.cards_node.child_order_changed.connect(_update_controls.call_deferred)
	_on_new_game_pressed()


func _exit_tree() -> void:
	_clear_history()


func _clear_history() -> void:
	for entry in card_manager.history:
		entry.free()
	card_manager.reset_history()


func _on_new_game_pressed() -> void:
	_clear_history()
	for container in [player_hand, computer_hand, deck, discard] + piles:
		container.clear_cards()
	var card_names: Array = card_manager.card_factory.preloaded_cards.keys()
	card_names.shuffle()
	for card_name in card_names:
		card_manager.card_factory.create_card(card_name, deck)
	player_hand.move_cards(deck.get_top_cards(starting_hand_size), -1, false)
	computer_hand.move_cards(deck.get_top_cards(starting_hand_size), -1, false)
	player_turn = true
	status.text = "Tocca a te"
	_update_controls()


func _on_draw_pressed() -> void:
	player_hand.move_cards(deck.get_top_cards(1), -1, false)


func _on_shuffle_pressed() -> void:
	player_hand.shuffle()


func _on_discard_pressed() -> void:
	discard.move_cards(player_hand.get_random_cards(1), -1, false)


func _on_play_pressed(pile: Pile) -> void:
	pile.move_cards(player_hand.get_random_cards(1), -1, false)


func _on_end_turn_pressed() -> void:
	player_turn = false
	status.text = "Il computer sta pensando..."
	_update_controls()
	await get_tree().create_timer(computer_delay).timeout
	computer_hand.move_cards(deck.get_top_cards(1), -1, false)
	await get_tree().create_timer(computer_delay).timeout
	var cards: Array = computer_hand.get_random_cards(1)
	if not cards.is_empty():
		var pile: Pile = piles.pick_random()
		pile.move_cards(cards, -1, false)
		status.text = "Il computer ha giocato su Pila %d" % (piles.find(pile) + 1)
	else:
		status.text = "Il computer non ha carte e passa"
	await get_tree().create_timer(computer_delay).timeout
	player_turn = true
	status.text += ". Tocca a te"
	_update_controls()


func _update_controls() -> void:
	player_hand.allow_card_movement = player_turn
	for button in actions.get_children():
		button.disabled = not player_turn
	$NewGameButton.disabled = not player_turn
	$Actions/DrawButton.disabled = not player_turn or deck.get_card_count() == 0 or player_hand.get_card_count() >= player_hand.max_hand_size
	$Actions/DiscardButton.disabled = not player_turn or player_hand.get_card_count() == 0
	for i in range(piles.size()):
		actions.get_node("Play%dButton" % (i + 1)).disabled = not player_turn or player_hand.get_card_count() == 0
	$DeckLabel.text = "Mazzo (%d)" % deck.get_card_count()
	$PlayerLabel.text = "Tu (%d)" % player_hand.get_card_count()
	$ComputerLabel.text = "Computer (%d)" % computer_hand.get_card_count()
