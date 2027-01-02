# Match server

The server is part of this project and written in GDScript. It checks who the players are,
pairs them, and runs their matches with the same rules module as the game.

## Run it

| How | Command |
| --- | --- |
| From the project | `godot --headless --path . server/main.tscn` |
| As a program | `build/server/opentcg-server.x86_64 --headless`, after [exporting](testing-and-export.md) the `Server` preset |
| From the project, with Nakama and PostgreSQL in Podman | `godot --headless --path . server/dev.tscn` |
| All in Podman | `podman-compose -f modules/profile/server/docker-compose.yml up --build` |
| All in Podman, for [guests](modules.md#accounts) | `podman-compose -f server/docker-compose.yml up --build` |

With the accounts module enabled, which is the default, nobody can log in until Nakama runs
too. The [README](../../README.md#play-online) explains how to install Podman and how to start
everything with F5.

The server does not start if an installed module fails to load, and the log says why.

### Services for development

`server/dev.tscn` reads `server_services` from the manifest of each installed module, starts
those services from the `docker-compose.yml` next to the module's server script, then starts
the match server. Podman reads files with that name as they are. The services stay up when the
server stops. After a change to `modules/profile/server/nakama/`, rebuild Nakama:

```bash
podman-compose -f modules/profile/server/docker-compose.yml down
podman-compose -f modules/profile/server/docker-compose.yml build nakama
```

## Settings

Environment variables:

| Variable | Default | Meaning |
| --- | --- | --- |
| `OPENTCG_PORT` | `7777` | Port for players |
| `OPENTCG_MAX_PLAYERS` | `200` | Connections accepted at once |
| `OPENTCG_TURN_SECONDS` | `120` | Longest turn; `0` for no limit |
| `OPENTCG_NAKAMA_URL` | `http://127.0.0.1:7350` | Nakama, for the accounts module |
| `OPENTCG_NAKAMA_HTTP_KEY` | development key | Secret that lets the server change player data |
| `OPENTCG_REQUIRE_ACCOUNTS` | | Any value refuses to start without an accounts module |

Life, hand size and the other match settings are in `data/match_config.tres`, as for the
game.

## Where data is stored

The match server keeps nothing on disk. Matches in progress are in memory and end if it
stops. Player data belongs to the accounts module.

The supplied one, `modules/profile/`, keeps everything in PostgreSQL, written through
[Nakama](https://heroiclabs.com/nakama/):

| Data | Place |
| --- | --- |
| Account, email and password hash | Nakama users |
| Currencies, such as coins | Nakama wallet, with a ledger of every change |
| Decks, wins and losses, and what your modules add | Nakama storage objects |

Players can read their own data but never write it. The game does not use coins, experience
or card collections yet: the server offers the storage for a module that adds them.

## Before other people connect

- Put a proxy that handles TLS in front of the server, and use `wss://` in the game.
- Change every default key and password. The compose files are for local development;
  the [accounts README](../../modules/profile/README.md#before-going-online) lists the variables.
- Update the server and the game together. Different rules or cards are refused.
- Run one copy of the server: the queue and the matches are not shared between copies.

## Extend it

Give a module a [server part](modules.md#the-server-part). It can react to finished matches
and store player data, without changing the files in `server/`.
