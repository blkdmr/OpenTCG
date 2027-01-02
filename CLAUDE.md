# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

For any game-development task, load the `router` skill first and follow the skill it points to.

## Language

Always write all file content in English, including UI text, documentation, code, identifiers, comments, test messages and configuration descriptions. This project is intended for public, international use.

## Project

OpenTCG is an MIT-licensed Godot framework for 2D trading card games, built on Card Framework 1.4.0. It ships a playable duel with AI, and one-on-one online play on a headless match server, which users edit directly. The baseline is Godot 4.7.2 stable, GDScript only, with no external test framework.

## Commands

```bash
# Import (required on a fresh checkout before running scripts)
godot --headless --path . --editor --quit

# Run the game, or smoke-test the main scene headless
godot --path .
godot --headless --path . --quit-after 120 client/board/main.tscn

# Run the match server (port 7777, or OPENTCG_PORT)
godot --headless --path . server/main.tscn
# The same, after starting Nakama and PostgreSQL with podman-compose
godot --headless --path . server/dev.tscn

# Run one test
godot --headless --path . --script tests/test_duel.gd

# Run all regressions
for t in enemy_ai duel effects duel_scene decks ui_layout match_session multiplayer modules server profile; do
  godot --headless --path . --script "tests/test_$t.gd"
done

# Native builds (preset "OpenTCG" is Windows, "Server" the match server for Linux)
mkdir -p build/linux build/windows build/server
godot --headless --path . --export-release Linux build/linux/OpenTCG.x86_64
godot --headless --path . --export-release OpenTCG build/windows/OpenTCG.exe
godot --headless --path . --export-release Server build/server/opentcg-server.x86_64

# Source package: release/OpenTCG.zip
python3 scripts/package-itch.py
# One module: release/<id>-<version>.zip
python3 scripts/package-module.py enemy_ai
```

- Godot can exit 0 after script failures. Also check logs for `SCRIPT ERROR`, `Parse Error` and `ERROR:`, and use a process timeout.
- There is no linter or test CI (the only GitHub workflow publishes the site). Headless editor import is the check for parse and `@tool` errors.
- `tests/test_server.gd` starts its own server and client processes on port 17777. `tests/test_nakama.gd` is not a regression: it needs the Nakama of `modules/profile/server/docker-compose.yml`.

## Architecture

One project builds two programs. `tests/test_modules.gd` enforces which folder may use which:

- `core/`: shared card components (`CardManager` orchestrates containers, factories and move history). Depends on no other folder, nor on `data/` or the supplied artwork.
- `shared/`: match state, protocol, turn flow and the contracts used by both sides. Depends on nothing else.
- `client/`: board, cards, menus, `MatchSession` and the client contracts. Uses `core/` and `shared/`. Game-specific behavior belongs here, usually by subclassing `CardContainer`, `Card` or `CardFactory`.
- `server/`: the match server and the server contracts. Uses `shared/` only.

One board and one rule engine serve both offline AI and online play:

```
Offline:  Board (client/board/main.gd) -> MatchSession (OFFLINE_AI) -> TurnManager -> RulesEngine -> MatchState
Online:   Board -> MatchSession (ONLINE_CLIENT) -> MultiplayerProvider
            => ServerTransport -> GameServer -> ServerMatch -> TurnManager -> RulesEngine -> MatchState
```

- The board reads `session.view`, `available_actions` and `input_enabled`, and submits actions from the view. It never reads complete rule state.
- `MatchProtocol` builds each player's filtered view and encodes messages. Visible cards get opaque tokens, translated back to internal IDs on the authority.
- A client holds a snapshot and at most one pending request. Only offline sessions and `ServerMatch` own a `TurnManager`.
- `EnemyAI` (`modules/enemy_ai/`) is a deterministic minimax that receives an observation and the legal actions, not hidden cards.
- `MultiplayerProvider` (client) and `ServerTransport` (server) are the two ends of the connection. The online module supplies WebSocket ones, and `tests/simulated_*.gd` the test ones.
- `AccountsServerModule` is the only way to player data: `verify`, `read` and an atomic `update`. Without an accounts module, players are guests.

Rules, enemy AI, decks, online play and accounts are replaceable folders in `modules/`. `ModuleRegistry` reads `modules/modules.cfg` (slot to folder, default `res://modules/<slot>`), then each folder's `module.cfg`, and loads an entry script that implements a contract: `entry` in the game (`ClientModules`), `server_entry` on the server (`ServerModules`). Folders with `slot="extra"` are always loaded and limited to `ModuleContext` or `ServerContext`.

`modules/profile/` is the accounts module (login, cloud decks, results), enabled by default: online play then needs a login and a running Nakama. Its GDScript server part is in `server/`, and the TypeScript that runs in Nakama in `server/nakama/`. Disabling the `accounts` line in `modules/modules.cfg` gives guests. Run `tests/test_profile.gd` when changing the contracts or contexts.

Data drives content: cards in `data/cards/*.json`, match limits in `data/match_config.tres`, and one folder per opponent in `data/enemies/` (`deck.csv` and `behavior.ini`, discovered automatically). When duplicating an enemy folder, copy `deck.csv.import` too. Player decks are handled by `modules/decks/` and saved under `user://`.

Card JSON uses `name`, `title`, `type` (for example `unit` or `spell`), `cost`, `copies`, `attack` and `health` or `damage`, `keywords`, `effects`, `effect_text`, `flavour_text` and `front_image`. See `data/cards/soldier.json` and, for the keywords and effects, `docs/guide/cards.md` and `modules/rules/card_effects.gd`. A new property has no effect until rules, legal actions and presentation handle it.

