# OpenTCG guide

OpenTCG is a free, MIT-licensed framework for 2D trading card games in Godot 4. You get a
playable duel, a deck builder, AI opponents and one-on-one online play. It is an editable
project rather than a plugin: you change its files directly.

![The included card duel](images/duel.webp)

This guide explains how the pieces fit together and where to make each change. For exact
behavior, it points you to the source files.

## Where to go

| I want to... | Read |
| --- | --- |
| Run the game for the first time | [Getting started](getting-started.md) |
| Understand the structure before editing | [How it works](how-it-works.md) |
| Learn how the included duel is played | [Rules of the duel](duel-rules.md) |
| Add or change cards | [Cards](cards.md) |
| Add a mechanic | [Game rules](game-rules.md) |
| Build and manage decks | [Decks](decks.md) |
| Create an opponent | [AI opponents](opponents.md) |
| Install another AI, rule set or other part | [Modules](modules.md) |
| Restyle cards and the table | [Look and layout](appearance.md) |
| Play against other people | [Online play](online.md) |
| Run or extend the server | [Match server](server.md) |
| Build an executable | [Test and export](testing-and-export.md) |
| Look up a class or method | [Core API](api.md) |
| Fix a problem | [FAQ and troubleshooting](faq.md) |
| See what changed | [Changelog](changelog.md) |

## What is not included

There is no campaign, in-game currency or card collection. Cards combine the supplied
[keywords and effects](cards.md#keywords); any other mechanic is GDScript you write in the
[rule engine](game-rules.md).
