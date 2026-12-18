# OpenTCG — Your cards. Your rules. Built in Godot.

**An open-source card game framework for Godot 4.7+.**

OpenTCG gives you reusable cards, hands, piles and drag-and-drop out of the box, plus a playable duel against the computer to learn from. Cards live in plain JSON, rules live in readable GDScript, and every line of source is yours to change.

> MIT licensed · GDScript, no plugins · JSON card definitions · 3 AI difficulties

---

## Four building blocks, one framework

**♠ Cards that feel like cards**
Drag, drop, fan, stack, shuffle and flip. Reusable hands and piles handle the everyday card interactions, with undo and redo built in.

**♦ A duel you can build on**
Turns, energy, creatures, spells, combat and three AI strategies. The match rules are kept apart from the scene that displays them.

**♥ Your cards, your data**
Edit JSON definitions and Godot resources. Replace the artwork and tune costs, stats, deck composition and match settings.

**♣ Open from the first deal**
Readable GDScript, scene files, a setup guide and an API reference. Use the MIT-licensed code in personal or commercial projects.

---

## A working table, ready for your rules

The starter game is a complete loop: build a deck, pick it, and play it against the computer.

1. **Build your decks.** Inspect cards, adjust copy counts, and create, rename or duplicate decks. Changes are saved locally.
2. **Find your next card.** Search by name, filter by card type, and choose the deck to bring into your next match.
3. **Play the duel.** Spend energy, summon units, cast spells and attack. Choose between Easy, Normal and Hard opponents, then adapt the AI to your own design.

---

## A new card is a JSON file

Add a file to `data/cards/`, point it at an image, and the card shows up in the catalog.

```json
{
  "name": "bolt",
  "title": "Bolt",
  "type": "spell",
  "cost": 2,
  "copies": 4,
  "damage": 3,
  "effect_text": "Deal 3 damage to an enemy unit or the opposing player.",
  "front_image": "cardHeartsA.png"
}
```

---

## How it works

- **`data/` — your content:** JSON card definitions, match configuration and AI profiles as Godot resources.
- **`core/` — the framework:** CardManager, Card, Hand, Pile, DropZone and the card factory. Independent of any game rules.
- **`game/` — the starter game:** match state, rules, turn flow, opponent strategies and the board UI. Meant to be edited directly.

A **CardManager** orchestrates every container and keeps the move history. Containers expose hooks such as `check_card_can_be_dropped`, so game rules plug in by subclassing instead of patching the framework.

---

## Open it, play it, change something

1. Download and extract **OpenTCG-source.zip** to a writable folder.
2. In the **Godot 4.7+** Project Manager, import `OpenTCG/project.godot` and let the editor finish importing the assets.
3. Press **F5** to play the duel.
4. Edit `data/cards/` for card data and `data/match_config.tres` for match settings, then play again.

The full guide is in `docs/GETTING_STARTED.md`.

---

## Before you download

| | |
|---|---|
| **Engine** | Godot 4.7 or newer, standard GDScript edition |
| **Plugins** | None. No third-party plugins or paid assets |
| **Included** | The full source project, scenes, tests, setup guide and API reference |
| **Not included** | Platform executables and a browser export |
| **License** | MIT for the code, usable in commercial games; keep the copyright and license notice |
| **Artwork** | Playing cards by Kenney, CC0 |

The duel supports resources, creatures and direct-damage spells. Multiplayer, campaign progression and additional card effects are yours to implement on top of the shared components.

---

## Credits

Built on **Card Framework** by Hyunjoon Park and contributors. Playing-card artwork by **Kenney** ([kenney.nl](https://kenney.nl/assets/boardgame-pack)), released under **CC0**.

**Source and documentation:** [github.com/blkdmr/card-game-template](https://github.com/blkdmr/card-game-template)
**Website:** [blkdmr.github.io/card-game-template](https://blkdmr.github.io/card-game-template/)

*Make something worth another round.*
