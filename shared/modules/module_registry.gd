class_name ModuleRegistry
extends RefCounted
## Finds the folder of each replaceable part of the game and loads it.

## Raised when a change to the module contracts breaks existing modules.
const API_VERSION: int = 2
const MANIFEST: String = "module.cfg"
const MAP: String = "modules.cfg"
const EXTRA: String = "extra"
const SLOTS: Array[String] = ["rules", "enemy_ai", "online", "decks", "accounts"]
## Parts the game works without. Their absence is not an error.
const OPTIONAL: Array[String] = ["accounts"]
## Put before the manifest keys "entry" and "requires" to name those of the server part.
const SERVER: String = "server_"


## Returns {"modules": {slot: ModuleEntry}, "extras": Array of ModuleEntry,
## "errors": {slot or folder: String}}. The caller owns the returned nodes.
## `contracts` maps each slot wanted by this side of the game to the class its entry script
## must extend. `side` is SERVER to load the server part of each module.
## A slot loads only the folder named in modules.cfg, or <directory>/<slot>. Every other
## folder is loaded when its manifest declares the "extra" slot.
static func discover(contracts: Dictionary, directory: String = "res://modules", side: String = "") -> Dictionary:
	var result := {"modules": {}, "extras": [], "errors": {}}
	var map := ConfigFile.new()
	var map_path := directory.path_join(MAP)
	if FileAccess.file_exists(map_path) and (map.load(map_path) != OK or not map.has_section("modules")):
		for slot in contracts:
			if slot == EXTRA:
				continue
			result.errors[slot] = "could not read the [modules] section of %s." % map_path
		return result
	var ids := {}
	var used := []
	for slot in SLOTS:
		var path := str(map.get_value("modules", slot, directory.path_join(slot))).trim_suffix("/")
		used.append(path)
		if not contracts.has(slot) or (OPTIONAL.has(slot) and not FileAccess.file_exists(path.path_join(MANIFEST))):
			continue
		var loaded := _load(path, slot, ids, contracts[slot], side)
		if loaded.error == "":
			result.modules[slot] = loaded.module
		else:
			result.errors[slot] = "%s: %s" % [path, loaded.error]
	if DirAccess.open(directory) == null:
		return result
	var folders := DirAccess.get_directories_at(directory)
	folders.sort()
	for folder in folders:
		var path := directory.path_join(folder)
		if used.has(path) or not FileAccess.file_exists(path.path_join(MANIFEST)):
			continue
		var manifest := ConfigFile.new()
		if manifest.load(path.path_join(MANIFEST)) == OK:
			if SLOTS.has(manifest.get_value("module", "slot", "")):
				continue # Another version of a part, installed but not selected.
			if not manifest.has_section_key("module", side + "entry") and manifest.has_section_key("module", ("" if side == SERVER else SERVER) + "entry"):
				continue # An extra for the other side only.
		var loaded := _load(path, EXTRA, ids, contracts[EXTRA], side)
		if loaded.error == "":
			result.extras.append(loaded.module)
		else:
			result.errors[path] = "%s: %s" % [path, loaded.error]
	return result


## Checks the manifest before touching any script, so a missing dependency is
## reported by name instead of as a parse error.
static func _load(path: String, slot: String, ids: Dictionary, base: Script, side: String) -> Dictionary:
	if not FileAccess.file_exists(path.path_join(MANIFEST)):
		return _failure("not installed (no %s)." % MANIFEST)
	var manifest := ConfigFile.new()
	if manifest.load(path.path_join(MANIFEST)) != OK:
		return _failure("could not read " + MANIFEST + ".")
	var id = manifest.get_value("module", "id", "")
	var entry = manifest.get_value("module", side + "entry", "")
	var requires = manifest.get_value("module", side + "requires", [])
	if not id is String or id == "" or not entry is String or entry == "" or not requires is Array:
		return _failure("the manifest needs an id, a %sentry script and a list of requirements." % side)
	var declared = manifest.get_value("module", "slot", "")
	if not declared is String or declared != slot:
		return _failure("its manifest declares the slot '%s', not '%s'." % [declared, slot])
	if ids.has(id):
		return _failure("another module already uses the id '%s'." % id)
	var api = manifest.get_value("module", "api_version", 0)
	if not api is int or api != API_VERSION:
		return _failure("it targets module API %s, but this framework provides %d." % [api, API_VERSION])
	for required in requires:
		if not required is String or not (ResourceLoader.exists(required) or FileAccess.file_exists(required)):
			return _failure("a required file is missing: %s. Install the dependency first." % required)
	var entry_path := path.path_join(entry)
	if not ResourceLoader.exists(entry_path):
		return _failure("entry script not found: " + entry)
	var script := load(entry_path) as GDScript
	if script == null or not script.can_instantiate():
		return _failure("the entry script could not be loaded.")
	var module = script.new()
	if not is_instance_of(module, base):
		if module is Object and not module is RefCounted:
			module.free()
		return _failure("the entry script must extend %s." % base.get_global_name())
	module.id = id
	module.version = str(manifest.get_value("module", "version", ""))
	module.name = id
	ids[id] = true
	return {"module": module, "error": ""}


static func _failure(error: String) -> Dictionary:
	return {"module": null, "error": error}
