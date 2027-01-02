extends SceneTree

var failed: int = 0
var checks: int = 0
var base: String = "user://test-modules-%d" % OS.get_process_id()

## Parts the board needs; "accounts" is optional.
const PARTS: Array[String] = ["rules", "enemy_ai", "online", "decks"]
const ENTRY: String = "extends GameModule\n\nvar context: ModuleContext\n\nfunc setup(value: ModuleContext) -> void:\n\tcontext = value\n\tcontext.add_menu_button(\"Extra\", func() -> void: pass)\n"
## Ends its turn at once, and is deliberately illegal when told to.
const PASSIVE_AI: String = """extends EnemyAIModule

class Passive extends Opponent:
	var calls: int = 0
	var action: Dictionary = {"type": "end"}

	func _init() -> void:
		display_name = "Passive"
		description = "Ends every turn."
		deck = {"soldier": 20}

	func validation_error(_definitions: Dictionary, _starting_hand: int) -> String:
		return ""

	func choose_action(_observation: MatchState, _legal_actions: Array) -> Dictionary:
		calls += 1
		return action

func discover(_definitions: Dictionary, _starting_hand: int, _directory: String, _create_rules: Callable) -> Dictionary:
	return {"enemies": [Passive.new()], "errors": []}
"""
const DOUBLE_RULES: String = """extends RulesModule

class DoubleDamage extends "res://modules/rules/match_rules.gd":
	func _damage(target: int, amount: int, enemy: Dictionary) -> void:
		super(target, amount * 2, enemy)

func create_rules() -> RulesEngine:
	return DoubleDamage.new()

func card_errors(_definitions: Dictionary) -> Dictionary:
	return {"storm": "refused by the test"}
"""

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	_run.call_deferred()

func write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	FileAccess.open(path, FileAccess.WRITE).store_string(text)

func module(folder: String, id: String, script: String = ENTRY, slot: String = ModuleRegistry.EXTRA, api_version: int = ModuleRegistry.API_VERSION, requires: Array = []) -> void:
	write(base.path_join(folder).path_join(ModuleRegistry.MANIFEST), "[module]\nid=\"%s\"\nversion=\"2.0\"\nslot=\"%s\"\nentry=\"entry.gd\"\napi_version=%d\nrequires=%s\n" % [id, slot, api_version, JSON.stringify(requires)])
	write(base.path_join(folder).path_join("entry.gd"), script)

## Maps every slot to the supplied modules, except for the given ones.
func map(changes: Dictionary = {}) -> void:
	var text := "[modules]\n"
	for slot in PARTS:
		text += "%s=\"%s\"\n" % [slot, changes.get(slot, "res://modules/" + slot)]
	write(base.path_join(ModuleRegistry.MAP), text)

func copy_folder(source: String, target: String) -> void:
	DirAccess.make_dir_recursive_absolute(target)
	for folder in DirAccess.get_directories_at(source):
		copy_folder(source.path_join(folder), target.path_join(folder))
	for file in DirAccess.get_files_at(source):
		if file.get_extension() != "uid":
			DirAccess.copy_absolute(source.path_join(file), target.path_join(file))

func remove(path: String) -> void:
	for folder in DirAccess.get_directories_at(path):
		remove(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)

func discover(directory: String = base, side: String = "") -> Dictionary:
	# Load errors are expected here, so keep them out of the error log check.
	Engine.print_error_messages = false
	var result := ClientModules.discover(directory) if side == "" else ServerModules.discover(directory)
	Engine.print_error_messages = true
	return result

func release(result: Dictionary) -> void:
	for item in result.modules.values() + result.extras:
		item.free()

func board() -> Node:
	var main = load("res://client/board/main.tscn").instantiate()
	main.module_directory = base
	main.deck_save_path = "user://test-modules-decks-%d.json" % OS.get_process_id()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	return main

func close(main: Node) -> void:
	main.queue_free()
	await process_frame
	remove(base)

