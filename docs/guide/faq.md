# FAQ and troubleshooting

## Can I sell my game?

The framework code is MIT licensed, including commercial use. Keep the copyright and license
notices (`LICENSE.md` and `core/LICENSE`). Other parts have their own licenses: the
BoldPixels font is CC BY-SA 4.0 the Kenney playing cards are CC0, and
the Nakama SDK in `addons/` is Apache-2.0.

## Do I need an internet connection?

Only for [online play](online.md).

## Playing online says it could not reach the match server

Start the [server](server.md), and check the address in `modules/online/server.cfg`.

## Playing online asks me to log in

Open **Account** in the main menu. It needs a running Nakama: start it as described in
[Online play](online.md), or [play as guests](modules.md#accounts).

## The server refuses my game version or cards

Both sides need the same rules module, cards and match settings. Export or restart the
server after you change any of them.

## Errors about missing types or fonts on first import

Let the import finish, then close and reopen the project.

## A card I added does not appear

Check its `front_image` path and JSON syntax. A card that cannot be loaded is skipped, and
the Output panel names the file.

## My new card is not in my deck

`copies` only builds the starter deck. Add the card in [Manage decks](decks.md).

## My new JSON field does nothing

Fields need [rule code](game-rules.md). To show one on screen, also add it to
`build_view()` in `shared/match/match_protocol.gd`.

## My opponent is missing from the menu

One of its files is invalid. The Output panel says which. Check that `deck.csv.import` was
copied with the folder.

## The menu says a module is not installed

Its folder is missing or has no `module.cfg`. Check `modules/modules.cfg` and see
[Modules](modules.md).

## The lobby says online play is not configured

Follow the [online setup](online.md#setup).

## Where do I report a bug?

Open an [issue](https://github.com/blkdmr/OpenTCG/issues) with steps to reproduce, your
Godot version and the relevant log. Remove any keys first.
