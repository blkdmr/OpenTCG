# OpenTCG

OpenTCG is a free, MIT-licensed framework for building 2D trading card games in Godot 4. This source package includes reusable card interactions, a playable duel, a deck builder and configurable AI enemies. Edit the supplied game, data and artwork directly to make your own card game.

[Website](https://blkdmr.github.io/OpenTCG/) | [Documentation and tutorials](docs/guide/index.md) | [Source repository](https://github.com/blkdmr/OpenTCG)

## Get started

1. Extract the archive and import `project.godot` in **Godot 4.7+**, standard GDScript edition.
2. Wait for asset import, then press **F5** to run `game/board/main.tscn`.
3. Choose an enemy in the opening menu and press **Start match**.
4. Play resources to develop your energy, summon creatures and cast spells. Advance to combat to attack, or end your turn.
5. Press **Escape** to pause, resume or surrender. The result screen lets you play again or return to the menu.

Playing against AI needs no addon, account, keys or network connection. If the editor reports a missing font cache during the first import, let import finish and reopen the editor.

Open **Manage decks** to create, rename, duplicate or delete decks, search the catalog and change card counts. Changes save automatically on your device. Choose **Use this deck** before starting a match; the CPU uses its own configured deck. A playable deck needs enough cards for the opening hand and first draw.

Hover face-up cards to inspect their stats and effects. Click either graveyard to browse discarded cards. The CPU avatar lights up when it is a legal target for your selected card.

## Read the guide

The user guide is in `docs/guide/`. You can read the Markdown files directly, or turn them
into a searchable website on your computer. With [uv](https://docs.astral.sh/uv/):

```sh
uvx --from zensical==0.1.8 zensical serve
```

Without uv, in a Python virtual environment:

```sh
pip install -r docs/requirements.txt
zensical serve
```

Then open <http://localhost:8000/>.

## Customize the game

| Change | Edit |
| --- | --- |
| Card names, costs, stats, effects, artwork references and starter deck copies | `data/cards/*.json` |
| Life, opening hand, hand limit, creature capacity and energy cap | `data/match_config.tres` |
| Enemy decks and behavior | `data/enemies/*/deck.csv` and `behavior.ini` |
| Card appearance and back texture | `game/cards/battle_card.tscn` and `game/cards/card_factory.tscn` |
| Table layout and controls | `game/board/main.tscn` and `game/board/main.gd` |
| Menu and HUD theme | `game/ui/duel_theme.tres` |
| Deck catalog, editor and saved decks | `modules/decks/` |
| Rules, legal actions and resolution | `modules/rules/match_rules.gd` |
| Game state and turn flow | `game/match/match_state.gd` and `game/match/turn_manager.gd` |
| Opponent decisions | `modules/enemy_ai/enemy_ai.gd` |
| Shared dragging, hands, piles, animation and movement history | `core/` |

Start by editing a card definition and running the game again. Adding a JSON property alone does not implement a new effect: update its rules, legal actions and presentation together. The duel uses the artwork in `assets/src/`.

## AI enemies

Each folder in `data/enemies/` defines an enemy through two files: `deck.csv` lists `card_id,copies`, and `behavior.ini` supplies its name, description, search limits and style. Duplicate a supplied folder, including `deck.csv.import`, and edit these files to add an opponent without changing code. Valid enemies appear automatically in the opening menu.

Easy, Normal and Hard are neutral opponents; six additional characters have different styles. All enemies share deterministic minimax with alpha-beta pruning and iterative deepening, using the same rules as human players.

| Difficulty | Maximum depth in actions | Simulation budget per decision |
| --- | ---: | ---: |
| Easy | 2 | 128 |
| Normal | 4 | 1,024 |
| Hard | 8 | 4,096 |

Depth counts individual actions, including phase changes and ending a turn. The budget covers all search iterations. The AI sees its current hand and the public board without guessing hidden cards or future draws.

The INI's four independent style intensities range from 0 to 100: `unit_combat`, `spell_removal`, `direct_damage` and `board_development`. They favor useful results after costs and losses, never forbid legal actions and never override terminal wins or losses.

## Online play

The multiplayer integration is included, but this package does not contain the GD-Sync SDK. To use online play, install GD-Sync **1.0.2** in `addons/GD-Sync/` and keep its Godot editor plugin **disabled**. Copy [the configuration example](modules/online/gdsync_keys.example.cfg) to `addons/GD-Sync/keys.cfg` and enter your project's public/private client keys. Both participants need the same GD-Sync project configuration, game version, card definitions and match settings.

Choose **Play online**, create a room and share its eight-character code. Both players choose their decks and confirm Ready, then the creator starts. A lost connection interrupts the match; reconnection and host migration are not supported. Cloud relay and Windows/Linux matches across different networks still require validation. See [online play](docs/guide/online.md) for configuration and implementation details.

## Modules

The rules, the AI, the decks and online play are separate folders in `modules/`. To install another version of one, replace the contents of its folder, or keep both and change one line in `modules/modules.cfg`. See [the module guide](docs/guide/modules.md).

## Package contents

The source package contains `project.godot`, `export_presets.cfg`, `core/`, `game/`, `modules/`, `data/`, `assets/`, the user guide (`docs/guide/`), this README and license notices. Contributor documentation, packaging scripts and tests are available in the [source repository](https://github.com/blkdmr/OpenTCG). Install optional modules and SDKs separately.

## License and credits

- **Framework code:** [MIT](LICENSE.md), including commercial use. Retain the copyright and license notices.
- **Foundation:** [Card Framework](https://github.com/chun92/card-framework) 1.4.0, by Hyunjoon Park and contributors. Its original [license](core/LICENSE) is preserved.
- **Font:** [BoldPixels Font by Yuki](https://yukipixels.itch.io/boldpixels), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). See [the included font attribution](assets/font/README.md).
- **Optional online dependency:** GD-Sync 1.0.2 retains its own license; review and preserve the SDK's distribution terms when installing or redistributing it.
- **Earlier inspiration:** [Simple Card Pile UI](https://github.com/insideout-andrew/simple-card-pile-ui) and [Rosetta Code FreeCell deals](https://rosettacode.org/wiki/Deal_cards_for_FreeCell).
