# OpenTCG — Open-source Card Game Framework for Godot

**An open-source framework for your next card game.**

An MIT-licensed, open-source Godot framework for building 2D card games. Start from a playable turn-based duel, then edit its cards, rules and presentation. Shared card components, game code, data and artwork each have a clear home.

## What's inside

- **Playable card duel:** independent decks, turn phases, energy, creatures, direct-damage spells, and combat.
- **Three AI difficulties:** seeded random choices, immediate position evaluation, and bounded search of the computer's own turn.
- **Reusable card interactions:** drag and drop, animated movement, fanned hands, stacked piles, shuffling, and movement history.
- **JSON-driven cards:** change names, artwork, costs, stats, and deck composition.
- **Editable match settings:** life, hand limits, creature capacity, and energy cap.
- **Organized for editing:** shared components in `core/`, your game in `game/`, definitions and settings in `data/`, and a single artwork collection in `assets/`.
- **Source and documentation:** GDScript, Godot scenes and resources, rules tests, setup guides, and an API reference.

## Get started

1. Download and extract **OpenTCG-source.zip**.
2. Import **OpenTCG/project.godot** into **Godot 4.7 or newer**, standard GDScript edition.
3. Let Godot import the assets, then press **F5**.
4. Choose **Easy**, **Normal**, or **Hard**, then press **New match**.
5. Play resources to gain energy, summon creatures or cast spells, and advance to combat.

To customize the duel, begin with `data/cards/`, `data/match_config.tres`, and `docs/GETTING_STARTED.md`.

## Know what you're getting

This download is the **editable OpenTCG framework source**, with a playable example inside Godot. No standalone executable or browser export is included. No third-party plugins are required.

The supplied playing-card artwork is placeholder presentation for the duel: card overlays show the actual title and stats. Build your own rules, balancing, artwork, and final UI. The included rules support resources, creatures, and direct-damage spells. Multiplayer, campaign systems, and additional card effects are not included.

## License and credits

Code is **MIT licensed**, including commercial use, with the original copyright and license notices retained. Built on **Card Framework** by Hyunjoon Park and contributors. Included playing-card artwork is by **Kenney**, released under **CC0**.

Source and documentation: https://github.com/blkdmr/card-game-template
