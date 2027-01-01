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

All sections and fields are required. An invalid opponent is left out of the menu, and the
Output panel says which file is wrong.

## Strength

| Setting | Meaning |
| --- | --- |
| `depth` | How many actions ahead it looks (actions, not turns) |
| `node_budget` | Maximum simulated actions per decision |

The supplied levels are Easy (2 / 128), Normal (4 / 1024) and Hard (8 / 4096). Raise both
together: a deeper search needs budget to finish.

## Style

Each value goes from 0 (no preference) to 100 (strong). They are independent and never
forbid a move.

| Setting | Prefers |
| --- | --- |
| `unit_combat` | Good attacks against units |
| `spell_removal` | Spells on enemy units |
| `direct_damage` | Damage to your life total |
| `board_development` | Deploying units |

## Fairness

The AI sees its own hand and the public table. It does not see your hand or either deck
order. It works offline, and the same position gives the same choice. For the search and
scoring details, read `modules/enemy_ai/enemy_ai.gd`.
