# How it works

One board and one rule engine serve both offline and online matches. The board never changes
the game itself: it asks, and the session answers with a new view.

```mermaid
flowchart TD
    Board["Board<br>input and drawing"] -->|chosen action| Session[MatchSession]
    AI[EnemyAI] -->|chosen action| Session
    Session --> Turns["TurnManager<br>validates"]
    Turns --> Rules[MatchRules]
    Rules --> State["MatchState<br>complete game"]
    Session -->|filtered view| Board
```

## The loop of a match

1. `MatchRules.start()` builds and shuffles both decks, rolls the dice and deals the hands.
2. The session builds a **view** for the player: public cards, their own hand, counts, and
   the list of **actions** that are legal right now.
3. The board draws that view. The player picks one of the listed actions.
4. `TurnManager` checks it, `MatchRules` applies it, and a new view is built.
5. On the AI's turn, `EnemyAI` picks an action, which goes through the same check.

This repeats until a view has a winner. Online, steps 1 and 4 happen on the
[match server](server.md): the session sends the chosen action and receives the next view.

An action is a small dictionary:

```gdscript
{"type": "play", "card": 12, "target": -1}    # -1: no target, or the opposing player
{"type": "attack", "card": 12, "target": 7}
{"type": "advance"}                           # main -> combat
{"type": "end"}                               # pass the turn
```

## Who does what

| Piece | File | Job |
| --- | --- | --- |
| Board | `client/board/main.gd` | Menus, input, drawing the view |
| Session | `client/match/match_session.gd` | Connects board, rules, AI and network |
| Server match | `server/server_match.gd` | Runs the rules for two online players |
| Turn manager | `shared/match/turn_manager.gd` | Single entry point for every action |
| Rules | `modules/rules/match_rules.gd` | Legal actions and their effects |
| State | `shared/match/match_state.gd` | Plain data, no scene nodes |
| Protocol | `shared/match/match_protocol.gd` | Builds filtered views and network messages |
| AI | `modules/enemy_ai/enemy_ai.gd` | Chooses from the legal actions |
| Module loader | `shared/modules/module_registry.gd` | Finds the folder of each replaceable part |

Rules, AI, decks and online play are [modules](modules.md): you can swap each folder for
another version.

## Client, server and shared

`client/` and `server/` never use each other's files, and both use `shared/`. Each build
leaves out the other side, so server code never reaches a player. A module can have a part
for each side.

## Three habits to keep

- **Rules decide, the board displays.** Do not compute costs or damage in the board.
- **Hidden stays hidden.** The view never contains deck order or the opponent's hand, and it
  replaces internal card IDs with random tokens.
- **`core/` knows nothing about your game.** Put game-specific behavior in `client/`, usually
  by subclassing `Card`, `CardContainer` or `CardFactory`.

To build a different kind of card game, keep `core/` and replace the state, protocol and
board, in `shared/` and `client/`, together with the rules and AI modules.
