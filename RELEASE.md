# OpenTCG

OpenTCG is a free, MIT-licensed framework for building 2D trading card games in Godot 4. This source package includes reusable card interactions, a playable duel, a deck builder and configurable AI enemies. Edit the supplied game, data and artwork directly to make your own card game.

[Website](https://blkdmr.github.io/OpenTCG/) | [Documentation and tutorials](docs/guide/index.md) | [Source repository](https://github.com/blkdmr/OpenTCG)

## Get started

1. Extract the archive and import `project.godot` in **Godot 4.7+**, standard GDScript edition.
2. Wait for asset import, then press **F5** to run `client/board/main.tscn`.
3. Choose an enemy in the opening menu and press **Start match**.
4. Play resources to develop your energy, summon creatures and cast spells. Advance to combat to attack, or end your turn.
5. Press **Escape** to pause, resume or surrender. The result screen lets you play again or return to the menu.

Playing against AI needs no addon, account, keys or network connection. If the editor reports a missing font cache during the first import, let import finish and reopen the editor.

Open **Manage decks** to create, rename, duplicate or delete decks, search the catalog and change card counts. Changes save automatically on your device. Choose **Use this deck** before starting a match; the CPU uses its own configured deck. A playable deck needs enough cards for the opening hand and first draw.

Hover face-up cards to inspect their stats and effects. Click either graveyard to browse discarded cards. The CPU avatar lights up when it is a legal target for your selected card.

## Read the guide

The user guide is a set of Markdown files in `docs/guide/`. Start from the
[index](docs/guide/index.md).

## Customize the game

| Change | Edit |
| --- | --- |
| Card names, costs, stats, effects, artwork references and starter deck copies | `data/cards/*.json` |
| Life, opening hand, hand limit, creature capacity and energy cap | `data/match_config.tres` |
| Enemy decks and behavior | `data/enemies/*/deck.csv` and `behavior.ini` |
| Card appearance and back texture | `client/cards/battle_card.tscn` and `client/cards/card_factory.tscn` |
| Table layout and controls | `client/board/main.tscn` and `client/board/main.gd` |
| Menu and HUD theme | `client/ui/duel_theme.tres` |
| Deck catalog, editor and saved decks | `modules/decks/` |
| Rules, legal actions and resolution | `modules/rules/match_rules.gd` |
| Game state and turn flow | `shared/match/match_state.gd` and `shared/match/turn_manager.gd` |
| Opponent decisions | `modules/enemy_ai/enemy_ai.gd` |
| Shared dragging, hands, piles, animation and movement history | `core/` |

Start by editing a card definition and running the game again. Adding a JSON property alone does not implement a new effect: update its rules, legal actions and presentation together. The duel uses the artwork in `assets/src/`.

## AI enemies

Each folder in `data/enemies/` defines an enemy through two files: `deck.csv` lists `card_id,copies`, and `behavior.ini` supplies its name, description, search limits and style. Duplicate a supplied folder, including `deck.csv.import`, and edit these files to add an opponent without changing code. Valid enemies appear automatically in the opening menu.

Easy, Normal and Hard are neutral opponents; seven additional characters have their own decks and behavior. All enemies share deterministic minimax with alpha-beta pruning and iterative deepening, using the same rules as human players.

| Difficulty | Maximum depth in actions | Simulation budget per decision |
| --- | ---: | ---: |
| Easy | 2 | 128 |
| Normal | 4 | 1,024 |
| Hard | 10 | 2,560 |

Depth counts individual actions, including phase changes and ending a turn. The budget covers all search iterations. The AI sees its current hand and the public board without guessing hidden cards or future draws.

The INI's four independent style intensities range from 0 to 100: `unit_combat`, `spell_removal`, `direct_damage` and `board_development`. They favor useful results after costs and losses, never forbid legal actions and never override terminal wins or losses. `behavior.ini` can also set how much life, units, cards and energy are worth, the value of single keywords, cards and targets, and phases that change these priorities during the match. See [the opponents guide](docs/guide/opponents.md).

## Online play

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

## Modules

The rules, the AI, the decks, online play and accounts are separate folders in `modules/`. To install another version of one, replace the contents of its folder, or keep both and change one line in `modules/modules.cfg`. See [the module guide](docs/guide/modules.md).

## Package contents

The source package contains `project.godot`, `export_presets.cfg`, `core/`, `client/`, `server/`, `shared/`, `modules/`, `data/`, `assets/`, the Nakama SDK in `addons/`, the user guide (`docs/guide/`), this README and license notices. Contributor documentation, packaging scripts and tests are available in the [source repository](https://github.com/blkdmr/OpenTCG).

## License and credits

- **Framework code:** [MIT](LICENSE.md), including commercial use. Retain the copyright and license notices.
- **Foundation:** [Card Framework](https://github.com/chun92/card-framework) 1.4.0, by Hyunjoon Park and contributors. Its original [license](core/LICENSE) is preserved.
- **Nakama Godot SDK** 3.4.0, used by the accounts module: [Apache-2.0](addons/com.heroiclabs.nakama/LICENSE).
- **Font:** [BoldPixels Font by Yuki](https://yukipixels.itch.io/boldpixels), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). See [the included font attribution](assets/font/README.md).
- **Earlier inspiration:** [Simple Card Pile UI](https://github.com/insideout-andrew/simple-card-pile-ui) and [Rosetta Code FreeCell deals](https://rosettacode.org/wiki/Deal_cards_for_FreeCell).
