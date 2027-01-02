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
3. Wait for asset import, then press **F5** to run `client/board/main.tscn`.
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
|-- client/               # The game on the player's computer: edit these scenes directly
|   |-- board/            # Main scene, UI controller and game-specific zones
|   |-- cards/            # Card view and configured JSON factory
|   |-- match/            # Session that connects the board to the rules or the server
|   |-- modules/          # Contracts of the client part of each module
|   `-- ui/               # Shared menu and HUD theme
|-- server/               # Match server: logins, pairing and online matches
|-- shared/               # State, protocol, turn flow and contracts used by both
|-- modules/              # Replaceable rules, AI, decks, online play and accounts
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

`core/` contains the Card Framework components used by OpenTCG: `CardManager`, `Card`, `CardContainer`, `Hand`, `Pile`, and factories. They handle dragging, layout, animation, JSON loading and movement history. The shared components need no addon installation.

`client/` contains the example game that you are expected to change, and `server/` the process that runs online matches. Both use `shared/` and the parts in `modules/`. Rules and state have no scene references, so the same engine runs on both sides. `TurnManager` accepts actions from players and from the AI, and the board displays the resulting state. The core components have no dependency on the other folders or the supplied artwork.

## Modules

The rules, the AI, the decks, online play and accounts are separate folders in `modules/`. To install another version of one, replace the contents of its folder, or keep both and change one line in `modules/modules.cfg`. See [the module guide](docs/guide/modules.md).

## Make it your own

| Change | Edit |
| --- | --- |
| Card names, costs, stats, damage, effect and flavour text, and starter deck copies | `data/cards/*.json` |
| Life, opening hand, hand limit, creature capacity and energy cap | `data/match_config.tres` |
| Enemy decks, names, descriptions, styles and search limits | `data/enemies/*/deck.csv` and `behavior.ini` |
| Card appearance and back texture | `client/cards/battle_card.tscn` and `client/cards/card_factory.tscn` |
| Table layout and controls | `client/board/main.tscn` and `main.gd` alongside it |
| Menu and HUD colors, panels and buttons | `client/ui/duel_theme.tres` |
| Deck catalog, editor and saved decks | `modules/decks/` |
| Rules, legal actions and resolution | `modules/rules/match_rules.gd` |
| Game state and turn flow | `shared/match/match_state.gd` and `turn_manager.gd` |
| Opponent decisions | `modules/enemy_ai/` |
| Shared interactions and layout | `core/` |

Start with [the customization walkthrough](docs/guide/getting-started.md). For another kind of card game, keep the card interactions you need and replace the example's match rules, state, AI and board. Cards can combine the supplied [keywords and effects](docs/guide/cards.md#keywords) in JSON. Other new properties do nothing on their own: update the rules, legal actions and presentation together.

The duel uses the pixel art in `assets/src/`; its card overlays show names, costs and current combat stats. The original playing-card collection remains available in `assets/cards/`. Campaign progression is not included.

## AI enemies

Each enemy lives in `data/enemies/<enemy>/`: `deck.csv` lists `card_id,copies`, while `behavior.ini` defines its name, description, search limits and style. Duplicate a supplied folder, including `deck.csv.import`, and edit these files to add an opponent without changing code. Valid enemies appear automatically in the opening menu. Easy, Normal and Hard remain available alongside seven characters with their own decks and behavior.

All enemies share deterministic minimax with alpha-beta pruning and iterative deepening, using the same rules as human players. Easy uses depth 2 with a budget of 128 simulations, Normal depth 4 / 1,024 simulations and Hard depth 10 / 2,560 simulations. Depth counts individual actions, including phase changes and ending a turn; the simulation budget is shared across all search iterations. The AI sees its current hand and the public board, without guessing hidden cards or future draws.

Four independent style intensities from 0 to 100 favor useful unit combat, spell removal, direct damage and board development. These preferences reward gains after costs and losses, never forbid legal actions and never override terminal wins or losses. `behavior.ini` can also set how much life, units, cards and energy are worth, the value of single keywords, cards and targets, and phases that change these priorities during the match. See [the opponents guide](docs/guide/opponents.md). Playing against AI works entirely offline.

## Play online

Online play runs on a match server that is part of this project, with accounts stored by Nakama in PostgreSQL. Playing against AI needs none of this.

### Set up the servers

1. Install Docker with the Compose plugin, or Podman. On Ubuntu and Debian, Podman needs one more package for Compose files:

   ```bash
   sudo apt install podman podman-compose
   ```

2. From the root of the project, start PostgreSQL, Nakama and the match server:

   ```bash
   # Docker
   docker compose -f modules/profile/server/docker-compose.yml up --build
   # Podman
   podman-compose -f modules/profile/server/docker-compose.yml up --build
   ```

   The first start downloads Godot and its export templates, more than 1 GB, so it can take several minutes. The servers are ready when the log shows `OpenTCG server listening on port 7777. Players: accounts.`

3. Run the game twice. In the editor, choose **Debug > Customize Run Instances...**, enable multiple instances and set the count to 2, then press **F5**.
4. Open **Account** in both windows before you register, because copies on one computer share the saved login. Register a different player in each, then choose **Play online** and **Find match** in both.

Press **Ctrl+C** to stop the servers. The same command with `down` instead of `up --build` removes the containers and keeps the accounts; `down -v` also deletes the accounts.

| Port on this computer | Service |
| --- | --- |
| 7777 | Match server |
| 7350 | Nakama, for logins and stored data |
| 7351 | Nakama console, user `admin`, password `password` |

These defaults are for local development only. Read [before other people connect](docs/guide/server.md#before-other-people-connect) before you host a server.

### Run the match server from the editor

This is handy while you change server code. Start only the database and Nakama, by adding `postgres nakama` at the end of the command above. In **Customize Run Instances...** set the count to 3, and in the third row enable **Override Main Run Args** with these launch arguments:

```text
--headless --scene res://server/main.tscn
```

**F5** then starts two games and the match server. Godot keeps this setting in `.godot/`, so it is not shared through Git. Do not run the match server of the containers at the same time: both use port 7777.

### How it works

Players enter a queue with **Find match**, or meet with an eight-character code through **Create room** and **Join room**. The server runs the rules and sends each player only their own view. Leaving a match that has started loses it; there is no reconnection. See [online play](docs/guide/online.md) for playing as guests without Docker, and for the server address.

## License and credits

- **Framework code:** [MIT](LICENSE.md), including commercial use. Retain the copyright and license notices.
- **Foundation:** [Card Framework](https://github.com/chun92/card-framework) 1.4.0, by Hyunjoon Park and contributors. Its original [license](core/LICENSE) is preserved.
- **Nakama Godot SDK** 3.4.0, used by the accounts module: [Apache-2.0](addons/com.heroiclabs.nakama/LICENSE).
- **Font:** [BoldPixels Font by Yuki](https://yukipixels.itch.io/boldpixels), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The font retains its own license.
- **Earlier inspiration:** [Simple Card Pile UI](https://github.com/insideout-andrew/simple-card-pile-ui) and [Rosetta Code FreeCell deals](https://rosettacode.org/wiki/Deal_cards_for_FreeCell).