func _check_supplied() -> void:
	var result := discover("res://modules")
	for slot in PARTS:
		check(result.modules.has(slot), "the supplied %s module loads: %s" % [slot, result.errors.get(slot, "")])
	check(result.modules.has("accounts") and result.errors.is_empty(), "accounts load with the supplied SDK: %s" % [result.errors])
	release(result)
	result = discover("res://modules", ModuleRegistry.SERVER)
	var services: Array = load("res://server/dev.gd").service_commands(result)
	check(services.size() == 1 and FileAccess.file_exists(services[0][1]) and services[0].slice(2) == ["up", "-d", "postgres", "nakama"], "the development server starts what the accounts need: %s" % [services])
	for slot in ["rules", "online", "decks", "accounts"]:
		check(result.modules.has(slot), "the server part of %s loads: %s" % [slot, result.errors.get(slot, "")])
	check(not result.modules.has("enemy_ai") and result.errors.is_empty(), "the server loads no AI and every installed module: %s" % [result.errors])
	release(result)
	_check_files("res://modules")
	_check_layers()
	# Disabling the line in modules.cfg gives guests, although the folder is still there.
	copy_folder("res://modules/profile", base.path_join("profile"))
	map()
	result = discover()
	check(not result.modules.has("accounts") and result.extras.is_empty() and result.errors.is_empty(), "accounts can be disabled: %s" % [result.errors])
	release(result)
	remove(base)

## Each layer names only the classes and files of the layers it may use.
func _check_layers() -> void:
	var classes := {}
	for item in ProjectSettings.get_global_class_list():
		classes[item.class] = str(item.path).trim_prefix("res://").get_slice("/", 0)
	var ignored := RegEx.create_from_string("\"[^\"\n]*\"|#[^\n]*")
	var word := RegEx.create_from_string("[A-Za-z_]+")
	var limits := {"core": ["client", "shared", "server"], "shared": ["core", "client", "server"], "client": ["server"], "server": ["core", "client"]}
	for layer in limits:
		var forbidden: Array = limits[layer]
		for path in _sources("res://" + layer):
			var text := FileAccess.get_file_as_string(path)
			for line in text.split("\n"):
				check(line.begins_with("#") or not line.contains("res://modules/"), "%s names no module file" % path)
			for other in forbidden:
				check(not text.contains("res://%s/" % other), "%s does not use files of %s/" % [path, other])
			if path.get_extension() == "gd":
				for found in word.search_all(ignored.sub(text, "", true)):
					check(not forbidden.has(classes.get(found.get_string(), "")), "%s does not use the class %s" % [path, found.get_string()])

func _sources(path: String) -> Array:
	var result := []
	for folder in DirAccess.get_directories_at(path):
		result.append_array(_sources(path.path_join(folder)))
	for file in DirAccess.get_files_at(path):
		if file.get_extension() in ["gd", "tscn", "tres"]:
			result.append(path.path_join(file))
	return result

