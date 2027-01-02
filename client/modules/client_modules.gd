class_name ClientModules
extends RefCounted
## Loads the client part of the installed modules.


static func discover(directory: String = "res://modules") -> Dictionary:
	return ModuleRegistry.discover({
		"rules": RulesModule,
		"enemy_ai": EnemyAIModule,
		"online": OnlineModule,
		"decks": DecksModule,
		"accounts": AccountsModule,
		ModuleRegistry.EXTRA: GameModule,
	}, directory)
