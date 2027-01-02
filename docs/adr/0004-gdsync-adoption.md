# ADR 0004: GD-Sync integration and release review

**Status:** Superseded by [ADR 0007](0007-match-server.md); the integration, its manifest and patches were removed. Previously: Accepted for implementation by the project owner on 2026-12-24. Release licensing review remains with the owner and does not block engineering work.

The initial plan suspended adoption when the inspected license explicitly permitted source redistribution without addressing binaries. The project owner subsequently supplied the plugin in `addons/GD-Sync/` and explicitly instructed implementation to proceed, retaining responsibility for verifying compliant distribution before release. This supersedes the earlier implementation gate.

The supplied artifact declares version **1.0.2**. It differs from the previously inspected upstream candidate, so that candidate's commit is not asserted as the supplied artifact's provenance. The source manifest pins the integrated files. Preserve the included license and copyright notices.

Use the SDK through `GDSyncProvider`, with a stable exposed protocol endpoint, reliable targeted calls and SDK-supplied sender IDs. The `GDSync` autoload is an inert Node until an online connection explicitly loads the SDK. The editor plugin is not enabled; offline AI must not initialize controllers, read service keys or contact update servers.

Compatibility testing found three necessary SDK fixes, recorded as small patches: profiler registration/cleanup requires an active debugger; local disconnect handling must not disconnect an already disconnected native peer; local client IDs must fit the SDK's targeted-call field. The adapter enables protection through the supported project setting because this artifact's public setter calls a missing method. Application rules and `core/` have no SDK dependency.

Separate real SDK processes verify complete matches, surrender, disconnection, admission closure, matching final revisions and return to offline AI. These tests use the SDK's local transport, not a simulated provider. Cloud relay, Windows/Linux cross-network interoperability and dashboard traffic/quota checks require configured service keys and the owner's external environment. No paid plan is activated and nothing is published by these changes.
