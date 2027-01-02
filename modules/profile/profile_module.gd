extends AccountsModule
## Adds the account screen and identifies the player online. Nothing connects until the
## player opens that screen or asks to play online.

const ProfileProvider = preload("profile_provider.gd")

var _context: ModuleContext
var _provider: ProfileProvider
var _screen: Control


func setup(context: ModuleContext) -> void:
	if context.deck_library == null:
		return # Cloud decks need the decks module.
	_context = context
	context.add_menu_button("Account", _open)


func _open() -> void:
	if _screen == null:
		_prepare_provider()
		_screen = preload("profile_screen.tscn").instantiate()
		_screen.setup(_provider, _context)
	_context.open_screen(_screen)
	_screen.opened()


func session_token() -> String:
	_prepare_provider()
	return await _provider.session_token()


func _prepare_provider() -> void:
	if _provider == null:
		_provider = preload("nakama_profile_provider.gd").new()
	if _provider.get_parent() == null:
		add_child(_provider)


## Replaces the production provider before the screen is first opened, for tests.
func use_provider(provider: ProfileProvider) -> void:
	_provider = provider


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The screen is not a child of the module and may be outside the tree.
		if is_instance_valid(_screen):
			_screen.free()
