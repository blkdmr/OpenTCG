# Getting started

## Requirements

**Godot 4.7 or newer**, standard edition (GDScript). The .NET edition is not needed, and
playing against the AI needs no addon, account, keys or network.

## Run the game

1. Download the project from [itch.io](https://blkdmr.itch.io/opentcg) or clone the
   [repository](https://github.com/blkdmr/OpenTCG).
2. In the Godot Project Manager, import `project.godot`.
3. Wait for the asset import to finish, then press **F5**.
4. Choose an opponent and press **Start match**.

![Main menu](images/menu.webp)

Drag cards from your hand, or select a card and then a target. Hover a face-up card to read
it, click a graveyard to browse it, and press **Escape** to pause or surrender.

## Make your first change

Open `data/cards/soldier.json`, change `attack` from `3` to `5`, and press **F5** again.
Every Soldier in the match now hits harder. No code and no rebuild of the card scene.

## Project layout

| Folder | What it holds | Edit it when |
| --- | --- | --- |
| `data/` | Cards, match settings, AI opponents | Changing content or balance |
| `client/` | The board, cards and menus | Making your own game |
| `modules/` | Rules, AI, decks and online play | Changing how the duel is played |
| `shared/` | Match state, turn flow and network messages | Adding card fields |
| `server/` | The [match server](server.md) | Changing how online matches are run |
| `core/` | Reusable cards, hands, piles, dragging | Changing how cards behave on screen |
| `assets/` | Artwork and fonts | Changing the look |

Most changes start in `data/`, then move to `client/` and `modules/`. You rarely need to touch `core/`.

> [!TIP]
> Move or rename resources inside the Godot editor, so the `.uid` and `.import` files
> stay with them.

Next: [How it works](how-it-works.md).
