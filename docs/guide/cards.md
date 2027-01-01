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
| `damage` | Spell damage |
| `copies` | Copies in the starter deck |
| `front_image` | Artwork path, relative to `assets/cards/` |
| `effect_text`, `flavour_text` | Text shown when hovering the card |

![Card inspector](images/card-details.webp)

> [!WARNING]
> **Text is not behavior.**
> `effect_text` only describes the card. A new field or effect does nothing until the
> [rule engine](game-rules.md) handles it.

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
