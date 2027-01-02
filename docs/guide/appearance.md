# Look and layout

| To change | Edit |
| --- | --- |
| Card layout | `client/cards/battle_card.tscn` |
| Card back and data folders | `client/cards/card_factory.tscn` |
| Card frames | `assets/src/card-frame-front.svg`, `card-frame-back.svg` |
| Table and HUD | `client/board/main.tscn` |
| Colors, panels, buttons | `client/ui/duel_theme.tres` |
| Font | **Project Settings > GUI > Theme > Custom Font** |

## Cards

`_render()` in `client/board/main.gd` fills each card: title, cost, attack and health. It finds
those nodes by name (`%CardTitle`, `%Cost`, `%Attack`, `%Health`, `%Art`,
`%UnavailableOverlay`), so keep the names when you rearrange the card.

`card_factory.tscn` sets the card scene, the card back, and where to find data
(`card_info_dir`) and artwork (`card_asset_dir`).

## Table

The table is built from the hands and piles in `core/`. When you add your own, place the
`CardManager` above them in the scene tree. See the [Core API](api.md).

## Font license

The included BoldPixels font by Yuki is licensed under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Keep the attribution if you
ship it.
