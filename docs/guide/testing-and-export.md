# Test and export

## Quick check

After a change, play a match and look at the card faces, a valid and an invalid drop, an AI
turn and a restart. Watch the Output panel for errors.

## Automated tests

Tests are in the [repository](https://github.com/blkdmr/OpenTCG), not in the source
download. Run them from the project folder:

```bash
# once on a fresh checkout
godot --headless --path . --editor --quit

# one test
godot --headless --path . --script tests/test_duel.gd

# all of them
for t in enemy_ai duel effects duel_scene decks ui_layout match_session multiplayer modules server; do
  godot --headless --path . --script "tests/test_$t.gd"
done
```

> [!WARNING]
> Godot can exit with success even when a script failed. Also search the output for
> `SCRIPT ERROR`, `Parse Error` and `ERROR:`.

If you add or rebalance cards, some tests may expect the original numbers. Update them
together with your rules.

## Build the game

Install the Godot export templates, then:

```bash
mkdir -p build/linux build/windows
godot --headless --path . --export-release Linux build/linux/OpenTCG.x86_64
godot --headless --path . --export-release OpenTCG build/windows/OpenTCG.exe
godot --headless --path . --export-release Server build/server/opentcg-server.x86_64
```

`OpenTCG` is the name of the Windows preset, and `Server` builds the [match server](server.md)
for Linux. The presets already include card JSON and
opponent files. You can also use **Project > Export** in the editor.

Before sharing your game, read the [license notes](faq.md#can-i-sell-my-game).
