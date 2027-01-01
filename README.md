# OpenTCG - Open Source Trading Card Game Framework for Godot 4

OpenTCG is a free, MIT-licensed, open-source Trading Card Game (TCG) and Collectible Card
Game (CCG) framework for Godot 4. It provides a playable card battle system, deck builder,
AI opponents, friendly one-on-one multiplayer, customizable game rules, and reusable card interactions.

<img src="assets/logo.png" alt="OpenTCG pixel art logo" width="128">

**[Download on itch.io](https://blkdmr.itch.io/opentcg)** | [Website](https://blkdmr.github.io/OpenTCG/) | [Documentation and tutorials](docs/guide/index.md)

![The included turn-based card duel](docs/screenshots/duel.png)

## What's included

- **Reusable card interactions:** drag and drop, fanned hands, stacked piles, shuffling, flipping, animation and movement history with undo and redo.
- **A playable duel:** resources, energy, units, direct-damage spells and combat, with Easy, Normal and Hard AI opponents.
- **Deck management:** a searchable card catalog, card-type filters, editable copy counts and decks saved locally on your device.
- **Card inspection:** hover a face-up card to read its stats, effect and flavour text; browse either graveyard to inspect discarded cards.
- **A complete match flow:** enemy selection, pause and surrender, victory and defeat screens, replay and keyboard navigation through menus.
- **Editable data and source:** JSON card definitions, Godot match resources and CSV/INI enemy settings, scenes, tests, a setup guide and an API reference.

## Start here

1. [Download OpenTCG from itch.io](https://blkdmr.itch.io/opentcg) and extract the source project, or clone this repository.
2. Import `project.godot` in **Godot 4.7+**, standard GDScript edition.
3. Wait for asset import, then press **F5** to run `game/board/main.tscn`.
4. Choose an enemy in the opening menu and press **Start match**. Play resources and creatures, then advance to combat or end your turn. Press **Escape** to pause and choose **Resume** or **Surrender**; the result screen lets you play again or return to the menu.
5. Edit a definition in `data/cards/` and run again to see the change.

OpenTCG provides reusable card components and one playable example. The duel's energy, combat and creature rules are a starting implementation you can edit or replace.

Open **Manage decks** from the menu to create, rename, duplicate or delete decks, search the card catalog and add or remove copies. Changes save automatically on your device. Choose **Use this deck** to select your match deck; the CPU uses the selected enemy's configured deck. Drafts need enough cards for the opening hand and first draw before they can be played.

| Choose your challenge | Build your deck |
| --- | --- |
| ![Main menu with enemy selection and match controls](docs/screenshots/menu.png) | ![Deck management with the card catalog, Guardian details and starter deck composition](docs/screenshots/deck-management.png) |

During a match, avatar panels show each player's life, energy, deck and hand counts. Hover cards to inspect them, scroll long descriptions with the mouse wheel, and click either graveyard pile to browse its cards. The CPU avatar lights up when it is a legal target for your selected card.

| Inspect cards in play | Browse the graveyard |
| --- | --- |
| ![Card inspector showing a Soldier's current stats, effect and flavour text](docs/screenshots/card-details.png) | ![CPU graveyard with a resolved Bolt and its details](docs/screenshots/graveyard.png) |

## Read the guide

The user guide is a set of Markdown files in `docs/guide/`. Start from the
[index](docs/guide/index.md).

## Project structure

```text
res://
|-- core/                 # Shared card components, independent of the duel rules
|-- game/                 # Your game: edit these scenes and scripts directly
|   |-- board/            # Main scene, UI controller and game-specific zones
|   |-- cards/            # Card view and configured JSON factory
|   |-- decks/            # Card catalog, deck editor and local deck storage
|   |-- match/            # State, rules, turn flow and match configuration type
|   |-- ai/               # Configurable minimax opponent
|   `-- ui/               # Shared menu and HUD theme
|-- data/
|   |-- cards/            # JSON card definitions and starter deck copies
|   |-- match_config.tres # Life, hand size, board capacity and energy limit
|   `-- enemies/          # Per-enemy deck.csv and behavior.ini
|-- assets/               # Project logo and player avatars
|   |-- src/              # Pixel art cards, frames and editable artwork sources
|   |-- font/             # BoldPixels font and attribution
|   |-- cards/            # Original playing-card artwork collection
|   `-- spots/            # Optional card-slot artwork
|-- docs/                 # Setup, API, upstream history and screenshots
|-- scripts/              # Packaging tools
|-- release/              # Store copy and generated source archive
`-- site/                 # Static website source
```

`core/` contains the Card Framework components used by OpenTCG: `CardManager`, `Card`, `CardContainer`, `Hand`, `Pile`, and factories. They handle dragging, layout, animation, JSON loading and movement history. The shared components need no addon installation; online play has separate SDK requirements below.

`game/` contains the example game that you are expected to change. It also defines the contracts of the parts in `modules/`. Rules and state have no scene references. `TurnManager` accepts actions from both the UI and the AI, and the board displays the resulting state. The core components have no dependency on `game/`, `modules/`, `data/` or the supplied artwork.

## Modules

The rules, the AI, the decks and online play are separate folders in `modules/`. To install another version of one, replace the contents of its folder, or keep both and change one line in `modules/modules.cfg`. See [the module guide](docs/guide/modules.md). An optional module, [OpenTCG Profile](https://github.com/blkdmr/opentcg-profile), adds accounts and cloud decks on a Nakama server.

## Make it your own

| Change | Edit |
| --- | --- |
| Card names, costs, stats, damage, effect and flavour text, and starter deck copies | `data/cards/*.json` |
| Life, opening hand, hand limit, creature capacity and energy cap | `data/match_config.tres` |
| Enemy decks, names, descriptions, styles and search limits | `data/enemies/*/deck.csv` and `behavior.ini` |
| Card appearance and back texture | `game/cards/battle_card.tscn` and `game/cards/card_factory.tscn` |
| Table layout and controls | `game/board/main.tscn` and `main.gd` alongside it |
| Menu and HUD colors, panels and buttons | `game/ui/duel_theme.tres` |
| Deck catalog, editor and saved decks | `modules/decks/` |
| Rules, legal actions and resolution | `modules/rules/match_rules.gd` |
| Game state and turn flow | `game/match/match_state.gd` and `turn_manager.gd` |
| Opponent decisions | `modules/enemy_ai/` |
| Shared interactions and layout | `core/` |

Start with [the customization walkthrough](docs/guide/getting-started.md). For another kind of card game, keep the card interactions you need and replace the example's match rules, state, AI and board. Cards can combine the supplied [keywords and effects](docs/guide/cards.md#keywords) in JSON. Other new properties do nothing on their own: update the rules, legal actions and presentation together.

The duel uses the pixel art in `assets/src/`; its card overlays show names, costs and current combat stats. The original playing-card collection remains available in `assets/cards/`. Campaign progression is not included.

## AI enemies

Each enemy lives in `data/enemies/<enemy>/`: `deck.csv` lists `card_id,copies`, while `behavior.ini` defines its name, description, search limits and style. Duplicate a supplied folder, including `deck.csv.import`, and edit these files to add an opponent without changing code. Valid enemies appear automatically in the opening menu. Easy, Normal and Hard remain available alongside seven characters with their own decks and behavior.

All enemies share deterministic minimax with alpha-beta pruning and iterative deepening, using the same rules as human players. Easy uses depth 2 with a budget of 128 simulations, Normal depth 4 / 1,024 simulations and Hard depth 10 / 2,560 simulations. Depth counts individual actions, including phase changes and ending a turn; the simulation budget is shared across all search iterations. The AI sees its current hand and the public board, without guessing hidden cards or future draws.

Four independent style intensities from 0 to 100 favor useful unit combat, spell removal, direct damage and board development. These preferences reward gains after costs and losses, never forbid legal actions and never override terminal wins or losses. `behavior.ini` can also set how much life, units, cards and energy are worth, the value of single keywords, cards and targets, and phases that change these priorities during the match. See [the opponents guide](docs/guide/opponents.md). Playing against AI works entirely offline.

## Play online

The multiplayer implementation is included, but cloud play requires your own GD-Sync project configuration. Simulations and separate processes using the real SDK's local transport have been verified; cloud relay and Windows/Linux matches across different networks still require validation. See the [implementation status](docs/MULTIPLAYER.md) and [remaining acceptance work](docs/MULTIPLAYER_ROADMAP.md).

### Configure GD-Sync

1. Create or sign in to a [GD-Sync account](https://www.gd-sync.com/) and generate a public/private client key pair in **API Keys**, as described in the [official configuration guide](https://www.gd-sync.com/docs/getting-started). Use the same GD-Sync project and key pair for both participants.
2. The integration expects GD-Sync 1.0.2 in `addons/GD-Sync/`. This directory is currently ignored by Git, so a fresh clone does not include the vendor SDK. Use the owner-supplied SDK or a release that explicitly includes it. Keep its Godot editor plugin **disabled**: OpenTCG initializes it only when connecting online.
3. Copy [modules/online/gdsync_keys.example.cfg](modules/online/gdsync_keys.example.cfg) to `addons/GD-Sync/keys.cfg` and replace the empty values with your project's client keys:

   ```ini
   [keys]
   publicKey="YOUR_PROJECT_PUBLIC_KEY"
   privateKey="YOUR_PROJECT_PRIVATE_KEY"
   ```

   Alternatively, set `GDSYNC_PUBLIC_KEY` and `GDSYNC_PRIVATE_KEY` in the environment of the running Godot editor or game.
4. Run both instances with matching game versions, card definitions and match settings. Native exports include `keys.cfg` when it is present at export time; source archives exclude it, so each source checkout needs its own configuration.

The real key file is ignored by Git. Keep keys out of `project.godot`, logs, commits and source archives. Without configuration, the lobby reports **Online play is not configured in this build**. Playing against AI requires no account, keys or network connection.

### Create or join a match

Choose **Play online**, create a room and share its eight-character code. Your friend joins with that code, both players select their decks and confirm Ready, then the creator starts. Online menus block local input without stopping the opponent. A lost connection interrupts the match; there is no reconnection or host migration.

## License and credits

- **Framework code:** [MIT](LICENSE.md), including commercial use. Retain the copyright and license notices.
- **Online dependency:** GD-Sync 1.0.2 retains its [own license](addons/GD-Sync/LICENSE). See [configuration and dependency details](docs/DEPENDENCIES.md); the project owner is responsible for reviewing distribution terms before release.
- **Foundation:** [Card Framework](https://github.com/chun92/card-framework) 1.4.0, by Hyunjoon Park and contributors. Its original [license](core/LICENSE) is preserved.
- **Font:** [BoldPixels Font by Yuki](https://yukipixels.itch.io/boldpixels), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The font retains its own license.
- **Earlier inspiration:** [Simple Card Pile UI](https://github.com/insideout-andrew/simple-card-pile-ui) and [Rosetta Code FreeCell deals](https://rosettacode.org/wiki/Deal_cards_for_FreeCell).
