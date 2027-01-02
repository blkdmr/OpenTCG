# Modules

The main parts of the game are folders you can replace. `modules/modules.cfg` tells the game
where to find each one:

```ini
[modules]

rules="res://modules/rules"
enemy_ai="res://modules/enemy_ai"
online="res://modules/online"
decks="res://modules/decks"
accounts="res://modules/profile"
```

| Part | Contains | Without it |
| --- | --- | --- |
| `rules` | Legal actions and their effects | No matches |
| `enemy_ai` | How opponents choose their moves | No matches against the AI |
| `online` | Lobby, connection and pairing of players | The game is offline only |
| `decks` | Saved decks and the deck editor | No matches |
| `accounts` | Logins, cloud decks and stored player data | Online players are guests |

## Install another version

For example, to install an improved AI:

1. Close the Godot editor.
2. Delete everything in `modules/enemy_ai/`, including hidden files.
3. Extract the new module there, so that `module.cfg` is directly in `modules/enemy_ai/`.
4. Open the project and run it.

Your opponents in `data/enemies/` are not part of the module and stay as they are.

> [!WARNING]
> Modules are code that runs with the game. Install only those you trust, and keep a copy
> of a folder you have edited before you delete it.

### Keep both versions

Extract the new module into its own folder, such as `modules/enemy_ai_improved/`, and change
one line in `modules/modules.cfg`:

```ini
enemy_ai="res://modules/enemy_ai_improved"
```

Change the line back to return to the previous version. A line you leave out means
`res://modules/` followed by the name of the part.

