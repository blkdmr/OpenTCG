# Card Game Template — Godot

**A starting hand for your next card game.**

An editable Godot starter project for building 2D card games. Start from a playable turn-based duel, try the interaction sandbox, or explore a complete FreeCell implementation. Keep the shared card framework and make the rest your own.

## What's inside

- **Playable card duel:** independent decks, turn phases, energy, creatures, direct-damage spells, and combat.
- **Three AI difficulties:** seeded random choices, immediate position evaluation, and bounded search of the computer's own turn.
- **Reusable card interactions:** drag and drop, animated movement, fanned hands, stacked piles, shuffling, and movement history.
- **JSON-driven cards:** change names, artwork, costs, stats, and deck composition.
- **Editable match settings:** life, hand limits, creature capacity, and energy cap.
- **Two additional examples:** a card interaction sandbox and a complete FreeCell game with seeded deals, undo, scoring, and statistics.
- **Source and documentation:** GDScript, Godot scenes and resources, rules tests, setup guides, and an API reference.

## Get started

1. Download and extract **card-game-template-source.zip**.
2. Import **card-game-template/project.godot** into **Godot 4.7 or newer**, standard GDScript edition.
3. Let Godot import the assets, then press **F5**.
4. Choose **Easy**, **Normal**, or **Hard**, then press **New match**.
5. Play resources to gain energy, summon creatures or cast spells, and advance to combat.

To customize the duel, begin with `main/card_info/`, `main/default_config.tres`, and `main/README.md`.

## Know what you're getting

This download is an **editable source template**, with playable examples inside Godot. No standalone executable or browser export is included. No third-party plugins are required.

The supplied playing-card artwork is placeholder presentation for the duel: card overlays show the actual title and stats. Build your own rules, balancing, artwork, and final UI. The included rules support resources, creatures, and direct-damage spells. Multiplayer, campaign systems, and additional card effects are not included.

## License and credits

Code is **MIT licensed**, including commercial use, with the original copyright and license notices retained. Built on **Card Framework** by Hyunjoon Park and contributors. Included playing-card artwork is by **Kenney**, released under **CC0**.

Source and documentation: https://github.com/blkdmr/card-game-template
