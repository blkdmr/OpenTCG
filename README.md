# Card Game Template

An editable **Godot 4.7+** starting point for 2D card games. Build on a playable turn-based duel, explore reusable card interactions, or study a complete FreeCell implementation. Written in GDScript, with no third-party plugins required.

[Website](https://blkdmr.github.io/card-game-template/) · [Duel guide](main/README.md) · [Framework API](docs/API.md) · [MIT license](LICENSE.md)

![The included turn-based card duel](addons/card-framework/screenshots/duel.png)

## Start playing

1. Extract `card-game-template-source.zip` from the itch.io download, or clone this repository.
2. In the Godot Project Manager, choose **Import** and select `project.godot`.
3. Open it with **Godot 4.7 or newer**, standard GDScript edition. Wait for asset import to finish.
4. Press **F5** to play the duel. Choose **Easy**, **Normal**, or **Hard**, then press **New match** to apply the difficulty.
5. Play one resource per turn to gain energy. Play creatures or spells in the main phase, then advance to combat to attack. See the [controls and rules](main/README.md#controls-and-rules).

The release is a **source template**, with playable examples inside Godot. It does not include standalone executables or a browser game export.

## What is included

| Example | Open this scene | Explore |
| --- | --- | --- |
| Turn-based duel | `main.tscn` | Separate decks, energy, creatures, spells, combat, and three AI strategies |
| Interaction sandbox | `example1/example1.tscn` | Drag and drop, fanned hands, piles, drawing, shuffling, discarding, and undo |
| FreeCell | `freecell/scenes/menu/menu.tscn` | A full solitaire ruleset, seeded deals, scoring, statistics, and undo |

![Card interaction sandbox](addons/card-framework/screenshots/example1.png)
![FreeCell example](addons/card-framework/screenshots/freecell.png)

## Make it your own

- **Card definitions:** edit `main/card_info/*.json` for titles, costs, stats, and deck copies. Preserve the framework's `name` and `front_image` fields.
- **Match settings:** edit `main/default_config.tres` for life, opening hand, hand limit, creature capacity, and energy cap.
- **AI tuning:** edit `main/ai/default_profile.tres` for evaluation weights and search limits.
- **Card presentation:** customize `main/battle_card.tscn` and `main/card_factory.tscn` to use your artwork.
- **Game rules:** extend `main/match_rules.gd`. The included duel supports resources, creatures, and direct-damage spells. Other effects require corresponding rules and legal-action updates.

The included playing-card ranks and suits are placeholder art for the duel. Its overlays show the actual card names and stats. Multiplayer, campaign progression, and additional effect systems are not included.

## Reuse the card framework

The project builds on **Card Framework 1.4.0**. Its core components are `CardManager`, `Card`, `CardContainer`, `Pile`, `Hand`, and `JsonCardFactory`. It includes JSON-driven card loading, editor previews, animated movement, drop validation, and movement history.

To use the addon in another project, copy `addons/card-framework/` into `res://addons/card-framework/`. Subclass the existing types for your own containers, card presentation, or factories. See the [getting started guide](docs/GETTING_STARTED.md) and [API reference](docs/API.md).

## Prepare a release

From the repository root, using Python 3 (standard library only):

```sh
python3 scripts/package-itch.py
```

This creates `release/card-game-template-source.zip`, a checksum, store screenshots in `release/screenshots/`, and the website's assets and source download. The archive excludes Git metadata, Godot caches, temporary files, and generated release/website output. Resource import settings are preserved so scene UIDs resolve after extraction. The small website source and packaging script are included so the release can be rebuilt.

- [itch.io release kit and upload instructions](release/README.md)
- [English itch.io page copy](release/itch-page.md)
- [GitHub Pages setup and local preview](site/README.md)
- [Framework changelog](docs/CHANGELOG.md)

## Validation

With Godot on your PATH:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/test_duel.gd
godot --headless --path . --script res://tests/test_duel_scene.gd
```

Also run the sandbox and FreeCell scenes from the editor when changing shared framework code. Validate a release from an extracted ZIP, so local caches cannot hide missing files.

## Contributing

Keep changes focused, preserve the JSON schema, and run the relevant scenes and checks. Pull requests should describe the resulting behavior and how it was validated.

## License and credits

- **Code:** [MIT](LICENSE.md). Keep the original copyright and license notices when redistributing, including in commercial projects.
- **Foundation:** [Card Framework](https://github.com/chun92/card-framework), by Hyunjoon Park and contributors. The addon includes its original [license](addons/card-framework/LICENSE).
- **Included card artwork:** [Kenney Boardgame Pack](https://kenney.nl/assets/boardgame-pack), CC0.
- **Earlier inspiration:** [Simple Card Pile UI](https://github.com/insideout-andrew/simple-card-pile-ui) and [Rosetta Code FreeCell deals](https://rosettacode.org/wiki/Deal_cards_for_FreeCell).
