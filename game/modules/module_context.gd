class_name ModuleContext
extends RefCounted
## What a module may do with the running game. Modules use this instead of board nodes.

## The local decks. Change them with replace_decks() so the game stays in step.
## Null when the decks module is not available.
var deck_library: DeckStore

var _board: Node
var _screen: Control


func _init(board: Node, library: DeckStore) -> void:
	_board = board
	deck_library = library


## Adds a button to the column in the top-right corner of the main menu.
func add_menu_button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 56)
	button.pressed.connect(pressed)
	var container: Control = _board.get_node("%ModuleButtons")
	container.add_child(button)
	container.show()
	return button


## Replaces the main menu with a full-window screen. The module keeps ownership: closing
## only removes it from the tree, so it can be reused and pending requests stay valid.
func open_screen(screen: Control) -> void:
	_board._show_menu()
	_board.get_node("%MainMenu").hide()
	if screen.theme == null:
		screen.theme = _board.get_node("%MainMenu").theme
	_screen = screen
	_board.get_node("UI").add_child(screen)


## Removes the current module screen and returns to the main menu.
func close_screen() -> void:
	_board._show_menu()


## Replaces and saves the local decks from data shaped like DeckStore.to_data().
## Returns why it was refused; an empty string means the decks were replaced.
func replace_decks(data: Variant) -> String:
	if deck_library == null:
		return "The decks module is not available."
	var error := deck_library.apply_data(data)
	if error != "":
		return error
	error = deck_library.save_decks()
	_board.refresh_decks()
	return error


func _detach_screen() -> void:
	if is_instance_valid(_screen) and _screen.get_parent() != null:
		_screen.get_parent().remove_child(_screen)
	_screen = null