Modules with a [server part](#the-server-part) must be installed on the match server too.

If a module cannot load, the menu and the log say why. The game does not switch to another
version by itself.

## Extra modules

A module can also add something new instead of replacing a part. Extract it into its own
folder in `modules/`; it needs no line in `modules.cfg`.

## Accounts

`modules/profile/` adds logins, cloud decks and a record of online results, kept in
PostgreSQL through [Nakama](https://heroiclabs.com/nakama/). The **Account** button in the main
menu opens it. Its [README](../../modules/profile/README.md) explains the setup.

While it is enabled, online play needs a login and a running Nakama. To play as guests, put a
`;` before its line in `modules.cfg`, for the game and for the match server:

```ini
;accounts="res://modules/profile"
```

## Write a module

A module is a folder with a manifest and an entry script. The quickest start is to copy a
supplied folder without its `.uid` files. Godot creates new ones.

`modules/enemy_ai_random/module.cfg`:

```ini
[module]

id="my_random_ai"
name="Random AI"
version="1.0.0"
slot="enemy_ai"
api_version=2
entry="random_ai_module.gd"
requires=[]
```

`modules/enemy_ai_random/random_ai_module.gd`:

```gdscript
extends EnemyAIModule


class RandomOpponent extends Opponent:
	func _init() -> void:
		display_name = "Random"
		description = "Plays anything."
		deck = {"resource": 8, "soldier": 8, "bolt": 4}

	func validation_error(_definitions: Dictionary, _starting_hand: int) -> String:
		return ""

	func choose_action(_observation: MatchState, legal_actions: Array) -> Dictionary:
		return legal_actions.pick_random()


func discover(_definitions: Dictionary, _starting_hand: int, _directory: String, _create_rules: Callable) -> Dictionary:
	return {"enemies": [RandomOpponent.new()], "errors": []}
```

`requires` lists files that must exist first, such as a third-party SDK.

### What each slot provides

The entry script extends the class of its slot. These classes are in `client/modules/` and
`shared/modules/`, and their comments describe every method.

| Slot | Extend | Provide |
| --- | --- | --- |
| `rules` | `RulesModule` | `create_rules()`, returning a `RulesEngine`, and optionally `card_errors()` |
| `enemy_ai` | `EnemyAIModule` | `discover()`, returning `Opponent` objects |
| `online` | `OnlineModule` | `create_provider()` and `create_lobby()` |
| `decks` | `DecksModule` | `create_library()` and `create_editor()` |
| `accounts` | `AccountsModule` | `session_token()`, and usually a login screen |
| `extra` | `GameModule` | `setup()`, see below |

### The server part

A module can also run on the [match server](server.md). Put those scripts in a `server/`
folder inside the module, which game builds leave out, and name the entry script in the
manifest:

```ini
server_entry="server/my_server.gd"
server_requires=[]
server_services=[]
```

`server_services` is optional: it lists the services in `server/docker-compose.yml`, such as a
database, that [`server/dev.tscn`](server.md#services-for-development) starts with Podman.

Only `server_entry` is loaded on the server, and only `entry` in the game. An extra module may
have just one of them. The classes are in `server/modules/`:

| Slot | Extend | Provide |
| --- | --- | --- |
| `rules` | `RulesModule` | The same script as in the game |
| `decks` | `DecksServerModule` | `create_library()`, used to check decks |
| `online` | `OnlineServerModule` | `create_transport()` and `create_matchmaker()` |
| `accounts` | `AccountsServerModule` | `verify()`, `read()` and `update()` |
| `extra` | `ServerModule` | `setup()` |

`enemy_ai` has no server part. `setup(context)` receives a `ServerContext`. This module gives
ten coins to the winner of each match:

```gdscript
extends ServerModule

var _accounts: AccountsServerModule


func setup(context: ServerContext) -> void:
	_accounts = context.accounts
	if _accounts != null: # Guests have nowhere to keep coins.
		context.match_finished.connect(_reward)


func _reward(match_id: String, user_ids: Array, winner: int) -> void:
	var result := await _accounts.update("coins:" + match_id, [{"user_id": user_ids[winner], "wallet": {"coins": 10}}])
	if not result.ok:
		push_error(result.error)
```

- `update()` applies all its changes or none, so paying coins and receiving a card cannot
  come apart.
- The first argument identifies the update. Repeating it after an error never pays twice.
- To change a stored object, `read()` it first and pass back its `version`. If something else
  changed it in the meantime the result has `conflict`, and you read it again.

### Three conventions

- **No `class_name`.** Global names would clash when two versions are installed. Use
  `const MyScript = preload("my_script.gd")`.
- **Relative paths between your files**, in `.tscn` files too: `path="my_screen.gd"`, without
  `uid`. The editor writes full paths when it saves a scene, so check before you publish.
- **Do not use another module's files.** An AI gets the installed rules through
  `create_rules`.

### Limits of a rules module

It can change costs, effects, turns and how a match is won. It must keep two players, the
existing zones and card types, the shape of the actions and the `main` and `combat` phases,
because the board and the online checks rely on them. Raise `version` whenever the rules
change: the server refuses players whose rules module has another id or version.

Your `RulesModule` can also override `card_errors()` to report cards it cannot play. The game
leaves them out. Effects that create cards read their definitions from `state.catalog`,
because the AI simulates with a state only.

### Extra modules and the context

`setup(context)` is called once, when the board is ready:

```gdscript
extends GameModule

var _context: ModuleContext
var _screen: Control


func setup(context: ModuleContext) -> void:
	_context = context
	context.add_menu_button("Hello", _open)


func _open() -> void:
	if _screen == null:
		_screen = Control.new()
		_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		var back := Button.new()
		back.text = "Return to menu"
		back.pressed.connect(_context.close_screen)
		_screen.add_child(back)
	_context.open_screen(_screen)
	_screen.get_child(0).grab_focus()


func _notification(what: int) -> void:
	# The screen is yours: free it with the module.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_screen):
		_screen.free()
```

| Member | Use |
| --- | --- |
| `add_menu_button(text, callback)` | A button in the top-right corner of the main menu |
| `open_screen(control)` | Show a full-window screen instead of the menu |
| `close_screen()` | Return to the menu |
| `deck_library` | The local decks, or `null` without a decks module; read them with `to_data()` |
| `replace_decks(data)` | Validate, adopt and save new decks; returns an error message or `""` |

Use the context instead of reaching into board nodes, which may change between versions.
`ModuleRegistry.API_VERSION` increases when a change breaks existing modules.

### Export and share

Export presets include every `module.cfg`, and the `server/` folders only in the `Server`
preset. Add other data files your module reads, such as
`.json`, to the preset's include filter. Installed versions that are not selected are
exported too; delete them first to leave them out.

`python3 scripts/package-module.py enemy_ai_random`, in the source repository, checks the
first two conventions and builds the archive.
