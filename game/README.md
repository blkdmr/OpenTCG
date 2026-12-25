# OpenTCG example game

Run `res://game/board/main.tscn` (F5). Choose **Easy**, **Normal** or **Hard** in the opening menu, then press **Start match**. **Quit game** closes the game. AI matches use a fresh random seed by default; set a nonzero Inspector `match_seed` to reproduce a deal and opening roll.

Before offline and online matches, a short dice screen shows each participant's result from 1 to 6. The higher roll goes first; ties are rolled again. Online, the host generates both results and shares them with the guest. Moves and AI decisions wait until the reveal finishes.

Each player starts with 20 life and five cards. The starter decks contain 20 cards; the human player can choose a custom deck through **Manage decks**. Both players draw automatically on their first turn, so the first player initially sees six cards. An empty draw loses the match. Hands retain cards between turns; overdraw beyond ten goes to that player's graveyard.

**Manage decks** opens the searchable JSON card catalog, card details and deck editor. Create, rename, duplicate or delete decks and add or remove copies. **Use this deck** selects the human player's deck for future matches. Decks save automatically to `user://decks.json`, including unfinished drafts. A playable deck needs at least the configured opening hand size plus one card, and all cards must exist in the catalog. There is no copy limit. The CPU always uses the JSON `copies` quantities.

## Controls and rules

- Select a resource or creature in your hand and press **Play selected**, or drag it to your resources or battlefield. You can play one resource each turn. It immediately adds one available and maximum energy, up to ten; energy refills at the start of your turn.
- Creatures and spells cost energy and can be played in **Main phase**. There are four creature spaces per player.
- The CPU avatar panel sits at the top left and yours at the bottom left, showing life, available/maximum energy, deck and hand counts. Action controls are centered in the right column, between the CPU and player piles. Each deck sits to the left of its face-up graveyard pile. The CPU avatar lights up when it is a legal target for your selected card.
- Select Bolt, then click an enemy creature or the **CPU avatar** to deal three damage. **Play selected** also targets the opponent directly for Bolt.
- Press **Combat** to enter combat. Select a ready creature, then an enemy creature or the **CPU avatar**. Creatures cannot attack on the turn they enter and attack once per turn. Direct attacks require an empty enemy field. Creature combat deals simultaneous damage; damage persists and dead creatures go to their owner's graveyard.
- Resolved spells also enter their owner's **Graveyard**. Click either graveyard pile to browse its cards, most recent first, and select an entry to read its details. The list updates during play; use **Close** or Escape to return to the table. Living creatures and active resources remain in play.
- Press **End turn** to skip the remaining phases. Begin, draw and end phases resolve automatically. At zero life a player loses.
- Press **Escape** to pause the match and open its menu. Choose **Resume** or press Escape again to continue; **Surrender** concedes the match, including during the computer's turn, and cancels pending decisions. The victory/defeat screen offers **Play again** with the same difficulty or **Return to menu** to choose another. Menus support keyboard navigation with Tab/arrows and Enter/Space.

Card faces reuse the existing French-card artwork. The compact card view shows its name and cost at the top, attack at bottom left, remaining life at bottom right and a check mark for a ready creature. Hover a face-up card to open its details on the right, including effect and flavour text from JSON, cost, attack, current/maximum life and readiness. The inspector closes automatically when the pointer leaves the card. Use the mouse wheel while hovering a card to scroll long descriptions. Graveyard selections show their details until you close the list. Artwork rank and suit have no game effect. Card backs are plain purple, with no image assigned to the factory.

## Changing the example

The files in `game/` are intended for direct editing. `board/` holds the scene and UI, `cards/` the card view and configured factory, `match/` the state and rules, and `ai/` the opponent strategies. Shared interactions live in `core/`; definitions and settings live in `data/`. See [the customization walkthrough](../docs/GETTING_STARTED.md).

`MatchState` owns logical card instances, player zones, phase and resources without scene references. `MatchRules.start(definitions, seed, config, player_deck)` accepts an optional dictionary of card names to copy counts for the human player; omitted or empty dictionaries use each JSON definition's `copies`. `get_legal_actions()` lists available actions; `apply_action(player_id, action)` rejects invalid actions without mutation and returns resolution events for accepted actions. Actions are dictionaries: `play` or `attack` with `card` and `target` instance IDs (`-1` means opposing player), or `advance` / `end` without parameters.

`TurnManager.submit()` is the common entrypoint for human and AI actions and emits `phase_changed`, `action_resolved` and `match_finished`. The scene reflects resulting zones; it never pays costs or computes damage. Its drop zones validate before committing and its card views forward selections. Animations are presentation only.

Edit `data/match_config.tres` for life, opening hand, hand limit, creature capacity (up to four) and energy cap. The definitions in `data/cards/` preserve the framework's `name` and `front_image` fields and add `title`, `copies`, `type`, `cost` and type-specific `attack`/`health` or `damage`. The supported types are `resource`, `unit` and direct-damage `spell`. Adding other effects requires extending the rules and legal-target generation together; this version has no trigger system or responses during the opposing turn.

## AI

`OpponentAI.choose_action(observation, legal_actions)` receives public information plus its own hand, never deck order or the opposing hand's card definitions. All actions pass through the same rules as human actions.

- `EasyAI`: seeded random legal choices, including passing.
- `NormalAI`: evaluates every immediate resulting position.
- `HardAI`: breadth-first search of its own turn, up to three actions and 128 simulated states per decision. It does not predict hidden cards or search an opponent's future turn.

Edit `data/ai_profile.tres` for evaluation weights and search limits. The evaluation uses life, board attack/health, hand count, maximum energy and remaining energy, with terminal wins/losses overriding material. `computer_delay` controls presentation speed separately. The chosen strategy applies on a new match.

## Validation

No dependencies are required beyond Godot 4.7+:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/test_duel.gd
godot --headless --path . --script res://tests/test_duel_scene.gd
godot --headless --path . --script res://tests/test_decks.gd
godot --headless --path . --script res://tests/test_ui_layout.gd
```

The rules runner checks legality, costs, combat, deck-out, overdraw, hidden information, tactical AI choices, card conservation and deterministic replays across 250 automatic games. The scene runner checks presentation, selections, valid/invalid drops, CPU turns and restart cancellation. Both exit nonzero on failure. `-- --verify-failure` deliberately fails the rules runner to verify that contract.
