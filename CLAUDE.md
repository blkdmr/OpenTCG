# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

For any game-development task, load the `router` skill first and follow the skill it points to.

## Language

Always write all file content in English, including UI text, documentation, code, identifiers, comments, test messages and configuration descriptions. This project is intended for public, international use.

## Project

OpenTCG is an MIT-licensed Godot framework for 2D trading card games, built on Card Framework 1.4.0. It ships a playable duel with AI and one-on-one online play, which users edit directly. The baseline is Godot 4.7.2 stable, GDScript only, with no external test framework.

## Commands

```bash
# Import (required on a fresh checkout before running scripts)
godot --headless --path . --editor --quit

# Run the game, or smoke-test the main scene headless
godot --path .
godot --headless --path . --quit-after 120 game/board/main.tscn

# Run one test
godot --headless --path . --script tests/test_duel.gd

# Run all regressions
for t in enemy_ai duel effects duel_scene decks ui_layout match_session multiplayer modules; do
  godot --headless --path . --script "tests/test_$t.gd"
done

# Native builds (preset "OpenTCG" is Windows)
mkdir -p build/linux build/windows
godot --headless --path . --export-release Linux build/linux/OpenTCG.x86_64
godot --headless --path . --export-release OpenTCG build/windows/OpenTCG.exe

# Source package: release/OpenTCG.zip
python3 scripts/package-itch.py
# One module: release/<id>-<version>.zip
python3 scripts/package-module.py enemy_ai
```

- Godot can exit 0 after script failures. Also check logs for `SCRIPT ERROR`, `Parse Error` and `ERROR:`, and use a process timeout.
- There is no linter or test CI (the only GitHub workflow publishes the site). Headless editor import is the check for parse and `@tool` errors.
- `tests/test_gdsync.gd` cannot run on its own. It needs `scripts/test-gdsync.py`, which is referenced by `docs/TESTING.md` but is not in the repository.

## Architecture

`core/` holds the shared card components (`CardManager` orchestrates containers, factories and move history) and must not depend on `game/`, `modules/`, `data/` or the supplied artwork. Game-specific behavior belongs in `game/`, usually by subclassing `CardContainer`, `Card` or `CardFactory`.

One board and one rule engine serve both offline AI and online play:

```
Board (game/board/main.gd)
  -> MatchSession        roles: OFFLINE_AI, ONLINE_HOST, ONLINE_CLIENT
  -> TurnManager         single validator for human, AI and remote actions
  -> RulesEngine -> MatchState       (no scene references)
```

- The board reads `session.view`, `available_actions` and `input_enabled`, and submits actions from the view. It never reads complete rule state.
- `MatchProtocol` builds each player's filtered view and encodes messages. Visible cards get opaque tokens, translated back to internal IDs on the authority.
- Only offline and host sessions own a `TurnManager`. A client holds a snapshot and at most one pending request.
- `EnemyAI` (`modules/enemy_ai/`) is a deterministic minimax that receives an observation and the legal actions, not hidden cards.
- `MultiplayerProvider` is the transport contract; `GDSyncProvider` is the production one and `tests/simulated_provider.gd` the test one.
- The `GDSync` autoload is an empty node until the player goes online, when the provider attaches the SDK script; it is inert again on leaving.

Rules, enemy AI, decks and online play are replaceable folders in `modules/`. `ModuleRegistry` reads `modules/modules.cfg` (slot to folder, default `res://modules/<slot>`), then each folder's `module.cfg`, and loads an entry script that implements a contract from `game/modules/`. Folders with `slot="extra"` are always loaded and limited to `ModuleContext`; `modules/profile/` (accounts, cloud decks) is one. It is a separate Git repository (https://github.com/blkdmr/opentcg-profile), ignored here, with its Nakama server module in `server/` and its tests in `tests/`: commit its changes there, and run `modules/profile/tests/test_profile.gd` when changing the contracts or `ModuleContext`.

Data drives content: cards in `data/cards/*.json`, match limits in `data/match_config.tres`, and one folder per opponent in `data/enemies/` (`deck.csv` and `behavior.ini`, discovered automatically). When duplicating an enemy folder, copy `deck.csv.import` too. Player decks are handled by `modules/decks/` and saved under `user://`.

Card JSON uses `name`, `title`, `type` (for example `unit` or `spell`), `cost`, `copies`, `attack` and `health` or `damage`, `keywords`, `effects`, `effect_text`, `flavour_text` and `front_image`. See `data/cards/soldier.json` and, for the keywords and effects, `docs/guide/cards.md` and `modules/rules/card_effects.gd`. A new property has no effect until rules, legal actions and presentation handle it.

## Developing modules

