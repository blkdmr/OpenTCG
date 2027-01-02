# OpenTCG Profile

Accounts, cloud decks and online results for
[OpenTCG](https://github.com/blkdmr/OpenTCG), backed by [Nakama](https://heroiclabs.com/nakama/)
and PostgreSQL. Only server code writes player data. Needs OpenTCG with module API 2, and
Godot 4.7.

## Start

The module is included in OpenTCG, with the
[Nakama Godot SDK](https://github.com/heroiclabs/nakama-godot/releases/tag/v3.4.0) 3.4.0
(Apache-2.0) in `addons/com.heroiclabs.nakama/`. Do not register its autoload: the module
creates the SDK node itself. Keep the SDK log level at none, because higher levels print
requests with passwords and tokens.

1. Install Podman and podman-compose, then start PostgreSQL, Nakama and the match server from
   the root of the project:

   ```bash
   godot --headless --path . server/dev.tscn
   ```

   The README of OpenTCG explains how to start it with F5 in the editor.

2. Run the game and open **Account** in the top-right corner of the main menu.

To play online without accounts, disable the `accounts` line in `modules/modules.cfg`.

`server.cfg` holds the Nakama address. The defaults reach the local server above.

## What it does

- Register and log in with an email, a password of 8 characters or more, and a username.
- Save your decks to the account, and load them on another device. Loading replaces the
  local decks, after a confirmation. Nothing syncs on its own.
- Identify you when you play online: the match server checks your session with Nakama, so
  online play needs a login.
- Count the online matches you win and lose.
- Nothing contacts a server until you open the account screen or play online. Offline play
  is unchanged.

The session token is stored in `user://opentcg_profile/session.cfg`; the password is not
stored. Logging out removes the file.

## Before going online

The compose file is for development only: its default keys and passwords are public. For a
server that other people reach, put these in `server/.env`, each with its own long random
value:

```ini
POSTGRES_PASSWORD=
NAKAMA_SERVER_KEY=
NAKAMA_HTTP_KEY=
NAKAMA_SESSION_KEY=
NAKAMA_REFRESH_KEY=
NAKAMA_CONSOLE_KEY=
NAKAMA_CONSOLE_PASSWORD=
```

- Use only letters and digits in `POSTGRES_PASSWORD`, which becomes part of an address. It
  applies when the database is first created.
- Copy `NAKAMA_SERVER_KEY` to `server.cfg`, because the game sends it. Never put the HTTP key
  there: whoever has it can change every player's data.
- Put both servers behind a proxy that handles TLS. Use `scheme="https"` in `server.cfg`, and
  `wss://` in `modules/online/server.cfg`. Keep the console port closed.

## Server code

| Part | Language | Job |
| --- | --- | --- |
| `server/nakama_accounts.gd` | GDScript | Runs in the match server: checks sessions, reads and updates player data, records results |
| `server/nakama/` | TypeScript | Runs in Nakama: the only code that writes player data |

The match server reads `OPENTCG_NAKAMA_URL` and `OPENTCG_NAKAMA_HTTP_KEY` from its
environment.

The RPCs `opentcg_profile_get`, `opentcg_decks_save` and `opentcg_decks_load` are for players.
`opentcg_server_read` and `opentcg_server_update` refuse players and need the HTTP key. An
update changes wallets and objects together or not at all, and leaves a receipt in
`opentcg_receipts`, so repeating it has no effect.

Objects live in the `opentcg` collection, readable by their owner and writable only by the
server. `npm install && npm run build` in `server/nakama/` compiles the module without Podman.

The server runs Nakama 3.43.1. The module builds with `nakama-common` 1.50.0 types and
TypeScript 5.9.3.

## Tests

Run these from the root of the project, after importing it:

```bash
godot --headless --path . --script tests/test_profile.gd
```

`test_profile.gd` drives the account screen with an in-memory provider. `test_nakama.gd` checks the real provider and both server parts end to end. It
needs the SDK and the local server above with its default keys, and creates test accounts
there.

## Package

`python3 scripts/package-module.py profile` builds
`release/opentcg_profile-<version>.zip`.

## License

MIT, see [LICENSE.md](LICENSE.md).
