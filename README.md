# OpenTCG

An open-source framework for building 2D card games with **Godot 4.7+**, released under the **MIT license**. Import the project, run the included duel, then replace its cards, rules and presentation with your own. GDScript only, with no third-party dependencies.

[Getting started](docs/GETTING_STARTED.md) · [Example rules and controls](game/README.md) · [Core API](docs/API.md) · [MIT license](LICENSE.md)

![The included turn-based card duel](docs/screenshots/duel.png)

## Start here

1. Clone this repository or extract `OpenTCG-source.zip`.
2. Import `project.godot` in **Godot 4.7+**, standard GDScript edition.
3. Wait for asset import, then press **F5** to run `game/board/main.tscn`.
4. Choose **Easy**, **Normal** or **Hard** in the opening menu and press **Start match**. Play resources and creatures, then advance to combat or end your turn. Press **Escape** to pause and choose **Resume** or **Surrender**; the result screen lets you play again or return to the menu.
5. Edit a definition in `data/cards/` and run again to see the change.

OpenTCG provides reusable card components and one playable example. The duel's energy, combat and creature rules are a starting implementation you can edit or replace.

Open **Manage decks** from the menu to create, rename, duplicate or delete decks, search the card catalog and add or remove copies. Changes save automatically on your device. Choose **Use this deck** to select your match deck; the CPU keeps the starter deck. Drafts need enough cards for the opening hand and first draw before they can be played.

![Deck management with the card catalog, Guardian details and starter deck composition](docs/screenshots/deck-management.png)

![Searching and filtering units while editing a custom Guardian deck](docs/screenshots/deck-filters.png)

## Project structure

```text
res://
├── core/                 # Shared card components, independent of the duel rules
├── game/                 # Your game: edit these scenes and scripts directly
│   ├── board/            # Main scene, UI controller and game-specific zones
│   ├── cards/            # Card view and configured JSON factory
│   ├── match/            # State, rules, turn flow and match configuration type
│   └── ai/               # Opponent strategies and AI configuration type
├── data/
│   ├── cards/            # JSON card definitions and deck copies
│   ├── match_config.tres # Life, hand size, board capacity and energy limit
│   └── ai_profile.tres   # AI weights and search limits
├── assets/
│   ├── cards/            # One shared set of placeholder fronts and backs
│   └── spots/            # Optional card-slot artwork
├── tests/                # Rules and scene integration checks
├── docs/                 # Setup, API, upstream history and screenshots
├── scripts/              # Packaging tools
├── release/              # Store copy and generated source archive
└── site/                 # Static website source
```

`core/` contains the Card Framework components used by OpenTCG: `CardManager`, `Card`, `CardContainer`, `Hand`, `Pile`, and factories. They handle dragging, layout, animation, JSON loading and movement history. All code is part of this project; there is no addon installation step.

`game/` contains the example game that you are expected to change. Its rules and state have no scene references. `TurnManager` accepts actions from both the UI and the AI, and the board displays the resulting state. The core components have no dependency on `game/`, `data/` or the supplied artwork.

## Make it your own

| Change | Edit |
| --- | --- |
| Card names, costs, stats, effects and deck copies | `data/cards/*.json` |
| Life, opening hand, hand limit, creature capacity and energy cap | `data/match_config.tres` |
| AI weights and search limits | `data/ai_profile.tres` |
| Card artwork | `assets/cards/`, plus each JSON `front_image` |
| Card appearance and back texture | `game/cards/battle_card.tscn` and `game/cards/card_factory.tscn` |
| Table layout and controls | `game/board/main.tscn` and `main.gd` alongside it |
| Menu and HUD colors, panels and buttons | `game/ui/duel_theme.tres` |
| Rules, legal actions and resolution | `game/match/match_rules.gd` |
| Game state and turn flow | `game/match/match_state.gd` and `turn_manager.gd` |
| Opponent decisions | `game/ai/` |
| Shared interactions and layout | `core/` |

Start with [the customization walkthrough](docs/GETTING_STARTED.md). For another kind of card game, keep the card interactions you need and replace the example's match rules, state, AI and board. Adding JSON properties alone does not implement new effects: update the rules, legal actions and presentation together.

The included playing-card ranks and suits are placeholder art. Card overlays show the duel's actual names and stats. Multiplayer, campaign progression and a generic card-effect system are not included.

## Validate changes

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/test_duel.gd
godot --headless --path . --script res://tests/test_duel_scene.gd
godot --headless --path . --script res://tests/test_decks.gd
godot --headless --path . --script res://tests/test_ui_layout.gd
```

Run the main scene in the editor as well, check drag and drop and confirm that editor previews report no errors. The rules suite checks 250 automatic games; the scene suite checks JSON loading, card views, valid and invalid drops, AI turns, surrender, results and restart cancellation. The UI suite checks screen bounds and keyboard focus at several window sizes.

## Package OpenTCG

```sh
python3 scripts/package-itch.py
```

This creates `release/OpenTCG-source.zip`, its checksum, and the website's screenshots and download. The archive includes `core/`, `game/`, `data/` and `assets/`, preserving Godot UIDs and import settings. It excludes caches and generated output. Test from a fresh extraction before distributing it.

See [packaging](scripts/README.md), [itch.io release instructions](release/README.md) and [website setup](site/README.md).

## Contributing

Keep changes focused, preserve the JSON `name` and `front_image` fields, and run the relevant checks. Describe the resulting behavior and validation in pull requests.

## License and credits

- **Code:** [MIT](LICENSE.md), including commercial use. Retain the copyright and license notices.
- **Foundation:** [Card Framework](https://github.com/chun92/card-framework) 1.4.0, by Hyunjoon Park and contributors. Its original [license](core/LICENSE) is preserved. [Upstream changelog](docs/CHANGELOG.md).
- **Card artwork:** [Kenney Boardgame Pack](https://kenney.nl/assets/boardgame-pack), CC0.
- **Font:** [BoldPixels Font by Yūki](https://yukipixels.itch.io/boldpixels), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The font retains its own license.
- **Earlier inspiration:** [Simple Card Pile UI](https://github.com/insideout-andrew/simple-card-pile-ui) and [Rosetta Code FreeCell deals](https://rosettacode.org/wiki/Deal_cards_for_FreeCell).
