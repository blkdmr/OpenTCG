extends SceneTree

var failed: int = 0
var checks: int = 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func fill(screen: Control, email: String, password: String, username: String = "") -> void:
	screen.get_node("%Email").text = email
	screen.get_node("%Password").text = password
	screen.get_node("%Username").text = username

func press(screen: Control, button: String) -> void:
	screen.get_node("%" + button).pressed.emit()

func status(screen: Control) -> String:
	return screen.get_node("%Status").text

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	var main = load("res://client/board/main.tscn").instantiate()
	main.deck_save_path = "user://test-profile-decks-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	var module = main.get_node_or_null("opentcg_profile")
	if module == null:
		# The Nakama SDK is not installed: drive the module directly, without the registry.
		var context: ModuleContext = main._module_context
		module = preload("res://modules/profile/profile_module.gd").new()
		main.add_child(module)
		module.setup(context)
	var provider = preload("res://tests/simulated_profile_provider.gd").new()
	module.use_provider(provider)
	var button: Button = main.get_node("%ModuleButtons").get_child(0)
	check(button.text == "Account" and provider.requests.is_empty(), "the menu offers the account screen without contacting the server")

	button.pressed.emit()
	var screen: Control = module._screen
	check(screen.is_inside_tree() and screen.get_node("%Form").visible and not screen.get_node("%Account").visible, "a new player sees the form")
	check(provider.requests == ["restore_session"] and status(screen).begins_with("Log in"), "opening looks for a saved session")
	check(root.gui_get_focus_owner() == screen.get_node("%Email"), "the email field has focus")

	fill(screen, "nobody", "password1")
	press(screen, "LogIn")
	check(status(screen).contains("email"), "an invalid email is refused locally")
	fill(screen, "a@example.com", "short")
	press(screen, "LogIn")
	check(status(screen).contains("8 characters"), "a short password is refused locally")
	fill(screen, "a@example.com", "password1")
	press(screen, "Register")
	check(status(screen).contains("username") and provider.requests.size() == 1, "registration needs a username and nothing was sent")
	press(screen, "LogIn")
	check(status(screen) == "Invalid credentials." and not provider.is_logged_in(), "server errors are shown")

	fill(screen, "a@example.com", "password1", "Alex")
	press(screen, "Register")
	check(screen.get_node("%Account").visible and screen.get_node("%Profile").text.begins_with("Alex"), "registration shows the profile")
	check(screen.get_node("%Password").text == "", "the password is cleared")

	press(screen, "LoadDecks")
	screen.get_node("%LoadConfirmation").hide()
	var library: DeckStore = main.deck_library
	var starter := library.to_data()
	check(provider.requests.count("load_decks") == 0, "loading waits for confirmation")
	screen.get_node("%LoadConfirmation").confirmed.emit()
	check(status(screen).contains("no decks") and library.to_data() == starter, "an empty cloud changes nothing")
	press(screen, "SaveDecks")
	check(status(screen).contains("saved"), "decks are uploaded")
	library.decks[0].name = "Local edit"
	screen.get_node("%LoadConfirmation").confirmed.emit()
	check(library.to_data() == starter, "the cloud copy replaces local decks")

	provider.decks[provider.user] = {"decks": "broken"}
	screen.get_node("%LoadConfirmation").confirmed.emit()
	check(library.to_data() == starter and status(screen).contains("could not be loaded"), "invalid cloud data is refused")

	provider.decks[provider.user] = {"decks": [{"name": "Cloud", "cards": {"soldier": 8}}], "active_deck": 0}
	provider.hold = true
	screen.get_node("%LoadConfirmation").confirmed.emit()
	check(screen.get_node("%SaveDecks").disabled, "one request runs at a time")
	press(screen, "Back")
	check(not screen.is_inside_tree() and main.get_node("%MainMenu").visible, "the screen can be left during a request")
	provider.hold = false
	provider.released.emit()
	check(library.to_data() == starter, "an abandoned load leaves local decks alone")

	button.pressed.emit()
	check(module._screen == screen and screen.get_node("%Account").visible, "reopening reuses the screen and the session")
	press(screen, "LogOut")
	check(screen.get_node("%Form").visible and not provider.is_logged_in(), "logging out returns to the form")

	provider.saved_user = "a@example.com"
	press(screen, "Back")
	button.pressed.emit()
	check(screen.get_node("%Account").visible, "a saved session logs in on opening")
	provider.offline = true
	press(screen, "SaveDecks")
	check(status(screen).contains("Could not reach"), "an unreachable server is reported")

	for resolution in [Vector2i(1920, 1024), Vector2i(1280, 720)]:
		root.min_size = resolution
		root.size = resolution
		await process_frame
		await process_frame
		for account in [true, false]:
			provider.user = "a@example.com" if account else ""
			screen._refresh()
			await process_frame
			var panel: Control = screen.get_node("Center/Panel")
			check(main.get_viewport_rect().encloses(panel.get_global_rect()), "account screen fits at %s: %s" % [resolution, panel.get_global_rect()])

	DirAccess.remove_absolute(library.save_path)
	main.queue_free()
	await process_frame
	check(not is_instance_valid(screen), "the screen is freed with the board")
	print("PROFILE: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)
