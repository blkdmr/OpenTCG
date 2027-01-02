extends Node
## Starts the match server for development, after the services its modules need, such as
## a database. They run in Podman containers and stay up when the server stops.
## Exported servers do not include this scene.

const COMPOSE_FILE: String = "docker-compose.yml"


func _ready() -> void:
	var discovered := ServerModules.discover()
	var commands := service_commands(discovered)
	for module in discovered.modules.values() + discovered.extras:
		module.free()
	for arguments in commands:
		print("Starting services with Podman: %s. The first time can take a few minutes." % ", ".join(arguments.slice(4)))
		# Lets the editor show the message before the call below blocks.
		await get_tree().create_timer(0.2).timeout
		var output := []
		var code := OS.execute("podman-compose", arguments, output, true)
		if code == 0:
			print("Services started.")
		else:
			printerr("The services did not start (exit code %d), so logins will fail. Is podman-compose installed?\n%s" % [code, "".join(output)])
	get_tree().change_scene_to_file.call_deferred("res://server/main.tscn")


## The podman-compose arguments for each module that lists `server_services` in its manifest
## and has a compose file next to its server script.
static func service_commands(discovered: Dictionary) -> Array:
	var commands := []
	for module in discovered.modules.values() + discovered.extras:
		var folder: String = module.get_script().resource_path.get_base_dir()
		var manifest := ConfigFile.new()
		if not FileAccess.file_exists(folder.path_join(COMPOSE_FILE)) or manifest.load(folder.get_base_dir().path_join(ModuleRegistry.MANIFEST)) != OK:
			continue
		var services: Array = manifest.get_value("module", "server_services", [])
		if not services.is_empty():
			commands.append(["-f", ProjectSettings.globalize_path(folder.path_join(COMPOSE_FILE)), "up", "-d"] + services)
	return commands
