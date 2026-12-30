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
for t in enemy_ai duel duel_scene decks ui_layout match_session multiplayer; do
  godot --headless --path . --script "tests/test_$t.gd"
done

# Native builds (preset "OpenTCG" is Windows)
mkdir -p build/linux build/windows
godot --headless --path . --export-release Linux build/linux/OpenTCG.x86_64
godot --headless --path . --export-release OpenTCG build/windows/OpenTCG.exe

# Source package: release/OpenTCG.zip
python3 scripts/package-itch.py
```

- Godot can exit 0 after script failures. Also check logs for `SCRIPT ERROR`, `Parse Error` and `ERROR:`, and use a process timeout.
- There is no linter or test CI (the only GitHub workflow publishes the site). Headless editor import is the check for parse and `@tool` errors.
- `tests/test_gdsync.gd` cannot run on its own. It needs `scripts/test-gdsync.py`, which is referenced by `docs/TESTING.md` but is not in the repository.

## Architecture

`core/` holds the shared card components (`CardManager` orchestrates containers, factories and move history) and must not depend on `game/`, `data/` or the supplied artwork. Game-specific behavior belongs in `game/`, usually by subclassing `CardContainer`, `Card` or `CardFactory`.

One board and one rule engine serve both offline AI and online play:

```
Board (game/board/main.gd)
  -> MatchSession        roles: OFFLINE_AI, ONLINE_HOST, ONLINE_CLIENT
  -> TurnManager         single validator for human, AI and remote actions
  -> MatchRules -> MatchState        (no scene references)
```

- The board reads `session.view`, `available_actions` and `input_enabled`, and submits actions from the view. It never reads complete rule state.
- `MatchProtocol` builds each player's filtered view and encodes messages. Visible cards get opaque tokens, translated back to internal IDs on the authority.
- Only offline and host sessions own a `TurnManager`. A client holds a snapshot and at most one pending request.
- `EnemyAI` (`game/ai/`) is a deterministic minimax that receives an observation and the legal actions, not hidden cards.
- `MultiplayerProvider` is the transport contract; `GDSyncProvider` is the production one and `tests/simulated_provider.gd` the test one.
- The `GDSync` autoload is an empty node until the player goes online, when the provider attaches the SDK script; it is inert again on leaving.

Data drives content: cards in `data/cards/*.json`, match limits in `data/match_config.tres`, and one folder per opponent in `data/enemies/` (`deck.csv` and `behavior.ini`, discovered automatically). When duplicating an enemy folder, copy `deck.csv.import` too. Player decks are handled by `game/decks/` and saved under `user://`.

Card JSON uses `name`, `title`, `type` (for example `unit` or `spell`), `cost`, `copies`, `attack` and `health` or `damage`, `effect_text`, `flavour_text` and `front_image`. See `data/cards/soldier.json`. A new property has no effect until rules, legal actions and presentation handle it.

## Constraints

- Offline AI must keep working with no network, keys, addon or provider initialization.
- Keep provider dependencies inside `game/multiplayer/`, never in `core/`, rules, AI or the board.
- Never send clients complete match state, internal card IDs, hidden identities or deck order.
- Keep regression coverage for offline play and both player perspectives. Changes to online play also need coverage of remote validation, privacy and interruption.
- GD-Sync 1.0.2 lives in `addons/GD-Sync/`, which Git ignores. Keep its editor plugin disabled: it replaces the lazy autoload. It carries patches documented in `docs/DEPENDENCIES.md`.
- Never put GD-Sync keys (`addons/GD-Sync/keys.cfg`) in commits, logs, `project.godot` or source archives.

## Release

Procedure in `scripts/README.md`. Run the regressions, package, then import the extracted archive in a fresh directory and run the main scene. The archive includes the user guide (`docs/guide/`, `zensical.toml`) and excludes the rest of `docs/`, `scripts/`, `tests/` and `addons/`, and uses `RELEASE.md` as its `README.md`. Keep the root and `core/LICENSE` notices and the artwork and font credits. Packaging does not publish anything.

`site/` is the static website, deployed to GitHub Pages on every push to `main`.

## More documentation

The user guide is `docs/guide/` (Markdown, built locally by readers into `docs/site/` with Zensical and `zensical.toml`, never published; `uvx --from zensical==0.1.8 zensical build --strict`). Update it when behavior changes. Contributor notes: `docs/ARCHITECTURE.md`, `docs/TESTING.md` and `docs/MULTIPLAYER.md`.
