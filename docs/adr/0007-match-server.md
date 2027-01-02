# ADR 0007: Dedicated match server in GDScript

**Status:** Accepted by the project owner on 2027-01-02. Supersedes [ADR 0002](0002-host-authority.md) and [ADR 0004](0004-gdsync-adoption.md), and extends [ADR 0005](0005-modules.md).

## Context

Modules are released separately, and some need code on a server: logins, pairing, results. With GD-Sync one of the players was the host. They could read both hands, so a result could not grant anything.

## Decision

- A headless Godot process owns every online match. It uses the same rules, state and protocol as the game.
- One project builds both programs, in `client/`, `server/` and `shared/`. A Godot project cannot load files outside its folder, so two projects would need copies of the shared code.
- A module is still one folder and one archive. `server_entry` names its optional server part, in a `server/` folder that client builds exclude. Module API version 2.
- Accounts become an optional slot. Without a module players are guests. An installed module that fails to load stops the server, which never falls back to guests.
- Nakama and PostgreSQL stay the backend for accounts and stored data. The match server verifies the player's Nakama token and uses two RPCs that only its HTTP key can call. It never sees passwords and never connects to the database.
- Updates of player data are atomic, versioned and identified, so that a retried reward is not paid twice.
- Pairing is a queue in the online module, because its players are already connected to this process. Nakama's matchmaker would need a second connection.
- The accounts module, first kept in its own repository, is part of this one and enabled by default, with the Nakama SDK it needs. It can still be packaged and replaced like any module.
- GD-Sync, its autoload and patches are removed.

## Consequences

- Online play needs a server that somebody runs, and Nakama with PostgreSQL unless the `accounts` line of `modules.cfg` is disabled.
- Clients and server must be updated together when rules, cards or settings change.
- There is no Ready step: a match starts when two players are paired.
- Matches live in the memory of one process. Restarting it ends them, and running several copies would need a shared queue.
- The `server/` folder of a module that also holds code for another runtime, such as Nakama, needs a `.gdignore` in that subfolder only.

## Alternatives

- Two Godot projects: a clearer separation, but the rules and protocol would be copied or synchronized.
- A PostgreSQL client in GDScript: Godot has no driver, and sharing Nakama's tables would bypass its checks.
- Running matches inside Nakama: the rules would have to be rewritten in TypeScript, Go or Lua.
