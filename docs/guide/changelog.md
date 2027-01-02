# Changelog

## Current work (unreleased)

- One match session shared by offline and online play, with filtered player views.
- Configurable minimax opponents, with their own decks, priorities and
  [phases](opponents.md#phases) set in `behavior.ini`.
- Deck builder with independent decks for both players.
- Online matches run on a [match server](server.md) written in GDScript, with a queue and
  private rooms. It replaces GD-Sync, where one player was the host.
- The project is split into `client/`, `server/` and `shared/`, and modules can have a part
  for each side.
- Linux and Windows export presets and source packaging.
- Rules, AI, decks and online play are replaceable [modules](modules.md).
- Thirteen [keywords](cards.md#keywords) and five [effects](cards.md#effects) defined in card
  files, with 14 example cards and an opponent, Warden, who uses them.
- Accounts, cloud decks and a record of online results, stored by Nakama in PostgreSQL.

## History

OpenTCG builds on [Card Framework](https://github.com/chun92/card-framework) 1.4.0. Its
release history is in the
[full changelog](https://github.com/blkdmr/OpenTCG/blob/main/docs/CHANGELOG.md), and later
changes are in the [commit history](https://github.com/blkdmr/OpenTCG/commits/main/).