When asked for a new AI, rule set, online service, deck system or optional feature, build it as a module, not as an edit to `game/` or to the supplied module, unless the user asks to change the supplied one. `docs/guide/modules.md` has the full format and examples.

1. **Choose the slot.** Another version of an existing part uses `rules`, `enemy_ai`, `online` or `decks`. Something additional uses `extra`.
2. **Create the folder** `modules/<slot>_<variant>/` (for example `modules/enemy_ai_improved/`), or `modules/<name>/` for an extra. Starting from a copy of the supplied folder is fine: leave out its `.uid` files.
3. **Write `module.cfg`** with a unique `id`, `name`, `version`, `slot`, `api_version=1`, `entry` and `requires` (files that must exist, such as an SDK in `addons/`).
4. **Write the entry script**, extending the class of the slot:

   | Slot | Entry extends | Provides |
   | --- | --- | --- |
   | `rules` | `RulesModule` | `create_rules()` -> `RulesEngine` |
   | `enemy_ai` | `EnemyAIModule` | `discover()` -> `Opponent` objects; simulate only with the `create_rules` it receives |
   | `online` | `OnlineModule` | `create_provider()` -> `MultiplayerProvider`, `create_lobby()` -> `OnlineLobby` |
   | `decks` | `DecksModule` | `create_library()` -> `DeckStore`, `create_editor()` -> `DeckEditor` |
   | `extra` | `GameModule` | `setup(context)`; act only through `ModuleContext` |

5. **Select it** by changing its line in `modules/modules.cfg`. Extras need no line. Leave the map on the supplied modules unless the user wants the new one as default.
6. **Test it**: add `tests/test_<module>.gd`, and run the regressions. `test_modules.gd` checks the file conventions of everything in `modules/`. Also play a match with the module selected.
7. **Package it** with `python3 scripts/package-module.py <folder>`.

- A rules module keeps two players, the existing zones, card types, action shapes and `main`/`combat` phases. Anything beyond that also needs `MatchState`, `MatchProtocol` and the board: tell the user before widening the scope.
- Raise `version` in `module.cfg` on every behavior change. For rules it is part of the lobby compatibility check.
- If a module needs something the contract lacks, extend the contract in `game/modules/` and update the supplied modules, tests and guide. Raise `ModuleRegistry.API_VERSION`, and `api_version` in every manifest, if existing modules would break.
- Opponents (`data/enemies/`) and cards (`data/cards/`) are shared data, not part of a module.
- `scripts/package-itch.py` and `scripts/create-release.sh` ship every folder in `modules/` except `profile`. Exclude a new module there, and in `.gitignore`, if it has its own repository; its tests then go in its own `tests/` folder. Add data files it reads at runtime to `include_filter` in both export presets.

## Constraints

- Offline AI must keep working with no network, keys, SDK, online module or provider initialization.
- `core/` and `game/` never name a file in `modules/`, and a module never names another module: use the contracts. Files inside a module declare no `class_name` and refer to each other with relative paths (also in `.tscn`, without `uid`), so two versions can be installed side by side.
- Modules must not contact a network until the player asks.
- Only the server module writes player data; never move that authority to the client.
- Never copy code from Card Combat Engine (AGPL-3.0 or commercial), nor names, texts or artwork from existing games. See `docs/adr/0006-card-effects.md`.
- Keep provider dependencies inside `modules/online/`, never in `core/`, rules, AI or the board.
- Never send clients complete match state, internal card IDs, hidden identities or deck order.
- Keep regression coverage for offline play and both player perspectives. Changes to online play also need coverage of remote validation, privacy and interruption.
- GD-Sync 1.0.2 lives in `addons/GD-Sync/`, which Git ignores, as it does everything in `addons/`. Keep its editor plugin disabled: it replaces the lazy autoload. It carries patches documented in `docs/DEPENDENCIES.md`.
- Never put GD-Sync keys (`addons/GD-Sync/keys.cfg`) in commits, logs, `project.godot` or source archives.

## Release

Procedure in `scripts/README.md`. Run the regressions, package, then import the extracted archive in a fresh directory and run the main scene. The archive includes the user guide (`docs/guide/`) and excludes the rest of `docs/`, `scripts/`, `tests/`, `addons/` and `modules/profile/`, and uses `RELEASE.md` as its `README.md`. Keep the root and `core/LICENSE` notices and the artwork and font credits. Packaging does not publish anything.

`site/` is the static website, deployed to GitHub Pages on every push to `main`.

## More documentation

The user guide is `docs/guide/` (plain Markdown, read on GitHub or in an editor, with no site generator; list new pages in `docs/guide/index.md`). Update it when behavior changes. Contributor notes: `docs/ARCHITECTURE.md`, `docs/TESTING.md` and `docs/MULTIPLAYER.md`.
