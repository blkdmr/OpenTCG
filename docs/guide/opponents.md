# AI opponents

Each opponent is a folder in `data/enemies/` with two files. You can add one without writing
code.

## Create one

1. Duplicate `data/enemies/normal/`, including `deck.csv.import`.
2. Edit `deck.csv`, using card IDs from `data/cards/`:

    ```csv
    card_id,copies
    resource,8
    soldier,4
    guardian,4
    bolt,4
    ```

3. Edit `behavior.ini`:

    ```ini
    [enemy]
    name="Ember"
    description="Goes straight for your life total."

    [search]
    depth=4
    node_budget=1024

    [style]
    unit_combat=10
    spell_removal=0
    direct_damage=100
    board_development=20
    ```

4. Restart the game. The opponent appears in the menu.

All the sections and fields above are required. The options described below are not. An
invalid opponent is left out of the menu, and the Output panel says which file and field are
wrong. Misspelled fields count as errors.

## Strength

| Setting | Meaning |
| --- | --- |
| `depth` | How many actions ahead it looks (actions, not turns) |
| `node_budget` | Maximum simulated actions per decision |

The supplied levels are Easy (2 / 128), Normal (4 / 1024) and Hard (10 / 2560). Raise both
together: a deeper search needs budget to finish. A larger budget also makes the slowest
decisions longer, and the game waits for them.

When the search reaches its depth during a fight, it follows the remaining attacks before
judging the position. These also use the budget.

## Style

Each value goes from 0 (no preference) to 100 (strong). They are independent and never
forbid a move.

| Setting | Prefers |
| --- | --- |
| `unit_combat` | Good attacks against units |
| `spell_removal` | Spells on enemy units |
| `direct_damage` | Damage to your life total |
| `board_development` | Deploying units |

`impact` is optional and goes from 0 to 10 (default 1). It multiplies the effect of the whole
style. With 1 the style mostly settles close choices; with 3 or 4 it is plain to see.

## Priorities

These optional sections change what the opponent values. They go at the end of `behavior.ini`,
and you list only what you want to change.

```ini
[weights]
own_life=7
enemy_life=8

[keywords]
taunt=4

[cards]
captain=4
storm=-5

[targets]
leech=4
```

**`[weights]`** says how much each point is worth, from 0 to 100:

| Field | Value of | Default |
| --- | --- | --- |
| `own_life`, `enemy_life` | One life point | 5 |
| `own_units`, `enemy_units` | One point of attack or health of a unit in play | 2 |
| `hand` | One card in hand | 1 |
| `max_energy` | One point of maximum energy | 3 |
| `energy` | One point of unspent energy | 0.5 |

A high `enemy_life` makes a racer, a high `own_life` a defender, and a high `enemy_units`
someone who clears the table.

**`[keywords]`** is the value of a [keyword](cards.md#keywords) on a unit in play, yours or
theirs, from -20 to 20. Keywords you do not list are worth 1.

**`[cards]`** is a bonus for playing a card, from -20 to 20. With a negative value the
opponent saves the card until its result is worth it.

**`[targets]`** is the extra value of removing one of your units, from 0 to 20.

Cards are named by their ID, the file name in `data/cards/` without `.json`. Cards that do not
exist, and keywords that no card has, are errors.

## Phases

A phase changes the priorities during the match. Add as many as you like, each with its own
name:

```ini
[phase.desperate]
own_life_below=8
weights/own_life=10

[phase.finish]
enemy_life_below=10
turn_from=6
style/direct_damage=100
weights/enemy_life=12
```

| Condition | True when |
| --- | --- |
| `own_life_below` | The opponent has less life than this |
| `enemy_life_below` | You have less life than this |
| `turn_from` | The match has reached this turn. Both players' turns count |
| `energy_from` | The opponent's maximum energy is at least this |

A phase needs at least one condition, and applies while all of its conditions are true. If
several apply, the first in the file wins. The other lines are `section/field=value`, for
`style`, `weights`, `keywords`, `cards` and `targets`. Everything else keeps its normal value.

## Supplied characters

| Opponent | Character |
| --- | --- |
| Easy, Normal, Hard | Neutral, with the starter deck |
| Easy - Ember | Races for your life total, more so when you are hurt |
| Easy - Rook | Attacks your units whenever the trade looks good |
| Normal - Alder | Builds an army, then marches at five energy |
| Normal - Mira | Clears your units and saves her storms |
| Normal - Warden | Values keywords, and hunts yours |
| Hard - Bastion | Protects its life total, then strikes back when you weaken |
| Hard - Vex | Removes your threats, then ends with direct damage |

Open their `behavior.ini` files for working examples.

## Check the balance

With the source repository, play many matches between two opponents and read the results:

```bash
godot --headless --path . --script tests/ai_arena.gd -- a=easy_ember b=normal games=100
```

It prints wins, time per decision, and how often each side attacks, trades and uses spells.
Add `deck=normal` to give both the same deck and compare only their behavior.

## Fairness

The AI sees its own hand and the public table. It does not see your hand or either deck
order. It works offline, and the same position gives the same choice. For the search and
scoring details, read `modules/enemy_ai/enemy_ai.gd`. The options are
read in `modules/enemy_ai/behavior.gd`.
