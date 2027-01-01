# Dependencies and configuration

## Pinned baseline

- **Godot 4.7.2 stable**, executable `4.7.2.stable.official.ed1daf0bf`, is the development baseline. Desktop presets use matching 4.7.2 export templates. `scripts/setup-godot.py` downloads official assets and checks the SHA-256 metadata published with the release before installation.
- **Card Framework 1.4.0** remains in `core/`; preserve the root/core license and artwork/font credits.
- **GD-Sync 1.0.2**, supplied by the project owner in `addons/GD-Sync/`, is integrated for online sessions. Its files are pinned in [gdsync-1.0.2.sha256](dependencies/gdsync-1.0.2.sha256). The supplied sources differ from the earlier upstream evaluation; no unverified upstream commit is assigned to them.

The project owner explicitly authorized implementation and retained licensing review for distribution. Preserve `addons/GD-Sync/LICENSE`; it is a separate dependency license, not the framework's MIT license. See [ADR 0004](adr/0004-gdsync-adoption.md).

## Profile module dependencies

The game needs none of these. They are listed in the [opentcg-profile](https://github.com/blkdmr/opentcg-profile) repository.

## SDK compatibility patches

The supplied SDK remains intact except for three documented fixes:

- [Logger](patches/gdsync-1.0.2-logger.patch): register its profiler only with an active debugger and unregister on exit, supporting standalone runs and repeated online sessions.
- [Local disconnect](patches/gdsync-1.0.2-local-disconnect.patch): skip native disconnect when handling an already disconnected peer.
- [Local client IDs](patches/gdsync-1.0.2-local-client-ids.patch): allocate IDs within the SDK's existing targeted-call field, excluding its reserved broadcast value.

The adapter sets `GD-Sync/protectedMode` before SDK initialization. It avoids this artifact's broken `set_protection_mode()` delegate. Sender identification is supplied by the SDK's current remote-call format and read with `get_sender_id()`; the legacy sender-setting enum has no configuration setter in this artifact. Only the application's protocol receiver is exposed. SDK internal endpoints remain SDK-owned.

## Project client keys

Use one GD-Sync project for both participants. Either configure `GDSYNC_PUBLIC_KEY` and `GDSYNC_PRIVATE_KEY` in the running process, or copy `modules/online/gdsync_keys.example.cfg` to `addons/GD-Sync/keys.cfg` and fill in the project's SDK client keys. Do not put keys in `project.godot`, logs, commits or source archives.

The real key file is ignored by Git and explicitly excluded by source packaging. Native export presets include a local `keys.cfg` if provided; environment variables are also supported at runtime. Configure exported builds intentionally before sharing them.

Do **not** enable the vendor's editor plugin for this integration: it replaces the lazy autoload and initializes the SDK outside online sessions. The supplied adapter already loads the runtime and uses its public lobby/remote-call APIs. The source archive includes the addon, its notices, examples and test helpers, but no real key file.

## Lifecycle and verification

Offline mode keeps `/root/GDSync` as an empty Node. Entering online mode initializes controllers and a single `/root/GDSync/OpenTCGProtocol` endpoint. Leaving stops connections, creation retries and controllers, then restores the inert autoload. The application uses `call_func_on()` for reliable targeted delivery and validates SDK-supplied identity against room membership before processing bytes.

No cloud keys or dashboard access were available for the local verification. Four real SDK process scenarios passed through the SDK's local transport. Received application-payload totals were approximately 1.39 MB for one complete sample match, 26.7 KB for surrender, 17.2 KB for disconnection and 1.12 MB for a second match with a late-admission probe. These are sample application bytes, not relay billing, wire overhead or a capacity estimate. Confirm actual free-plan quotas and traffic in the service dashboard before distribution; no paid plan is activated.

Steam, EOS and dedicated ENet adapters remain future alternatives, not current dependencies.
