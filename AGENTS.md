# OpenTCG - Project Guide

For any game-development task, load the `router` skill first and follow the skill it points to.

## Language

- Always write all file content in English, including UI text, documentation, code, identifiers, comments, test messages and configuration descriptions. This project is intended for public, international use.

## Project Overview

**OpenTCG** is an open-source Godot framework for 2D card games, built on Card Framework 1.4.0. Users customize the supplied game, data and artwork directly.

- **Engine**: Godot 4.7+
- **License**: MIT
- **Entry scene**: `game/board/main.tscn`

For user-facing setup, install steps, and feature highlights, see `README.md`. This file is the contributor/Claude context guide.

## Architecture

### Core Components
```
CardManager (root orchestrator, move history)
├── CardFactory (abstract) → JsonCardFactory (concrete)
├── CardContainer (abstract) → Pile | Hand
├── Card (extends DraggableObject)
└── DropZone (interaction sensor)
```

### Design Patterns
- **Factory** — `CardFactory` / `JsonCardFactory` for card creation
- **Template Method** — `CardContainer` exposes virtual hooks (`check_card_can_be_dropped`, etc.)
- **Observer** — signal-driven movement and interaction callbacks
- **Strategy** — drag-and-drop pluggability via `DraggableObject`

### Repo Layout
- `core/` — shared card components, independent of game rules
- `game/board/` — main scene, UI and game-specific zones
- `game/cards/` — card view and configured JSON factory
- `game/match/` — editable state, rules and turn flow
- `game/ai/` — configurable minimax opponent
- `data/` — JSON card definitions, enemy CSV/INI files and match resources
- `assets/` — one shared artwork collection and project icons
- `docs/` — `GETTING_STARTED.md`, `API.md`, `CHANGELOG.md`, `index.md`
- `scripts/` — source packaging (`package-itch.py`) and versioned release scripts

## Code Standards

### GDScript
- Strong typing on signatures: `func create_card(name: String) -> Card`
- `snake_case` for vars/funcs, `PascalCase` for classes
- `##` doc comments on public APIs
- `@export` for designer-tunable properties
- `@tool` blocks must guard editor-only logic (the framework supports in-editor preview)

### Godot 4.x
- `class_name` for reusable types
- `@onready` for node references
- Signals over direct coupling
- `Curve` / `Resource` types for tunable configuration

### Framework Rules
- Put game-specific behavior in `game/`; subclass `CardContainer`, `Card`, or `CardFactory` where appropriate. Edit `core/` for shared behavior changes.
- Maintain JSON schema compatibility when extending card data
- `CardManager` stays the central orchestrator — containers and factories register through it
- Keep one board and one rule engine for offline AI and online play. The board uses `MatchSession` views and actions, never complete rule state.
- Offline AI must remain permanently available without a network connection or provider initialization.
- Isolate multiplayer services in providers under `game/multiplayer/`; do not add provider dependencies to `core/`, rules, AI or the board.
- Never send complete match state, internal card IDs, hidden identities or deck order to clients. Use filtered snapshots and opaque visible-card tokens.
- Preserve regression coverage for offline play and both player perspectives. When online providers are integrated, cover remote validation, privacy and interruption as well.

## Extension Patterns

### Custom Container
```gdscript
class_name MyContainer
extends CardContainer

func check_card_can_be_dropped(cards: Array) -> bool:
	return true  # game-specific rules

func on_card_move_done(card: Card) -> void:
	# post-movement hook (scoring, win check, etc.)
	pass
```

### Custom Card
```gdscript
class_name GameCard
extends Card

@export var power: int
@export var cost: int

func _ready():
	super._ready()
	# initialize from card_info
```

## Key Configuration

### CardManager
- `card_size` — default card dimensions
- `card_factory_scene` — assigned factory
- `debug_mode` — visualizes drop-zone sensors

### JsonCardFactory
- `card_asset_dir` — card image directory
- `card_info_dir` — JSON card definitions
- `back_image` — default card back

### Hand
- `hand_anchor` — `HandAnchor` enum controls fan alignment

### JSON Card Schema
```json
{
	"name": "club_2",
	"front_image": "cardClubs2.png",
	"suit": "club",
	"value": "2"
}
```

## Common Patterns

- **Movement**: `card.move(target_position, rotation_degrees)`; `moving_speed` controls animation; completion via `on_card_move_done()`
- **Undo/redo**: `move_cards()` records to `CardManager` history
- **Performance**: `factory.preload_card_data()`, `Pile.max_stack_display` for large stacks
- **Editor preview**: framework uses `@tool` across containers and factories — layout/preview updates live from the Inspector
- **Container parents**: `Pile`/`Hand` work as children of Godot `Container` nodes (use `global_position` for sensor math)

## Troubleshooting

- **Cards not appearing** — check `card_asset_dir` and image filenames match JSON `front_image`
- **JSON errors** — validate syntax and required fields (`name`, `front_image`)
- **Drag-and-drop dead** — confirm `enable_drop_zone = true` on the container
- **Sensor misalignment** — likely a `position` vs `global_position` issue when nested in a `Container`
- **Slow with large decks** — toggle `debug_mode`, then preload data and cap `max_stack_display`

## Validation Before Marking Work Done

- Run `game/board/main.tscn`, `tests/test_duel.gd` and `tests/test_duel_scene.gd`
- Run `tests/test_enemy_ai.gd` for enemy discovery, configuration validation and minimax regressions.
- Run `tests/test_decks.gd`, `tests/test_ui_layout.gd` and `tests/test_match_session.gd`
- Run `tests/test_multiplayer.gd` for the provider-independent lobby, protocol and shared online board.
- Run `python3 scripts/test-gdsync.py` for separate-process tests through the actual SDK. Offline entry must leave the `GDSync` autoload without a script or child controllers.
- Check the Godot editor for `@tool` errors (preview must not crash the editor)
- Confirm JSON-driven cards still load from `card_info_dir`

## Release Process

Full procedure in `scripts/README.md`.

1. Run `python3 scripts/package-itch.py` to build `release/OpenTCG.zip`.
2. Extract into a fresh directory, import in Godot and run the main scene and both tests.
3. Keep the original root and `core/LICENSE` notices and artwork credits.
4. Follow `release/README.md` for distribution; packaging does not publish anything.
