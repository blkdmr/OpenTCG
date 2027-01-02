class_name ServerModules
extends RefCounted
## Loads the server part of the installed modules.


static func discover(directory: String = "res://modules") -> Dictionary:
	return ModuleRegistry.discover({
		"rules": RulesModule,
		"online": OnlineServerModule,
		"decks": DecksServerModule,
		"accounts": AccountsServerModule,
		ModuleRegistry.EXTRA: ServerModule,
	}, directory, ModuleRegistry.SERVER)
