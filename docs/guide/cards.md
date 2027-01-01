# Cards

Every card is a JSON file in `data/cards/`, and the game loads all of them when it starts.

## Add a card

Copy `data/cards/soldier.json` to `data/cards/scout.json`:

```json
{
  "name": "scout",
  "title": "Scout",
  "type": "unit",
  "cost": 1,
  "copies": 2,
  "attack": 1,
  "health": 2,
  "effect_text": "A light unit for the front line.",
  "flavour_text": "First to the field.",
  "front_image": "../src/soldier.svg"
}
```

Press **F5**. Scout is now in the deck builder catalog.

| Field | Meaning |
| --- | --- |
| `name` | Unique ID. Must match the filename |
| `title` | Name shown on the card |
| `type` | `resource`, `unit` or `spell` |
| `cost` | Energy needed (units and spells) |
| `attack`, `health` | Unit stats |
| `damage` | Spell damage to a chosen enemy. Short form of one effect |
| `keywords` | Abilities of a unit, see [Keywords](#keywords) |
| `effects` | What a card does, see [Effects](#effects) |
| `copies` | Copies in the starter deck. 0 leaves it out |
| `front_image` | Artwork path, relative to `assets/cards/` |
| `effect_text`, `flavour_text` | Text shown when hovering the card |

![Card inspector](images/card-details.webp)

> [!WARNING]
> **Text is not behavior.**
> `effect_text` only describes the card: write it to match `keywords` and `effects`. Any other
> new field does nothing until the [rule engine](game-rules.md) handles it.

## Keywords

Give a unit one or more abilities without writing code:

```json
"keywords": ["haste", "lifesteal"]
```

| Keyword | Rule |
| --- | --- |
| `haste` | Can attack on the turn it enters play |
| `taunt` | Enemies must attack it before other units or the player |
| `evasive` | Can attack the player even if they have units, unless one has `taunt` |
| `defender` | Cannot attack |
| `barrier` | Prevents the first damage dealt to it, then is used up |
| `lifesteal` | Its combat damage also restores its owner's life |
| `lethal` | Destroys any unit it deals combat damage to |
| `pierce` | When it attacks, damage beyond the unit's life hits the player |
| `first_strike` | Strikes first. A unit it destroys does not strike back |
| `double_attack` | Can attack twice each turn |
| `stealth` | Cannot be attacked or chosen by enemy spells until it attacks. Meanwhile it does not protect its player |
| `ward` | Cannot be chosen by enemy spells. Effects on all units still reach it |
| `regeneration` | Returns to full life at the start of its owner's turn |

Damage stopped by `barrier` does not trigger `lifesteal`, `lethal` or `pierce`. `stealth`
suspends `taunt`. Two units with `first_strike` hit each other at the same time.

## Effects

`effects` is a list, resolved in order. This spell hits every enemy unit and draws a card:

```json
"effects": [
  {"type": "damage", "amount": 2, "target": "enemy_units"},
  {"type": "draw", "amount": 1}
]
```

| Type | Fields | Result |
| --- | --- | --- |
| `damage` | `amount`, `target` | Deals damage |
| `heal` | `amount`, `target` | Restores life, up to the maximum |
| `buff` | `attack`, `health`, `target` | Changes a unit permanently. Negative numbers weaken it |
| `draw` | `amount` | Its owner draws cards |
| `summon` | `card`, `count` | Puts units into play for its owner, while there is room |

| Target | Meaning | Allowed in |
| --- | --- | --- |
| `chosen_enemy` | An enemy unit or the opponent, picked by the player | Spells, not `buff` |
| `chosen_enemy_unit`, `chosen_friendly_unit` | A unit picked by the player | Spells |
| `enemy_units`, `friendly_units`, `all_units` | Every unit on that side or both | All |
| `enemy_player`, `friendly_player` | A player | All, not `buff` |
| `self` | The unit with the effect | Units |

A spell can use only one kind of chosen target. Its effects then apply to the same choice.

Units resolve their effects when played from the hand. Add `"trigger": "death"` to resolve one
when the unit dies instead:

```json
"effects": [
  {"trigger": "death", "type": "heal", "amount": 3, "target": "friendly_player"}
]
```

Summoned units do not resolve their play effects.

The supplied cards with `"copies": 0` show every keyword and effect. Add them to a deck in
[Manage decks](decks.md), or play against **Normal - Warden**, who uses many of them.

If a keyword or effect is written wrong, the game leaves the card out and the Output panel
says why.

## Where new cards appear

`copies` affects the **starter deck** only. If you already saved your own decks, add the
card in [Manage decks](decks.md). AI opponents use their own
[deck lists](opponents.md), so add the card there too if they should play it.

## Add artwork

Put an SVG or PNG in `assets/cards/` and set `front_image` to its filename. The supplied
cards use `"../src/....svg"` to reach the pixel art in `assets/src/`. The `.aseprite` files
there are editable sources: export them before use.

If a card's artwork or JSON cannot be loaded, the game skips that card and the Output panel
names the failing file.
