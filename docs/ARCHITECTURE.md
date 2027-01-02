# Match architecture

One Godot project builds two programs. `shared/` holds what both need, and neither side uses the other's files; `tests/test_modules.gd` enforces it.

| Folder | May use |
| --- | --- |
| `core/` | itself |
| `shared/` | itself |
| `client/` | `core/`, `shared/` |
| `server/` | `shared/` |

```mermaid
flowchart TD
    Menu[AI / Online menu and shared decks] --> Session[MatchSession]
    Menu --> Lobby[Online lobby]
    Lobby --> Session
    Board[Single board: input and presentation] -->|opaque actions| Session
    Session -->|filtered view| Board
    Session -->|offline| Turns[TurnManager]
    Turns --> Rules[MatchRules]
    Rules --> State[Complete MatchState]
    Session -->|observation and legal actions| AI[EnemyAI minimax]
    Session -->|online| Provider[MultiplayerProvider]
    Provider <-->|WebSocket| Transport[ServerTransport]
    Transport --> Server[GameServer]
    Server --> Accounts[AccountsServerModule]
    Server --> Matchmaker[Matchmaker]
    Server --> Match[ServerMatch]
    Match --> Turns2[TurnManager and MatchRules]
    Accounts -->|HTTP| Nakama[Nakama and PostgreSQL]
```

## Modules

Rules, enemy AI, decks, online play and accounts are modules. `ModuleRegistry` reads `modules/modules.cfg` and loads one entry script per slot: `entry` on the client, `server_entry` on the server. `ClientModules` and `ServerModules` name the contract of each slot for their side. `client/`, `server/` and `shared/` name only contracts, never a module's files, and modules never name each other. `MatchRules`, `EnemyAI`, `DeckLibrary`, the lobby and the WebSocket classes are the supplied implementations. See [ADR 0005](adr/0005-modules.md) and [ADR 0007](adr/0007-match-server.md).

Card keywords and effects are data read by the rules module (`card_effects.gd`) and resolved through one queue in `MatchRules`. See [ADR 0006](adr/0006-card-effects.md).

## Client

`MatchSession` has the roles `OFFLINE_AI` and `ONLINE_CLIENT`. Offline it owns a `TurnManager`, an opponent and a pausable timer. Online it owns a snapshot and at most one pending request, and never rules, an AI, internal IDs or the seed. Human actions are checked against the local view first. Local and AI actions reach `_apply_action()` and the same `TurnManager` validator.

The board reads `session.view`, `available_actions` and `input_enabled`, submits visible actions and handles view, rejection, result and interruption signals. Logical seats are mapped to visual sides: the local player always uses the bottom hand, avatar and controls. Anonymous back nodes contain no card name, definition, illustration or internal ID. Online menus block local actions without pausing reception.

## Server

`GameServer` admits connections, asks the accounts module to verify each token, validates decks with the decks module and gives waiting players to the `Matchmaker`. It starts a `ServerMatch` for each pair, and announces results through `ServerContext.match_finished`. A module that fails to load stops the process: continuing could admit players who were never identified.

`ServerMatch` owns the `TurnManager` and one `MatchProtocol` per seat. Every accepted action increments the revision and sends each player their own view.

`MatchProtocol` constructs plain dictionaries containing public zones, the observer's hand, counts, stats, turn, result and legal actions. It assigns independent random tokens when cards become visible. Neither deck order nor the opponent's hand identities enter the projection.

Player data belongs to the accounts module. Its contract has identity, reads and atomic updates, so the core names no database or service.
