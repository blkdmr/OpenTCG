# Testing and verification

Use Godot **4.7.2 stable**. No external test framework is added.

## Import and regressions

```bash
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 120 game/board/main.tscn
godot --headless --path . --script tests/test_enemy_ai.gd
godot --headless --path . --script tests/test_duel.gd
godot --headless --path . --script tests/test_effects.gd
godot --headless --path . --script tests/test_duel_scene.gd
godot --headless --path . --script tests/test_decks.gd
godot --headless --path . --script tests/test_ui_layout.gd
godot --headless --path . --script tests/test_match_session.gd
godot --headless --path . --script tests/test_multiplayer.gd
godot --headless --path . --script tests/test_modules.gd
```

Import fresh checkouts before running scripts so global types and artwork are registered. Runners print completion markers and exit nonzero on failed checks. Also reject `SCRIPT ERROR`, `Parse Error` and `ERROR:` in logs: Godot may return zero after script failures. Use process timeouts for asynchronous tests.

The enemy runner covers configuration validation/discovery, tactical minimax, consecutive actions by both seats, determinism, budgets, style tuning, useful-result scoring, optional priorities and phases, agreement with an exhaustive search and unknown draws/overdraw/deck-out. The effects runner covers card validation, every keyword and effect, death chains, ties, views and random games with the whole catalog. The rules, session/privacy and multiplayer runners cover gameplay and authority with no configured cloud keys. Scene/deck/layout runners preserve input, focus, layout, JSON loading, deck editing, inspectors, graveyards, configurable enemies, delay, pause, surrender, restart and menu lifecycle. Privacy tests cover both seats, hidden zones, tokens, snapshots and malformed data. The simulated provider covers duplicates, stale requests, one pending request, initial acknowledgement, 15+15 second resynchronization/interruption, compatibility, Ready, codes and equivalent rule transitions. The real adapter's missing-configuration path also preserves the inert offline runtime.

## AI arena

`tests/ai_arena.gd` is a manual tool, not a regression. It plays opponents against each other from both seats, with fixed seeds, and prints wins, decision times and play style:

```bash
godot --headless --path . --script tests/ai_arena.gd -- a=hard b=normal games=100
```

`script_a` or `script_b` selects another AI script with the same constructor, for example a saved earlier version. Run at least 100 matches before trusting a difference, and measure times with nothing else running.

## Real SDK processes

```bash
python3 scripts/test-gdsync.py --godot /usr/local/bin/godot
```

The helper starts separate Godot processes with `tests/test_gdsync.gd` and the real supplied SDK's local transport. It tests a complete match, guest surrender, disconnection and a third participant refused after admission closes. It checks SDK sender IDs, targeted application bytes, stable endpoint paths, shared results/revisions, the board and AI → SDK → AI. It verifies the autoload has no script/controllers before entering online and after leaving. Local testing supplies explicit dummy keys only inside those test processes; no cloud requests are made.

To test the actual relay, configure the [project client keys](DEPENDENCIES.md#project-client-keys) and run:

```bash
python3 scripts/test-gdsync.py --godot /usr/local/bin/godot --cloud
```

Cloud relay, dashboard quota and different-network Windows/Linux tests were not performed without the owner's configured service environment. A local SDK test is not a cloud test. Sample received application-byte totals are recorded in DEPENDENCIES.md; they exclude wire overhead and relay accounting.

## Modules

`test_modules.gd` covers the folder map, rejected manifests, each missing part, side-by-side copies, matches with a replaced AI and replaced rules, illegal AI choices, menu entries, screen lifecycle and replacing decks. It also fails if a supplied module declares a `class_name` or names `res://modules/`.

The profile module keeps its tests in its own repository, [opentcg-profile](https://github.com/blkdmr/opentcg-profile).

## Editor and manual checks

Headless editor loading checks `@tool` scripts and scene initialization. Run the graphical editor to inspect previews, resizing, artwork, actual mouse dragging, inspector/graveyards and both menu modes. Check local online menus keep receiving opponent updates. Friendly host authority allows the host to inspect both hands; reconnection and host migration are not supported.

## Desktop builds

`export_presets.cfg` preserves the Windows `OpenTCG` preset and adds `Linux`. Both include JSON, raw enemy CSV/INI data, module manifests and map, the root/core license, credits and GD-Sync's license. A deliberately configured local SDK `keys.cfg` is included in native exports but never in source archives.

Install matching official engine/templates with `python3 scripts/setup-godot.py`; the helper verifies published SHA-256 metadata.

```bash
mkdir -p build/linux build/windows
godot --headless --path . --export-release Linux build/linux/OpenTCG.x86_64
godot --headless --path . --export-release OpenTCG build/windows/OpenTCG.exe
build/linux/OpenTCG.x86_64 --headless --quit-after 120
```

Both native builds are generated locally; the Linux executable starts successfully. Windows execution and a Windows/Linux cross-network match remain unverified. Official release templates reject `--path` overrides, so the source-script SDK helper targets the editor executable; do not treat it as a native release test.

## Source packaging

Run the regressions and SDK helper in the repository before packaging. Run `python3 scripts/package-itch.py`, extract `release/OpenTCG.zip` to a new directory, import and run the main scene there. The archive includes the editable game, presets, notices and an empty configuration example, plus the user guide (`docs/guide/`). Its project-root `README.md` must match the repository's `RELEASE.md`. Verify that the rest of `docs/`, `scripts/`, `tests/`, `addons/`, `modules/profile/`, real keys, Godot caches and generated native builds are absent. Offline play must work without the SDK; online play requires installing and configuring GD-Sync separately.

This fresh-extraction procedure passed on Linux on 2026-12-24: editor reopening, main scene, all then-existing regression runners and all four real SDK local-transport scenarios. The local working project's native exports and Linux startup also passed. Validation logs are kept locally in `build/validation/` and are excluded from source packaging.

## Troubleshooting

- Missing types/artwork: import the fresh project first. A first import may report the custom font cache before importing it; reopening the editor must clear the error. Persistent asset/script failures fail verification.
- SDK helper does not finish: inspect its per-peer logs printed on failure; it enforces deadlines and checks final revisions, not just connection messages.
- Missing cloud configuration: supply client keys through the local ignored key file or process environment. Never paste them into logs or commits.
- Do not enable the vendor editor plugin: it overwrites the lazy autoload. Use the supplied adapter and configuration example.
- Updating GD-Sync: review the documented compatibility patches and regenerate the pinned source manifest before relying on the new artifact.
