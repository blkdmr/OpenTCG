# Multiplayer implementation status

**Implemented:** shared offline/host/client session, lobby UI, protocol, one board and the GD-Sync adapter. **Verified:** simulations and separate real SDK processes using its local transport. Cloud play requires the project client keys and external validation. Implementation is authorized by [ADR 0004](adr/0004-gdsync-adoption.md). The [root design](../MULTIPLAYER.md) describes the full MVP.

## Session and privacy

`MatchSession` has `OFFLINE_AI`, `ONLINE_HOST` and `ONLINE_CLIENT` roles. Offline mode retains existing AI strategies/profiles, seed, delay and pause without constructing a provider. The host owns the same rules and randomness. Clients have no `TurnManager`, AI, internal card IDs, seed or complete state.

The shared view contains public cards, the observer's hand, public stats, deck/hand counts, turn, phase, result and local legal actions. Opaque tokens remain stable within one observer's match, independently of definitions and shuffle order. Anonymous backs have no real card name, definition or artwork. Both logical seats use the same inspector, selection, dragging, graveyards and results.

## Provider and lobby

`MultiplayerProvider` defines explicit connection, private two-player room creation/joining, admission closure, reliable targeted bytes, verified sender IDs, membership, interruption and resource release. Provider IDs remain separate from seats. No provider is initialized by AI mode. `GDSyncProvider` implements it with the supplied SDK. `tests/simulated_provider.gd` implements it only for deterministic tests.

The lobby uses eight-character unambiguous codes, at most three collision attempts and immediate creator admission after confirmation. It compares protocol/catalog/configuration fingerprints, validates positive integer deck quantities before the existing deck rules, and requires both participants to confirm Ready. A deck change cancels that participant's Ready. Invalid drafts block readiness; the room stays available for choosing a valid deck. Valid choices share deck preferences with offline mode.

Only the guest sends its private deck to the authority; the host never sends its own composition to the guest. The host closes admission before initializing both validated decks. The session takes over the provider, and both participants acknowledge the first view before input is enabled.

## Application messages

Lobby messages are `hello`, `deck`, `ready` and `lobby_state`. Match messages are `start`, `action`, `surrender`, `update`, `reject`, `resync_request` and `finished`. Plain envelopes contain protocol version, match ID, request ID, revision, type and payload. The codec rejects malformed structures and messages exceeding 64 KiB, with object deserialization disabled.

The session checks the provider-supplied sender, bound membership and match before invoking rules. The authority deduplicates requests; stale revisions receive a rejection and complete current view. All accepted local and remote intents use the same application point and validator. Only one client request may be pending. After 15 seconds without a response, the client requests resynchronization; another 15 seconds interrupts the match. Resynchronization invalidates an unprocessed pending intent so a late copy cannot apply afterward. There is no turn timer.

Snapshots replace views. No public event applies the same transition again. Victory and surrender produce a shared result once. Service loss, disconnection or unexpected host change interrupts an unfinished match without persistent results or an AI fallback. Online menus block local interaction while reception continues; only offline pause freezes gameplay and AI delay.

## Integration and remaining checks

The main menu offers AI and Online, with `online_provider_scene` configured to GD-Sync. Configure the project client keys as described in [DEPENDENCIES.md](DEPENDENCIES.md). Missing configuration produces an explicit lobby error without initializing the SDK. The board's `open_online(provider)` remains transport-independent.

The SDK is loaded only on connection. The editor plugin is intentionally disabled so it cannot replace the inert autoload or initialize services during offline entry. Creation joins immediately on confirmation; participant signals are normalized before admission is published. Only the protocol receiver is exposed, and every received packet uses the SDK's sender identity and current membership.

The simulated-provider runner verifies complete matches, equivalent rule transitions, privacy, duplicates, stale/malformed messages, acknowledgement, resynchronization, timeouts, codes, Ready, custom decks, lobby handoff, second-seat controls and AI → online → AI. It does not establish real internet connectivity, service-verified identity or Windows/Linux interoperability.

Separate real SDK processes additionally pass complete play, surrender, disconnection and refused late admission; both sides agree on final revisions and results and return to offline AI. The Windows `OpenTCG` and `Linux` presets generate native builds with matching 4.7.2 templates; the Linux build is smoke-tested headlessly. CI is configured for both operating systems. Windows execution, CI execution on GitHub, cloud relay, cross-network play and dashboard quotas remain unverified locally. Friendly host authority means the host can inspect both hands; trusted servers, reconnection and host migration are future work. See [testing](TESTING.md), [dependencies](DEPENDENCIES.md) and the [roadmap](MULTIPLAYER_ROADMAP.md).
