# Game rules

All rules live in `modules/rules/match_rules.gd`. Two functions matter most:

- `get_legal_actions()` lists what the active player may do **now**.
- `apply_action()` carries out one of those actions.

Anything not in the list is rejected. The board, the AI and online play all use these two
functions, so a rule you change there applies everywhere.

Many abilities need no code: see [keywords](cards.md#keywords) and
[effects](cards.md#effects). Write code when you need a mechanic they do not cover.

## Example: a new keyword

Let's add `fury`: the unit gains +1 attack each time it attacks.

**1. Name it.** Add it to `KEYWORDS` in `modules/rules/card_effects.gd`, so that cards can use it:

```gdscript
const KEYWORDS: Array[String] = ["haste", ..., "fury"]
```

**2. Apply the rule.** In `match_rules.gd`, add two lines to `_attack()`, before the damage:

```gdscript
if CardEffects.has_keyword(attacker, "fury"):
    attacker.attack += 1
```

**3. Use it.** Write `"keywords": ["fury"]` in a unit's JSON file, then play it and attack.

The card inspector shows the keyword, and the AI needs no change, because it simulates moves
with these same rules.

A new effect works the same way: list its fields in `FIELDS` and handle its type in
`_apply_effect()`.

## When a mechanic needs more

| If your mechanic... | Also edit |
| --- | --- |
| Adds a new choice or target | `get_legal_actions()` |
| Adds a field the board must show | The field list in `build_view()` (`match_protocol.gd`) and `_render()` in `main.gd` |
| Adds a new card type or action type | `match_protocol.gd` validation, used by online play |
| Adds a new zone or player value | `match_state.gd`, `match_rules.gd`, the protocol and the board |
| Changes what a good move looks like | The evaluation in `modules/enemy_ai/enemy_ai.gd` |

> [!NOTE]
> The board only sees the fields listed in `build_view()`. If a new JSON field never
> shows up on screen, that list is the first place to look.

If you play online, also raise `version` in `modules/rules/module.cfg`: the lobby compares it, so
that players with different rules cannot start a match.

After changing rules, [run the tests](testing-and-export.md). `tests/test_duel.gd` shows
how to set up a situation and check the outcome without opening the game.