## Side-by-side copies must not clash with, or point back to, the original folder.
func _check_files(path: String) -> void:
	for folder in DirAccess.get_directories_at(path):
		_check_files(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		if file.get_extension() not in ["gd", "tscn", "tres"]:
			continue
		var text := FileAccess.get_file_as_string(path.path_join(file))
		check(not text.contains("res://modules/"), "%s uses relative paths for module files" % file)
		for line in text.split("\n"):
			check(not line.begins_with("class_name "), "%s declares no global class" % file)

func _check_registry() -> void:
	var result := discover("user://missing")
	check(result.modules.is_empty() and result.extras.is_empty() and result.errors.size() == 4, "a missing directory reports the four parts")
	module("enemy_ai", "default_ai", PASSIVE_AI, "enemy_ai")
	module("enemy_ai_improved", "improved_ai", PASSIVE_AI, "enemy_ai")
	result = discover()
	check(result.modules.size() == 1 and result.modules.enemy_ai.id == "default_ai" and result.modules.enemy_ai.version == "2.0", "without a map, each part is read from the folder with its name")
	check(result.extras.is_empty() and result.errors.size() == 3, "a second version stays inactive and is not an error")
	release(result)
	map({"enemy_ai": base.path_join("enemy_ai_improved")})
	result = discover()
	check(result.modules.size() == 4 and result.modules.enemy_ai.id == "improved_ai" and result.errors.is_empty(), "the map selects another folder")
	release(result)
	map({"enemy_ai": "res://modules/rules"})
	result = discover()
	check(not result.modules.has("enemy_ai") and result.errors.enemy_ai.contains("declares the slot 'rules'"), "a folder of another slot is refused")
	release(result)
	write(base.path_join(ModuleRegistry.MAP), "not a config [")
	result = discover()
	check(result.modules.is_empty() and result.errors.rules.contains("could not read"), "an unreadable map is reported")
	remove(base)

	map()
	module("a_valid", "valid")
	module("b_duplicate", "valid")
	module("c_future", "future", ENTRY, "extra", ModuleRegistry.API_VERSION + 1)
	module("d_dependency", "dependency", ENTRY, "extra", ModuleRegistry.API_VERSION, ["res://addons/missing/sdk.gd"])
	module("e_broken", "broken", "extends GameModule\nfunc setup( -> void:\n")
	module("f_wrong_base", "wrong_base", "extends Node\n")
	write(base.path_join("g_garbage").path_join(ModuleRegistry.MANIFEST), "not a config [")
	module("h_unknown", "unknown", ENTRY, "sound")
	write(base.path_join("i_other/notes.txt"), "no manifest")
	module("incomplete_ai", "incomplete", "extends EnemyAIModule\n", "enemy_ai")
	result = discover()
	check(result.extras.size() == 1 and result.extras[0].name == "valid", "only the valid extra loads")
	check(result.errors.size() == 7, "every rejected extra is reported: %s" % [result.errors])
	var report := "\n".join(PackedStringArray(result.errors.values()))
	for text in ["already uses the id", "targets module API", "a required file is missing: res://addons/missing/sdk.gd", "could not be loaded", "must extend GameModule", "g_garbage", "declares the slot 'sound'"]:
		check(report.contains(text), "report explains: " + text)
	check(not report.contains("i_other"), "folders without a manifest are ignored")
	release(result)
	map({"enemy_ai": base.path_join("incomplete_ai")})
	result = discover()
	check(result.errors.has("enemy_ai") and not result.modules.has("enemy_ai"), "a module that misses a contract method is refused")
	release(result)
	remove(base)

func _check_server_parts() -> void:
	map()
	module("client_only", "client_only")
	module("server_only", "server_only", "extends ServerModule\n")
	var manifest := base.path_join("server_only").path_join(ModuleRegistry.MANIFEST)
	write(manifest, FileAccess.get_file_as_string(manifest).replace("entry=", "server_entry=").replace("requires=[]", "requires=[\"res://addons/missing/sdk.gd\"]"))
	var result := discover()
	check(result.extras.size() == 1 and result.extras[0].id == "client_only" and result.errors.is_empty(), "the client skips a module for the server: %s" % [result.errors])
	release(result)
	result = discover(base, ModuleRegistry.SERVER)
	check(result.extras.size() == 1 and result.extras[0].id == "server_only" and result.errors.is_empty(), "the server skips a module for the client and its requirements: %s" % [result.errors])
	check(not result.modules.has("accounts"), "accounts are optional")
	release(result)
	module("accounts", "no_server", "extends GameModule\n", "accounts")
	result = discover(base, ModuleRegistry.SERVER)
	check(result.errors.has("accounts"), "an accounts module without a server part is an error, never a silent guest mode")
	release(result)
	remove(base)

func _check_copies() -> void:
	var changes := {}
	for slot in PARTS:
		changes[slot] = base.path_join(slot + "_copy")
		copy_folder("res://modules/" + slot, changes[slot])
	map(changes)
	var result := discover()
	check(result.modules.size() == 4, "copies load next to the originals: %s" % [result.errors])
	if result.modules.size() == 4:
		var made := [result.modules.rules.create_rules(), result.modules.decks.create_library()]
		var nodes := [result.modules.decks.create_editor(), result.modules.online.create_lobby(), result.modules.online.create_provider()]
		for item in made + nodes:
			check(item.get_script().resource_path.begins_with(base), "a copy uses its own files: " + item.get_script().resource_path)
		for node in nodes:
			node.free()
	release(result)
	remove(base)

func _check_board() -> void:
	map()
	module("one", "one")
	module("two", "two")
	root.mode = Window.MODE_WINDOWED
	var main := board()
	var buttons: Control = main.get_node("%ModuleButtons")
	check(buttons.visible and buttons.get_child_count() == 2, "each extra module adds its menu button")
	for resolution in [Vector2i(1920, 1024), Vector2i(1280, 720)]:
		root.min_size = resolution
		root.size = resolution
		await process_frame
		await process_frame
		var panel: Rect2 = main.get_node("UI/MainMenu/Center/Panel").get_global_rect()
		check(main.get_viewport_rect().encloses(buttons.get_global_rect()), "module buttons stay on screen at %s: %s" % [resolution, buttons.get_global_rect()])
		check(not panel.intersects(buttons.get_global_rect()), "module buttons stay clear of the menu at %s" % resolution)

	var context: ModuleContext = main.get_node("one").context
	var screen := Control.new()
	context.open_screen(screen)
	check(screen.is_inside_tree() and screen.theme != null and not main.get_node("%MainMenu").visible, "a module screen replaces the menu")
	context.close_screen()
	check(is_instance_valid(screen) and not screen.is_inside_tree() and main.get_node("%MainMenu").visible, "closing returns to the menu and keeps the screen")
	context.open_screen(screen)
	main._on_new_game_pressed()
	check(screen.is_inside_tree(), "the disabled menu cannot be covered by a match while a screen is open")
	main._show_menu()
	check(not screen.is_inside_tree(), "returning to the menu closes module screens")
	screen.free()

	var library: DeckStore = context.deck_library
	var before := library.to_data()
	check(context.replace_decks({"decks": []}) != "" and library.to_data() == before, "invalid decks are refused and nothing changes")
	check(context.replace_decks({"decks": [{"name": "Cloud", "cards": {"soldier": -1}}]}) != "", "invalid quantities are refused")
	var source := {"decks": [{"name": "Other", "cards": {"soldier": 2.0}}, {"name": "Cloud", "cards": {"soldier": 12.0}}], "active_deck": 1.0}
	check(context.replace_decks(source) == "", "valid decks replace the local ones")
	check(source.decks[1].cards.soldier is float, "the source data is not modified")
	check(library.decks.size() == 2 and library.decks[1].cards.soldier == 12 and library.decks[1].cards.soldier is int, "quantities are normalised")
	check(main.get_node("%ActiveDeck").text.contains("Cloud") and main.get_node("%DeckManager").get_node("%DeckName").text == "Cloud", "menu and deck editor show the new decks")
	var saved: DeckStore = main._modules.decks.create_library()
	saved.save_path = library.save_path
	check(saved.load_decks(library.definitions, main.config.starting_hand) == "" and saved.to_data() == library.to_data(), "replaced decks are saved")
	DirAccess.remove_absolute(library.save_path)
	await close(main)

func _check_missing() -> void:
	for slot in PARTS:
		map({slot: base.path_join("missing")})
		var main := board()
		var can_play: bool = slot == "online"
		var can_join: bool = slot == "enemy_ai"
		check(main.get_node("%MainMenu").visible and main.get_node("%NewGameButton").disabled != can_play, "AI matches without %s: %s" % [slot, can_play])
		check(main.get_node("%OnlineButton").disabled != can_join, "online play without %s: %s" % [slot, can_join])
		check(main.get_node("%ManageDecksButton").disabled == (slot == "decks"), "deck editor without " + slot)
		var focused: Control = root.gui_get_focus_owner()
		check(focused is Button and not focused.disabled, "the menu keeps keyboard focus without " + slot)
		if slot != "online":
			check((main.get_node("%ActiveDeck").text + main.get_node("%DifficultyDescription").text).contains("not installed"), "the menu explains that %s is missing" % slot)
		main._on_new_game_pressed()
		check(main.match_active == can_play, "a match starts only when possible without " + slot)
		if slot == "decks":
			check(main._module_context.replace_decks({}) != "", "module screens are told that decks are unavailable")
		await close(main)

func _play_turn(main: Node) -> void:
	if main.session.view.active_player == main.session.local_player:
		main._perform({"type": "end"})
	for attempt in range(200):
		if main.session.view.active_player == main.session.local_player:
			return
		await create_timer(0.01).timeout

func _check_replaced_ai() -> void:
	module("better_ai", "better", PASSIVE_AI, "enemy_ai")
	map({"enemy_ai": base.path_join("better_ai")})
	var main := board()
	check(main.enemies.size() == 1 and main.get_node("%Difficulty").get_item_text(0) == "Passive", "the menu lists the opponents of the new module")
	main.match_seed = 3
	main.computer_delay = 0.01
	main._on_new_game_pressed()
	main.session._process(MatchSession.OPENING_DURATION)
	await _play_turn(main)
	check(main.enemies[0].calls == 1 and main.session.view.active_player == main.session.local_player, "the new AI plays its turn")
	main.enemies[0].action = {"type": "cheat"}
	var turn: int = main.session.view.turn
	await _play_turn(main)
	check(main.enemies[0].calls == 2 and main.session.view.turn == turn + 2, "an illegal choice ends the AI turn instead of freezing the match")
	for step in range(200):
		if main.session.view.winner != -1:
			break
		await _play_turn(main)
	check(main.session.view.winner != -1 and main.get_node("%ResultScreen").visible, "a match against the new AI reaches a result")
	await close(main)

func _check_replaced_rules() -> void:
	module("double", "double", DOUBLE_RULES, "rules")
	map({"rules": base.path_join("double")})
	# The report about the refused card is expected, so keep it out of the error log check.
	Engine.print_error_messages = false
	var main := board()
	Engine.print_error_messages = true
	check(not main.deck_library.definitions.has("storm") and not main.card_manager.card_factory.preloaded_cards.has("storm"), "cards refused by the rules are left out")
	check(main.enemies.size() == 7, "opponents that need a refused card are left out")
	check(main.session.rules_id == "double 2.0", "other players see which rules are installed")
	main._on_new_game_pressed()
	var rules: RulesEngine = main.session._turn_manager.rules
	check(rules.get_script() == main._modules.rules.create_rules().get_script(), "the match uses the new rules")
	# Bolt is lethal only when its damage is doubled.
	var standard: RulesEngine = load("res://modules/rules/match_rules.gd").new()
	standard.start(main.deck_library.definitions, 3)
	var bolt := -1
	for id in standard.state.cards:
		if standard.state.cards[id].owner == 0 and standard.state.cards[id].name == "bolt":
			bolt = id
	standard.state.active_player = 0
	var player: Dictionary = standard.state.players[0]
	player.deck.erase(bolt)
	player.hand = [bolt]
	player.energy = 10
	var action := {"type": "play", "card": bolt, "target": -1}
	standard.state.players[1].life = int(standard.state.cards[bolt].damage) * 2
	var enemy: Opponent = main.enemies[main.get_node("%Difficulty").selected]
	check(enemy.choose_action(standard.state, standard.get_legal_actions()) == action and enemy.completed_depth == 0, "the AI simulates with the new rules and sees the lethal spell")
	rules = main._modules.rules.create_rules()
	rules.state = standard.state.copy()
	rules.apply_action(0, action)
	standard.apply_action(0, action)
	check(rules.state.winner == 0 and standard.state.winner == -1, "only the new rules make the spell lethal")
	await close(main)

func _run() -> void:
	_check_supplied()
	_check_registry()
	_check_server_parts()
	_check_copies()
	await _check_board()
	await _check_missing()
	await _check_replaced_ai()
	await _check_replaced_rules()
	print("MODULES: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)
