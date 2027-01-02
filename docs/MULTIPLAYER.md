# Online protocol and status

A dedicated server runs every online match. See [ADR 0007](adr/0007-match-server.md) for the reasons and the [guide](guide/server.md) for running it.

## Messages

Plain envelopes contain protocol version, match ID, request ID, revision, type and payload. `MatchProtocol` rejects malformed structures before any other code sees them, with object deserialization disabled. Requests are limited to 64 KiB and messages to clients to 256 KiB.

| Phase | To the server | To the client |
| --- | --- | --- |
| Lobby (match ID `lobby`) | `hello`, `queue`, `create_room`, `join_room` | `welcome`, `waiting`, `error` |
| Match | `start` (acknowledgement), `action`, `surrender`, `resync_request` | `start`, `update`, `reject`, `finished`, `cancelled` |

1. `hello` carries a fingerprint of protocol-relevant content (rules module and version, cards, match settings) and the account token. A different fingerprint or a refused token closes the connection.
2. The player sends a deck with `queue`, `create_room` or `join_room`. The server validates it. The other player never receives it.
3. `start` carries the first view, and gives the match ID and seat. Gameplay begins when both players have acknowledged it.

## Authority

- The transport establishes who sent a message. Nothing in the message does.
- Actions are accepted only if they appear in the sender's current view. Stale revisions receive a rejection with the current view. Request IDs are applied once.
- A client has one pending request. After 15 seconds without an answer it asks to resynchronize, which also invalidates the lost request; after another 15 the match is interrupted locally.
- A view that is never acknowledged is sent again after 15 seconds, and the match is cancelled after another 15, without a result.
- Disconnecting from a started match loses it. A turn longer than the limit is ended by the server.
- A new connection replaces an earlier one of the same account, so nobody plays against themselves.
- Connections that do not log in within 15 seconds or send more than 40 messages in a second are closed.
- The match seed comes from a cryptographic generator, because it determines both decks.

## Status

**Verified:** complete matches, both seats, privacy of every view sent, duplicates, stale and malformed messages, timeouts, disconnection, turn limit, admission, queue and rooms in simulation (`tests/test_multiplayer.gd`); complete matches between separate processes over local WebSockets (`tests/test_server.gd`); login, queue, match and stored result with the exported Linux server, Nakama 3.43.1 and PostgreSQL 16 on one machine; the same with every server in Podman containers.

**Not verified:** the compose file for guests, TLS through a proxy, matches between different networks, and behavior under load.

**Not implemented:** reconnection, ranked pairing, spectators, a visible turn countdown, and more than one server process.
