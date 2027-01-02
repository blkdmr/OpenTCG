# Testing and verification

Use Godot **4.7.2 stable**. No external test framework is added.

## Import and regressions

```bash
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 120 client/board/main.tscn
godot --headless --path . --script tests/test_enemy_ai.gd
godot --headless --path . --script tests/test_duel.gd
godot --headless --path . --script tests/test_effects.gd
godot --headless --path . --script tests/test_duel_scene.gd
godot --headless --path . --script tests/test_decks.gd
godot --headless --path . --script tests/test_ui_layout.gd
godot --headless --path . --script tests/test_match_session.gd
godot --headless --path . --script tests/test_multiplayer.gd
godot --headless --path . --script tests/test_modules.gd
godot --headless --path . --script tests/test_server.gd
godot --headless --path . --script tests/test_profile.gd
```

Import fresh checkouts before running scripts so global types and artwork are registered. Runners print completion markers and exit nonzero on failed checks. Also reject `SCRIPT ERROR`, `Parse Error` and `ERROR:` in logs: Godot may return zero after script failures. Use process timeouts for asynchronous tests.

The enemy runner covers configuration validation/discovery, tactical minimax, consecutive actions by both seats, determinism, budgets, style tuning, useful-result scoring, optional priorities and phases, agreement with an exhaustive search and unknown draws/overdraw/deck-out. The effects runner covers card validation, every keyword and effect, death chains, ties, views and random games with the whole catalog. The rules, session/privacy and multiplayer runners cover gameplay and authority with no configured cloud keys. Scene/deck/layout runners preserve input, focus, layout, JSON loading, deck editing, inspectors, graveyards, configurable enemies, delay, pause, surrender, restart and menu lifecycle. Privacy tests cover both seats, hidden zones, tokens, snapshots and malformed data. The multiplayer runner drives the server core over a simulated transport: both seats, duplicates, stale and malformed messages, acknowledgement, resynchronization, disconnection, turn limit, admission, flooding, queue, rooms, lobby and board. The server runner starts one server process and two clients, and plays complete matches over real local WebSockets, from the queue and from a room. It uses port 17777.

## AI arena

`tests/ai_arena.gd` is a manual tool, not a regression. It plays opponents against each other from both seats, with fixed seeds, and prints wins, decision times and play style:

```bash
godot --headless --path . --script tests/ai_arena.gd -- a=hard b=normal games=100
```

`script_a` or `script_b` selects another AI script with the same constructor, for example a saved earlier version. Run at least 100 matches before trusting a difference, and measure times with nothing else running.

## Server with accounts

`tests/test_nakama.gd` checks the account provider and both server parts of `modules/profile/` against a running Nakama. It is not part of the regressions: start the services first with `server/dev.tscn`. `tests/test_profile.gd` covers the account screen with an in-memory provider. For a manual check of the whole chain, register two accounts in two copies of the game and finish a match: **Account** shows the result.

## Modules

`test_modules.gd` covers the folder map, rejected manifests, each missing part, side-by-side copies, matches with a replaced AI and replaced rules, illegal AI choices, server parts, the dependencies allowed between `core/`, `shared/`, `client/` and `server/`, menu entries, screen lifecycle and replacing decks. It also fails if a supplied module declares a `class_name` or names `res://modules/`.

## Editor and manual checks

Headless editor loading checks `@tool` scripts and scene initialization. Run the graphical editor to inspect previews, resizing, artwork, actual mouse dragging, inspector/graveyards and both menu modes. Check local online menus keep receiving opponent updates. Reconnection is not supported.

## Desktop builds

`export_presets.cfg` has the game presets `OpenTCG` (Windows) and `Linux`, and `Server` (Linux). The game presets include JSON, raw enemy CSV/INI data, module manifests and map, the root/core license and credits, and exclude `server/` folders. The server preset excludes `client/`, `core/`, addons and textures.

Install matching official engine/templates with `python3 scripts/setup-godot.py`; the helper verifies published SHA-256 metadata.

```bash
mkdir -p build/linux build/windows
godot --headless --path . --export-release Linux build/linux/OpenTCG.x86_64
godot --headless --path . --export-release OpenTCG build/windows/OpenTCG.exe
godot --headless --path . --export-release Server build/server/opentcg-server.x86_64
build/linux/OpenTCG.x86_64 --headless --quit-after 120
build/server/opentcg-server.x86_64 --headless   # prints the port, stop it with Ctrl+C
```

Both native builds are generated locally; the Linux executable starts successfully. Windows execution and a Windows/Linux cross-network match remain unverified.

## Source packaging

Run the regressions in the repository before packaging. Run `python3 scripts/package-itch.py`, extract `release/OpenTCG.zip` to a new directory, import and run the main scene there. The archive includes the editable game, presets, notices, the server with its container files, plus the user guide (`docs/guide/`). Its project-root `README.md` must match the repository's `RELEASE.md`. Verify that the rest of `docs/`, `scripts/` (except `setup-godot.py`), `tests/`, every addon except the Nakama SDK, `.env` files, Godot caches and generated native builds are absent. Offline play and the server must both start there.

## Troubleshooting

- Missing types/artwork: import the fresh project first. A first import may report the custom font cache before importing it; reopening the editor must clear the error. Persistent asset/script failures fail verification.
- `test_server.gd` reports "no result": another process may hold port 17777.
