# Multiplayer roadmap

Status as of 2026-12-24. **Implemented** identifies code; **Verified** identifies checks actually run. Project client keys are required for cloud play. Release/license review remains with the project owner.

| Phase | Implementation | Verification |
| --- | --- | --- |
| 0 — Baseline and adoption | Godot 4.7.2 and supplied SDK 1.0.2; owner authorized implementation | Source manifest and compatibility patches recorded; offline baseline and SDK process tests pass. Cloud quota/account checks remain external. |
| 1 — Shared offline session | One session and rule engine; preserved AI strategies/profiles, seed, delay, pause, restart and results | Rules, scene, deck, layout and session runners pass; SDK entry remains inert until connecting. |
| 2 — Common view and privacy | Observer-specific snapshots, opaque tokens, anonymous backs and local legal actions | Both perspectives, serialization, hidden fields, malformed inputs and equivalent transitions covered. |
| 3 — Lobby | Configured GD-Sync adapter; private codes, immediate creator admission, cooldown/collision retries, fingerprints, decks and Ready | Simulation tests and real SDK local rooms pass. SDK participant/host ordering is normalized before application admission. |
| 4 — Online board | Host/client paths use one board; requests, acknowledgements, deduplication, stale rejection, resynchronization and interruption | Real SDK processes complete matches, surrender, disconnect and reject late admission; results/revisions agree and SDK shutdown restores offline AI. |
| 5 — Distribution | Addon/notices/configuration example packaged without real keys; desktop presets and matching-version CI | Linux/Windows native builds generated and Linux headless startup passes. Fresh source validation is documented in TESTING.md. Windows execution, GitHub CI execution and cross-network relay tests remain external. |

See [TESTING.md](TESTING.md) and [DEPENDENCIES.md](DEPENDENCIES.md). Local SDK transport is an actual plugin/network test, but does not prove cloud reachability or Windows/Linux interoperability on different networks. The implementation is no longer blocked by the earlier licensing gate; [ADR 0004](adr/0004-gdsync-adoption.md) records the owner's explicit instruction.

Remaining external acceptance work:

- Configure one GD-Sync project for both participants and run the cloud scenarios.
- Play on different networks with a Windows/Linux pair; confirm service loss and host-change behavior.
- Confirm the actual free quota and measure relay traffic in the SDK profiler/dashboard. Local application-byte counts are not billing or capacity estimates.
- Review dependency distribution terms before publishing. No paid plan is activated and packaging does not publish.

## Future migrations

Steam, EOS and a dedicated ENet server may implement the provider contract while preserving the session, protocol, rule engine and board. Verify the selected SDK's current license, maintained release, native platform builds and configuration before adoption. Steam codes need their own encoding/resolver; GD-Sync invitations do not imply a transport migration.

Matchmaking, reconnection, host migration, spectators, leaderboards, crossplay, persistent progression and trusted-server features remain outside the MVP.
