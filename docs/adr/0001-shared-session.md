# ADR 0001: One session and rule engine

**Status:** Accepted; since [ADR 0007](0007-match-server.md) the server runs online matches with the same engine, and the session is their client. Originally: offline and provider-based host/client paths implemented, tested in simulation and with separate real SDK processes using local transport.

The board previously owned complete state access and AI waits. That coupling would duplicate coordination for online matches.

Use one `MatchSession` between presentation and `TurnManager`. Human input and existing AI strategies reach one internal application point. The session owns AI scheduling and match lifecycle; the board handles presentation and input using a filtered view. Keep `core/` and AI algorithms independent of providers.

Offline AI remains a permanent mode and initializes no networking. Online roles share the rule engine and board through a provider contract. The production adapter is implemented under the owner's authorization recorded in [ADR 0004](0004-gdsync-adoption.md). Do not add a fake offline transport or session subclasses.
