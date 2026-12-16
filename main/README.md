# Turn-based duel template

Run `res://main.tscn` (F5). Select Facile, Normale or Difficile, then press **Nuova partita** to apply that choice. The demo uses a reproducible Inspector `match_seed`; change it for a different opening.

Each player starts with 20 life and five cards from a separate 20-card deck. Both players draw automatically on their first turn, so the first player initially sees six cards. An empty draw loses the match. Hands retain cards between turns; overdraw beyond ten goes to that player's discard.

## Controls and rules

- Select a resource or creature in your hand and press **Gioca selezionata**, or drag it to your resources or battlefield. You can play one resource each turn. It immediately adds one available and maximum energy, up to ten; energy refills at the start of your turn.
- Creatures and spells cost energy and can be played in **Principale**. There are four creature spaces per player.
- Select Dardo, then click an enemy creature or **Avversario (bersaglio)** to deal three damage. **Gioca selezionata** also targets the opponent directly for Dardo.
- Press **Fase successiva** to enter **Combattimento**. Select a ready creature, then an enemy creature or **Avversario**. Creatures cannot attack on the turn they enter and attack once per turn. Direct attacks require an empty enemy field. Creature combat deals simultaneous damage; damage persists and dead creatures go to their owner's discard.
- Press **Termina turno** to skip the remaining phases. Begin, draw and end phases resolve automatically. At zero life a player loses.
- **Nuova partita** works during the computer's turn and cancels pending decisions.

Card faces reuse the existing French-card artwork. The overlay supplies the actual game title, cost, attack/remaining health and a check mark for a ready creature. Artwork rank and suit have no game effect.

## Extending the template

`MatchState` owns logical card instances, player zones, phase and resources without scene references. `MatchRules.start(definitions, seed, config)` builds the decks from each JSON definition's `copies`. `get_legal_actions()` lists available actions; `apply_action(player_id, action)` rejects invalid actions without mutation and returns resolution events for accepted actions. Actions are dictionaries: `play` or `attack` with `card` and `target` instance IDs (`-1` means opposing player), or `advance` / `end` without parameters.

`TurnManager.submit()` is the common entrypoint for human and AI actions and emits `phase_changed`, `action_resolved` and `match_finished`. The scene reflects resulting zones; it never pays costs or computes damage. Its drop zones validate before committing and its card views forward selections. Animations are presentation only.

Edit `default_config.tres` for life, opening hand, hand limit, creature capacity (up to four) and energy cap. The definitions in `card_info/` preserve the framework's `name` and `front_image` fields and add `title`, `copies`, `type`, `cost` and type-specific `attack`/`health` or `damage`. The supported types are `resource`, `unit` and direct-damage `spell`. Adding other effects requires extending the rules and legal-target generation together; this version has no trigger system or responses during the opposing turn.

## AI

`OpponentAI.choose_action(observation, legal_actions)` receives public information plus its own hand, never deck order or the opposing hand's card definitions. All actions pass through the same rules as human actions.

- `EasyAI`: seeded random legal choices, including passing.
- `NormalAI`: evaluates every immediate resulting position.
- `HardAI`: breadth-first search of its own turn, up to three actions and 128 simulated states per decision. It does not predict hidden cards or search an opponent's future turn.

Edit `ai/default_profile.tres` for evaluation weights and search limits. The evaluation uses life, board attack/health, hand count, maximum energy and remaining energy, with terminal wins/losses overriding material. `computer_delay` controls presentation speed separately. The chosen strategy applies on a new match.

## Validation

No dependencies are required beyond Godot 4.6+:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/test_duel.gd
godot --headless --path . --script res://tests/test_duel_scene.gd
```

The rules runner checks legality, costs, combat, deck-out, overdraw, hidden information, tactical AI choices, card conservation and deterministic replays across 250 automatic games. The scene runner checks presentation, selections, valid/invalid drops, CPU turns and restart cancellation. Both exit nonzero on failure. `-- --verify-failure` deliberately fails the rules runner to verify that contract.
