# Modules

The main parts of the game are folders you can replace. `modules/modules.cfg` tells the game
where to find each one:

```ini
[modules]

rules="res://modules/rules"
enemy_ai="res://modules/enemy_ai"
online="res://modules/online"
decks="res://modules/decks"
```

| Part | Contains | Without it |
| --- | --- | --- |
| `rules` | Legal actions and their effects | No matches |
| `enemy_ai` | How opponents choose their moves | No matches against the AI |
| `online` | Lobby and network service | The game is offline only |
| `decks` | Saved decks and the deck editor | No matches |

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

If a module cannot load, the menu and the log say why. The game does not switch to another
version by itself.

## Extra modules

A module can also add something new instead of replacing a part. Extract it into its own
folder in `modules/`; it needs no line in `modules.cfg`.

| Module | What it adds | Needs |
| --- | --- | --- |
| `profile` | Accounts and cloud decks on a server you control | [Nakama Godot SDK](https://github.com/heroiclabs/nakama-godot) 3.4.0 and a Nakama server |

Setup is described in its own repository, [opentcg-profile](https://github.com/blkdmr/opentcg-profile).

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
api_version=1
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

The entry script extends the class of its slot. These classes are in `game/modules/`, and
their comments describe every method.

| Slot | Extend | Provide |
| --- | --- | --- |
| `rules` | `RulesModule` | `create_rules()`, returning a `RulesEngine`, and optionally `card_errors()` |
| `enemy_ai` | `EnemyAIModule` | `discover()`, returning `Opponent` objects |
| `online` | `OnlineModule` | `create_provider()` and `create_lobby()` |
| `decks` | `DecksModule` | `create_library()` and `create_editor()` |
| `extra` | `GameModule` | `setup()`, see below |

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
change: the lobby refuses players whose rules module has another id or version.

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

Export presets include every `module.cfg`. Add other data files your module reads, such as
`.json`, to the preset's include filter. Installed versions that are not selected are
exported too; delete them first to leave them out.

`python3 scripts/package-module.py enemy_ai_random`, in the source repository, checks the
first two conventions and builds the archive.
