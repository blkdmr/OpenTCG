extends EnemyAIModule

const EnemyAI = preload("enemy_ai.gd")


## Discovers valid enemies in folder-name order and reports excluded configurations.
func discover(definitions: Dictionary, starting_hand: int, directory: String, create_rules: Callable) -> Dictionary:
	var result := {"enemies": [], "errors": []}
	if DirAccess.open(directory) == null:
		result.errors.append(directory + ": could not read enemy directory.")
		return result
	var folders := DirAccess.get_directories_at(directory)
	folders.sort()
	for folder in folders:
		var path := directory.path_join(folder)
		var enemy := EnemyAI.new(path.path_join("deck.csv"), path.path_join("behavior.ini"), create_rules)
		var error := enemy.validation_error(definitions, starting_hand)
		if error == "":
			result.enemies.append(enemy)
		else:
			result.errors.append(error)
	return result
