# Dependencies

- **Godot 4.7.2 stable**, executable `4.7.2.stable.official.ed1daf0bf`, is the development baseline. Presets use matching 4.7.2 export templates. `scripts/setup-godot.py` downloads official assets and checks the SHA-256 metadata published with the release before installation. `server/Dockerfile` uses it too.
- **Card Framework 1.4.0** remains in `core/`; preserve the root/core license and artwork/font credits.

The core of the game and the match server need no SDK. WebSocket and HTTP support come with Godot.

Online play used GD-Sync 1.0.2 until the match server replaced it. A copy left in `addons/GD-Sync/` is unused, is excluded from exports and can be deleted. It may contain project keys in `keys.cfg`.

## Accounts

Only `modules/profile/` uses these:

- **Nakama Godot SDK 3.4.0** (Apache-2.0), unmodified in `addons/com.heroiclabs.nakama/` with its license. It is the only folder of `addons/` in Git and in the source packages. The game loads it on the first account request; the match server does not use it.
- **Nakama 3.43.1** and **PostgreSQL 16.8**, as the images in the module's Podman files. Development uses Podman 4.9 and podman-compose 1.0.6.
- **nakama-common 1.50.0** types and **TypeScript 5.9.3**, to compile the code that runs in Nakama.
