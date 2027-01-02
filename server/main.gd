extends Node
## Entry point of the server process. Configured through environment variables.

@export var config: MatchConfig


func _ready() -> void:
	# Nothing is drawn, so a low rate saves the processor while messages stay prompt.
	Engine.max_fps = 30
	var server := GameServer.new()
	add_child(server)
	server.max_players = int(_setting("OPENTCG_MAX_PLAYERS", "200"))
	server.turn_seconds = float(_setting("OPENTCG_TURN_SECONDS", "120"))
	var port := int(_setting("OPENTCG_PORT", "7777"))
	var discovered := ServerModules.discover()
	var definitions := {}
	if discovered.modules.has("rules"):
		definitions = CardCatalog.load_definitions(discovered.modules.rules)
	var error := server.start(discovered, definitions, config, port)
	if error == "" and server.context.accounts == null and _setting("OPENTCG_REQUIRE_ACCOUNTS", "") != "":
		error = "No accounts module is installed, but OPENTCG_REQUIRE_ACCOUNTS is set."
	if error != "":
		# Running with a missing part could admit players who were never identified.
		printerr("The server could not start. " + error)
		get_tree().quit(1)
		return
	print("OpenTCG server listening on port %d. Players: %s." % [port, "guests" if server.context.accounts == null else "accounts"])


func _setting(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback
