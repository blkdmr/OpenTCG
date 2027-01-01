# Game rules

All rules live in `modules/rules/match_rules.gd`. Two functions matter most:

- `get_legal_actions()` lists what the active player may do **now**.
- `apply_action()` carries out one of those actions.

Anything not in the list is rejected. The board, the AI and online play all use these two
functions, so a rule you change there applies everywhere.

## Example: units with haste

Let's add units that can attack on the turn they enter play.

**1. Add the data.** In a unit's JSON file:

```json
"haste": true
```

**2. Apply the rule.** In `apply_action()`, find the `"unit"` branch and change one line:

```gdscript
"unit":
    player.board.append(action.card)
    card.ready = bool(card.get("haste", false))  # was: false
```

**3. Run it.** Play the unit, press **Combat** and attack with it.

The AI needs no change, because it simulates moves with these same rules.

## When a mechanic needs more

| If your mechanic... | Also edit |
| --- | --- |
| Adds a new choice or target | `get_legal_actions()` |
| Adds a field the board must show | The field list in `build_view()` (`match_protocol.gd`) and `_render()` in `main.gd` |
| Adds a new card type or action type | `match_protocol.gd` validation, used by online play |
| Adds a new zone or player value | `match_state.gd`, `match_rules.gd`, the protocol and the board |
| Changes what a good move looks like | The evaluation in `modules/enemy_ai/enemy_ai.gd` |

!!! note
    The board only sees the fields listed in `build_view()`. If a new JSON field never
    shows up on screen, that list is the first place to look.

If you play online, also raise `version` in `modules/rules/module.cfg`: the lobby compares it, so
that players with different rules cannot start a match.

After changing rules, [run the tests](testing-and-export.md). `tests/test_duel.gd` shows
how to set up a situation and check the outcome without opening the game.