## Developing modules

When asked for a new AI, rule set, online service, deck system or optional feature, build it as a module, not as an edit to `client/`, `server/` or `shared/` or to the supplied module, unless the user asks to change the supplied one. `docs/guide/modules.md` has the full format and examples.

1. **Choose the slot.** Another version of an existing part uses `rules`, `enemy_ai`, `online`, `decks` or `accounts`. Something additional uses `extra`.
2. **Create the folder** `modules/<slot>_<variant>/` (for example `modules/enemy_ai_improved/`), or `modules/<name>/` for an extra. Starting from a copy of the supplied folder is fine: leave out its `.uid` files.
3. **Write `module.cfg`** with a unique `id`, `name`, `version`, `slot`, `api_version=2`, `entry` and `requires` (files that must exist, such as an SDK in `addons/`). A module that also runs on the server adds `server_entry`, and `server_requires` or `server_services` (containers for `server/dev.tscn`) if needed, with the scripts in its `server/` folder.
4. **Write the entry script**, extending the class of the slot:

   | Slot | Client entry extends | Provides | Server entry extends | Provides |
   | --- | --- | --- | --- | --- |
   | `rules` | `RulesModule` | `create_rules()` -> `RulesEngine` | `RulesModule` | the same script |
   | `enemy_ai` | `EnemyAIModule` | `discover()` -> `Opponent` objects; simulate only with the `create_rules` it receives | none | |
   | `online` | `OnlineModule` | `create_provider()` -> `MultiplayerProvider`, `create_lobby()` -> `OnlineLobby` | `OnlineServerModule` | `create_transport()`, `create_matchmaker()` |
   | `decks` | `DecksModule` | `create_library()` -> `DeckStore`, `create_editor()` -> `DeckEditor` | `DecksServerModule` | `create_library()` |
   | `accounts` | `AccountsModule` | `session_token()` | `AccountsServerModule` | `verify()`, `read()`, `update()` |
   | `extra` | `GameModule` | `setup(context)`; act only through `ModuleContext` | `ServerModule` | `setup(context)`; act only through `ServerContext` |

5. **Select it** by changing its line in `modules/modules.cfg`. Extras need no line. Leave the map on the supplied modules unless the user wants the new one as default.
6. **Test it**: add `tests/test_<module>.gd`, and run the regressions. `test_modules.gd` checks the file conventions of everything in `modules/`. Also play a match with the module selected.
7. **Package it** with `python3 scripts/package-module.py <folder>`.

- A rules module keeps two players, the existing zones, card types, action shapes and `main`/`combat` phases. Anything beyond that also needs `MatchState`, `MatchProtocol` and the board: tell the user before widening the scope.
- Raise `version` in `module.cfg` on every behavior change. For rules it is part of the compatibility check at login.
- If a module needs something the contract lacks, extend the contract in `client/modules/`, `server/modules/` or `shared/modules/` and update the supplied modules, tests and guide. Raise `ModuleRegistry.API_VERSION`, and `api_version` in every manifest, if existing modules would break.
- Opponents (`data/enemies/`) and cards (`data/cards/`) are shared data, not part of a module.
- `scripts/package-itch.py` and `scripts/create-release.sh` ship every folder in `modules/`, and only the Nakama SDK from `addons/`. Add data files it reads at runtime to `include_filter` in both export presets.

## Constraints

- Offline AI must keep working with no network, server, SDK, online module or provider initialization.
- `core/`, `client/`, `server/` and `shared/` never name a file in `modules/`, and a module never names another module: use the contracts. Files inside a module declare no `class_name` and refer to each other with relative paths (also in `.tscn`, without `uid`), so two versions can be installed side by side.
- Modules must not contact a network until the player asks.
- Only the server writes player data and decides online matches; never move that authority to the client. Change currencies and objects with `AccountsServerModule.update()`, under an ID that makes a retry harmless.
- The server must refuse to start when an installed module fails to load, and never fall back to guests.
- Validate every message from a client in `MatchProtocol` before using it. Never log tokens, keys or passwords.
- Never copy code from Card Combat Engine (AGPL-3.0 or commercial), nor names, texts or artwork from existing games. See `docs/adr/0006-card-effects.md`.
- Keep transport dependencies inside `modules/online/`, and the backend (Nakama) inside the accounts module.
- Never send clients complete match state, internal card IDs, hidden identities or deck order.
- Keep regression coverage for offline play and both player perspectives. Changes to online play also need coverage of remote validation, privacy and interruption.
- Git ignores `addons/`, except the unmodified Nakama SDK used by `modules/profile/`. Secrets such as the Nakama HTTP key come from the environment or an ignored `.env`, never from commits, logs, client builds or archives.

## Release

Procedure in `scripts/README.md`. Run the regressions, package, then import the extracted archive in a fresh directory and run the main scene. The archive includes the user guide (`docs/guide/`) and excludes the rest of `docs/`, `scripts/` (except `setup-godot.py`, used by `server/Dockerfile`), `tests/` and the rest of `addons/`, and uses `RELEASE.md` as its `README.md`. Keep the root and `core/LICENSE` notices and the artwork and font credits. Packaging does not publish anything.

`site/` is the static website, deployed to GitHub Pages on every push to `main`.

## More documentation

The user guide is `docs/guide/` (plain Markdown, read on GitHub or in an editor, with no site generator; list new pages in `docs/guide/index.md`). Update it when behavior changes. Contributor notes: `docs/ARCHITECTURE.md`, `docs/TESTING.md` and `docs/MULTIPLAYER.md`.
