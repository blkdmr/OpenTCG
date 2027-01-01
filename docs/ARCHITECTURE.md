# Match architecture

Rules, enemy AI, decks and online play are modules. `ModuleRegistry` reads `modules/modules.cfg`, loads one entry script per slot and checks it against the contracts in `game/modules/`; the board passes the results to the session. `game/` names only contracts (`RulesEngine`, `Opponent`, `DeckStore`, `DeckEditor`, `OnlineLobby`, `MultiplayerProvider`), never a module's files, and modules never name each other. `MatchRules`, `EnemyAI`, `DeckLibrary`, `MatchLobby` and `GDSyncProvider` below are the supplied implementations. See [ADR 0005](adr/0005-modules.md).

Card keywords and effects are data read by the rules module (`card_effects.gd`) and resolved through one queue in `MatchRules`. See [ADR 0006](adr/0006-card-effects.md).

**Implemented:** one session, rule engine and board for offline AI and provider-based host/client matches. The lobby, protocol and online board are tested with a simulated provider and separate real GD-Sync processes.
**Pending verification:** cloud relay, dashboard quotas and Windows/Linux cross-network play. See the [roadmap](MULTIPLAYER_ROADMAP.md).

```mermaid
flowchart TD
    Menu[AI / Online menu and shared decks] --> Session[MatchSession]
    Menu --> Lobby[Shared lobby and Ready]
    Lobby --> Session
    Board[Single board: input and presentation] -->|opaque actions| Session
    Session -->|filtered view| Board
    Session --> Turns[TurnManager]
    Turns --> Rules[MatchRules]
    Rules --> State[Complete MatchState]
    Session -->|observation and legal actions| AI[Configurable EnemyAI minimax]
    AI -->|internal action| Session
    Session --> Projection[MatchProtocol projection and snapshot codec]
    Session --> Provider[MultiplayerProvider contract]
    Provider --> GD[GDSyncProvider and supplied SDK 1.0.2]
    Board --> Cards[CardManager and shared containers]
```

`MatchSession` has explicit `OFFLINE_AI`, `ONLINE_HOST` and `ONLINE_CLIENT` roles. Only authoritative roles own `TurnManager`; only offline AI creates an opponent and pausable timer. Clients own a local snapshot and pending request. Human actions are checked against the local view and translated back to internal IDs on the authority. AI retains its existing observation/action contract. Local, remote and AI actions reach `_apply_action()` and then the same `TurnManager` validator. Surrender uses that authority as well.

Each accepted action refreshes the projection, increments its revision and checks the current turn. Only an AI turn schedules the timer. Closing or restarting stops the timer and disconnects the old authority before releasing it. Offline pause freezes the delay.

`MatchProtocol` constructs plain dictionaries containing public zones, the observer's hand, counts, stats, turn, result and local legal actions. It assigns independent random tokens when cards become visible. Neither deck order nor the opponent's hand identities enter the projection. Internal `MatchState` and AI observations remain scene independent.

The board reads `session.view`, `available_actions` and `input_enabled`, submits visible actions and handles view, rejection, result and interruption signals. Logical seats are mapped to visual sides: the local player always uses the bottom hand, avatar and controls. Anonymous back nodes contain no card name, definition, illustration or internal ID. Online menus block local actions without globally pausing reception.

`MatchLobby` shares `DeckLibrary`, compares public rules/catalog/configuration fingerprints, validates the guest's deck and manages Ready. The host's private deck is never sent to the guest. Starting closes admission and transfers the provider to the existing session. The initial snapshot is acknowledged before input is enabled.

`MultiplayerProvider` defines reliable targeted delivery and verified sender IDs, separately from logical seats. The production `GDSyncProvider` is created by the online module. It enables protected reliable targeted calls and exposes only `/root/GDSync/OpenTCGProtocol` for application messages. SDK admission is reported to the lobby after the host and local participant are known, matching the SDK's asynchronous signal order. Creation retries respect its three-second cooldown.

`/root/GDSync` starts as an empty Node. Its scene stays in `game/multiplayer/`, outside the replaceable folder, because the SDK needs the global autoload and a missing autoload file would stop the project from starting. The adapter attaches the supplied SDK script and initializes its controllers only when a connection is requested. Closing stops the service, disables/frees its controllers and restores the empty autoload. This preserves offline entry without keys, provider startup or network activity. `tests/simulated_provider.gd` remains test-only. Implementation is authorized by [ADR 0004](adr/0004-gdsync-adoption.md); release review belongs to the project owner.
