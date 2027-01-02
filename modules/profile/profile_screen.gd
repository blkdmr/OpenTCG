extends Control
## Account form and cloud decks. Only one request runs at a time.

const ProfileProvider = preload("profile_provider.gd")

var _provider: ProfileProvider
var _context: ModuleContext
var _busy: bool = false


func setup(provider: ProfileProvider, context: ModuleContext) -> void:
	_provider = provider
	_context = context


func _ready() -> void:
	%LogIn.pressed.connect(_log_in)
	%Register.pressed.connect(_register)
	%Password.text_submitted.connect(_log_in.unbind(1))
	%SaveDecks.pressed.connect(_save_decks)
	%LoadDecks.pressed.connect(func() -> void: %LoadConfirmation.popup_centered())
	%LoadConfirmation.confirmed.connect(_load_decks)
	%LogOut.pressed.connect(_log_out)
	%Back.pressed.connect(_context.close_screen)


## Called every time the screen is shown.
func opened() -> void:
	if _busy:
		_refresh()
	elif _provider.is_logged_in():
		_show_profile()
	else:
		_restore()


func _restore() -> void:
	_begin("Connecting…")
	var result: Dictionary = await _provider.restore_session()
	if result.ok:
		_end("")
		_show_profile()
	else:
		_end(result.error if result.error != "" else "Log in, or create an account.")


func _log_in() -> void:
	if _busy:
		return
	var error := _form_error(false)
	if error != "":
		%Status.text = error
		return
	_begin("Logging in…")
	_signed_in(await _provider.log_in(%Email.text.strip_edges(), %Password.text))


func _register() -> void:
	if _busy:
		return
	var error := _form_error(true)
	if error != "":
		%Status.text = error
		return
	_begin("Creating your account…")
	_signed_in(await _provider.register(%Email.text.strip_edges(), %Password.text, %Username.text.strip_edges()))


func _signed_in(result: Dictionary) -> void:
	if not result.ok:
		_end(result.error)
		return
	%Password.clear()
	_end("")
	_show_profile()


func _form_error(registering: bool) -> String:
	if not %Email.text.contains("@"):
		return "Enter your email address."
	if %Password.text.length() < 8:
		return "The password needs at least 8 characters."
	if registering and %Username.text.strip_edges() == "":
		return "Choose a username to create an account."
	return ""


func _show_profile() -> void:
	_begin("Loading your profile…")
	var result: Dictionary = await _provider.fetch_profile()
	if not result.ok:
		_end(result.error)
		return
	%Username.text = str(result.data.get("username", ""))
	var created := int(result.data.get("created_at", 0))
	%Profile.text = "%s\nMember since %s\nOnline: %d won, %d lost" % [%Username.text, Time.get_date_string_from_unix_time(created), int(result.data.get("wins", 0)), int(result.data.get("losses", 0))]
	_end("")


func _save_decks() -> void:
	_begin("Saving your decks…")
	var result: Dictionary = await _provider.save_decks(_context.deck_library.to_data())
	_end("Decks saved to the cloud." if result.ok else result.error)


func _load_decks() -> void:
	if _busy:
		return
	_begin("Loading your decks…")
	var result: Dictionary = await _provider.load_decks()
	# Leaving the screen abandons the load: local decks never change unseen.
	if not result.ok or not is_inside_tree():
		_end(result.error)
		return
	if result.data == null:
		_end("There are no decks in the cloud yet.")
		return
	var error := _context.replace_decks(result.data)
	_end("Decks loaded from the cloud." if error == "" else error)


func _log_out() -> void:
	_begin("Logging out…")
	var result: Dictionary = await _provider.log_out()
	%Username.clear()
	_end("You are logged out." if result.ok else result.error)


func _begin(status: String) -> void:
	_busy = true
	%Status.text = status
	_refresh()


func _end(status: String) -> void:
	_busy = false
	%Status.text = status
	_refresh()


func _refresh() -> void:
	var logged_in := _provider.is_logged_in()
	%Form.visible = not logged_in
	%Account.visible = logged_in
	for field in [%Email, %Password, %Username]:
		field.editable = not _busy
	for button in [%LogIn, %Register, %SaveDecks, %LoadDecks, %LogOut]:
		button.disabled = _busy
		button.focus_mode = Control.FOCUS_NONE if _busy else Control.FOCUS_ALL
	if not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	# %Back holds the focus during requests; hand it over once the request ends.
	if focused == null or not focused.is_visible_in_tree() or (focused == %Back and not _busy):
		if _busy:
			%Back.grab_focus()
		elif logged_in:
			%SaveDecks.grab_focus()
		else:
			%Email.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		_context.close_screen()
		get_viewport().set_input_as_handled()
