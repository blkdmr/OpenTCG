# Build with OpenTCG

Import `project.godot` in Godot 4.7+ and press F5. The entry scene is `res://game/board/main.tscn`. You are working on an editable project: change the supplied files directly.

The verified development baseline is Godot 4.7.2 stable. Offline AI uses the shared `MatchSession` without any network setup. The board consumes filtered views and submits opaque actions; keep rules in `MatchRules` and AI scheduling in the session. Lobby/host/client paths and the supplied GD-Sync adapter are implemented and tested with separate SDK processes. Configure the [GD-Sync project client keys](DEPENDENCIES.md#project-client-keys) to use the online button through the cloud service. The [implementation decision](adr/0004-gdsync-adoption.md) records the owner's release-review responsibility. See the [architecture](ARCHITECTURE.md) and [test commands](TESTING.md).

## 1. Change a card

Open `data/cards/soldier.json`, change its `title`, `cost` or `attack`, and run again. The factory reads every JSON file in `data/cards/` when a match starts.

To add a card, copy a definition to a new filename and give it a unique `name` matching that filename without `.json`. `copies` controls how many copies enter each player's deck. Keep `name` and `front_image`, which the shared factory requires.

The example rules support these fields:

| Field | Meaning |
| --- | --- |
| `name` | Unique card identifier, matching the JSON filename |
| `front_image` | Image filename relative to `assets/cards/` |
| `title` | Display name |
| `effect_text` | Optional rules text for the hover inspector |
| `flavour_text` | Optional narrative text for the hover inspector |
| `copies` | Copies in each player's deck |
| `type` | `resource`, `unit` or `spell` |
| `cost` | Energy cost for units and spells |
| `attack`, `health` | Unit stats |
| `damage` | Direct-damage spell amount |

These types and effects belong to the example in `game/match/match_rules.gd`. For a new effect, update legal actions and their resolution there, then adapt card presentation and AI evaluation as needed. The factory accepts additional JSON fields; it does not interpret their rules.

## 2. Replace artwork and card presentation

Put artwork in `assets/cards/` and set each definition's `front_image` to the corresponding filename. The front and back templates use the SVG files in `assets/src/`, cropped with `AtlasTexture` resources so the original square canvases remain editable. Illustrations are displayed separately inside the front frame. The guardian uses `../src/guardian.svg`; the other supplied French-card illustrations have no gameplay meaning in the duel.

Open `game/cards/battle_card.tscn` to change the card layout. Its script forwards selections to the board. The board's `_render()` in `game/board/main.gd` fills the name and cost at the top, attack at bottom left and current life at bottom right. Hovering a face-up card opens the right-hand inspector with its full text and current stats. The inspector closes when the pointer leaves the card; use the mouse wheel while hovering the card to scroll long descriptions.

Open `game/cards/card_factory.tscn` to change:

- `default_card_scene`: the scene used for each card.
- `card_asset_dir`: `res://assets/cards`.
- `card_info_dir`: `res://data/cards`.
- `back_image`: shared card back, using `assets/src/card-frame-back.svg`.

Use SVG files for custom artwork and set `front_image` to the SVG path relative to `assets/cards/`, for example `"../src/guardian.svg"`. The `.aseprite` originals are editable source files only; export changes as SVG before running the game. No Aseprite addon is required.

The project uses [BoldPixels Font by Yūki](https://yukipixels.itch.io/boldpixels), licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), from `assets/font/BoldPixels.ttf` as its default interface font, including card labels, titles, subtitles and buttons. Change `gui/theme/custom_font` in `project.godot` to replace it.

If you move data or artwork to another directory, update these properties. Keep the `.uid` and `.import` sidecars with their scripts and images; preferably move resources inside Godot so references update automatically.

## 3. Tune the starting game

Edit `data/match_config.tres` in the Inspector to change life, opening hand, hand limit, creature capacity and energy cap. The example scene has space for up to four creatures per side.

Each folder in `data/enemies/` defines an opponent through `deck.csv` and `behavior.ini`. Duplicate `data/enemies/normal/` (including `deck.csv.import`) into a new folder, change the name and description in its INI, then restart the game. The menu discovers valid folders in alphabetical folder order and initially selects Normal, or the first valid enemy if Normal is absent. Invalid enemies are excluded with a file-specific error; offline start is disabled with a visible message if none remain.

The CSV uses JSON definition IDs, rather than individual match-card IDs:

```csv
card_id,copies
resource,8
soldier,4
guardian,4
bolt,4
```

IDs must exist in `data/cards/`, appear once, and have positive integer quantities. The deck must contain at least `starting_hand + 1` cards. An invalid deck never silently becomes the starter deck.

```ini
[enemy]
name="Normal"
description="Balances board development and survival."

[search]
depth=4
node_budget=1024

[style]
unit_combat=0
spell_removal=0
direct_damage=0
board_development=0
```

All sections and fields above are required. Name and description must be nonempty strings, depth and budget positive integers, and style intensities integers from 0 to 100.

| Field | What it controls | Meaning of the Normal value |
| --- | --- | --- |
| `depth` | How far ahead a sequence can be explored | `4`: at most four actions, such as play a card, enter combat, attack, attack. This is not four turns. |
| `node_budget` | How much total search work one decision may use | `1024`: at most 1,024 simulated actions across all branches and iterative depths, rather than 1,024 actions in each branch. The budget can stop search before the requested depth is completed. |
| `unit_combat` | Preference for useful attacks against units | `0`: no additional preference. |
| `spell_removal` | Preference for useful spell damage against units | `0`: no additional preference. |
| `direct_damage` | Preference for damage to the opposing player, through attacks or spells | `0`: no additional preference. |
| `board_development` | Preference for useful unit deployment, excluding resources | `0`: no additional preference. |

Style intensities are independent: 0 adds no preference, 50 is medium, and 100 is strong. They do not need to sum to 100 and never forbid legal actions. All four fields are required; older INIs using only `[evaluation]` must migrate to `[style]`.

All enemies share a material evaluation: life × 5, board attack plus current health × 2, hand count × 1, maximum energy × 3, and available energy × 0.5, subtracting opposing material. Hand counts include unknown cards without inspecting their identities.

For each simulated AI action, useful gain is the positive material change after all costs and losses. Each action belongs to one style category. Phase changes, resource plays and opposing actions earn no style bonus. Gains accumulate separately along each search branch, capped at 10 per category. The leaf bonus is `0.5 × sum(intensity / 100 × capped_gain)`: at most 5 per category and 20 overall. A favorable style may accept a limited material sacrifice, but never overrides terminal wins or losses. Zero-effect spells, unfavorable trades and overkill earn no extra credit. An action without a bonus can still be part of a winning combination.

The offline opponent menu also includes six characters. All use the same starter deck; their difficulty determines search depth and budget.

| Character | Difficulty | unit_combat | spell_removal | direct_damage | board_development |
| --- | --- | ---: | ---: | ---: | ---: |
| Rook | Easy | 100 | 0 | 0 | 30 |
| Ember | Easy | 10 | 0 | 100 | 20 |
| Mira | Normal | 0 | 100 | 10 | 40 |
| Alder | Normal | 30 | 10 | 0 | 100 |
| Vex | Hard | 10 | 100 | 80 | 20 |
| Bastion | Hard | 100 | 20 | 10 | 100 |

Easy, Normal and Hard remain available as neutral opponents. Select a character from the opponent dropdown before starting an offline match.

To make search stronger, increase depth and give it enough budget to finish deeper iterations. Increasing depth alone may have no effect when the budget is already exhausted. Neither setting changes the evaluation preferences.

All enemies use `EnemyAI` minimax with alpha-beta pruning and iterative deepening. Easy uses depth 2 / 128 nodes, Normal 4 / 1024, and Hard 8 / 4096; their decks and neutral styles are identical. Depth counts individual actions, including phase changes and ending a turn. Consecutive actions by the same seat keep the same maximizing/minimizing role. The node budget counts all simulated actions across iterative depths per decision. Search uses the last completed depth; if even depth one is incomplete, it uses the best immediate action already evaluated. Ties follow stable action order. An immediate victory found at the root returns immediately; `completed_depth` may therefore remain zero. Visible forced losses take priority over style within the completed search; unexplored branches and hidden responses are not guaranteed.

Search copies the public observation and uses the real `MatchRules`. It sees the enemy's current hand and visible opposing units, but never guesses the player's hidden hand or either deck order. Future draws, including the enemy's, remain unknown and cannot be played in simulation. Counts, overdraw and deck-out still follow the rules. Limited depth and this public-board model mean the enemy only considers visible responses reached by its search, without predicting hidden spells or units.

Keep CSV files set to **Keep File (exported as is)** in Godot's Import dock, rather than importing them as translations. The supplied `deck.csv.import` sidecars configure this. Windows and Linux export filters include enemy CSV and INI files as raw data; new enemy folders use the same filters.

The main scene uses `match_seed = 0` for a fresh random AI match; set a nonzero value to reproduce the deal and opening dice. The higher die determines the first player in both modes. `computer_delay` controls AI presentation timing. See [the game guide](../game/README.md) for all example controls and rules.

## 4. Build your own rules and table

The existing files are the starting implementation:

| Responsibility | File |
| --- | --- |
| Logical card instances, player zones and phase | `game/match/match_state.gd` |
| Deck construction, legal actions and action resolution | `game/match/match_rules.gd` |
| Common UI/AI action entrypoint and signals | `game/match/turn_manager.gd` |
| Table layout and UI | `game/board/main.tscn` |
| Selection, rendering and AI scheduling | `game/board/main.gd` |
| Game-specific drop validation | `game/board/duel_zone.gd` and `turn_hand.gd` |

For a different ruleset, replace the relevant logic in `game/` and update its tests. Keep rules and state independent of scenes so legal actions can be tested without rendering. The board displays state and submits actions; it should not separately calculate costs or damage.

The shared components in `core/` provide cards, hands, piles, dragging, animation, factories and movement history. They contain no duel rules. Use them to compose your new table. Put game-specific behavior in `game/`, subclassing `Card`, `CardContainer` or `CardFactory` when useful. Edit `core/` when changing the shared behavior itself.

When adding hands or piles, place `CardManager` above them in scene-tree order, assign its `card_factory_scene`, and configure `card_size`. Containers can sit under UI layout nodes; they do not have to be direct children of the manager. Use the existing hand and pile scenes for their default curves and settings. See [the API](API.md) for component properties and hooks.

## 5. Check the result

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/test_duel.gd
godot --headless --path . --script res://tests/test_duel_scene.gd
```

Then run F5 in the editor. Verify card faces, selections, valid and invalid drops, an AI turn and restarting a match. Check the editor output for errors from `@tool` previews. If cards do not load, check the factory paths, required JSON fields and artwork filenames first.

To distribute the project, run `python3 scripts/package-itch.py` and test the ZIP from a fresh extraction. See [packaging instructions](../scripts/README.md).
