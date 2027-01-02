# ADR 0005: Replaceable parts in module folders

**Status:** Accepted by the project owner on 2027-01-01. Replaces the unreleased addon system of the same day.
[ADR 0007](0007-match-server.md) adds server parts and the accounts slot, where the Nakama profile now belongs, and removes GD-Sync.

## Decision

- The rules, enemy AI, decks and online play each live in a folder under `modules/`.
  Installing another version means replacing the contents of that folder.
- `modules/modules.cfg` maps each part to a folder. A missing line means
  `res://modules/<slot>`, so several versions can be installed and one line selects one.
- A `module.cfg` manifest names the slot and the entry script. Entry scripts implement
  abstract classes in `game/modules/`. API version and required files are checked before
  any module script is loaded.
- A part that is missing or invalid is reported in the menu and log. Another version is
  never chosen silently.
- Optional features, such as the Nakama profile, are modules with the `extra` slot.
  `addons/` holds only third-party SDKs.

## Consequences

- Module files declare no `class_name` and use relative paths, so that two versions can
  exist side by side.
- A rules module keeps the duel model: two players, the existing zones, card types, action
  shapes and `main`/`combat` phases. The board and network validation depend on them.
- The lobby fingerprint includes the rules module's id and version. Authors must raise the
  version when behavior changes.
- `data/enemies/` stays outside the AI module, so replacing the AI keeps the opponents.
- The `GDSync` autoload scene stays in `game/multiplayer/`: the SDK needs the global name,
  and a missing autoload file would stop the project from starting.
- Accounts and stored data use Nakama, and only the server module writes player objects.
  Matches are decided by the GD-Sync host, so results cannot safely grant rewards.

## Alternatives

- Fixed folders without a map: simpler, but returning to an earlier version needs a backup.
- Modules that also replace the board, state and protocol: possible later, as a larger
  change.
- GD-Sync accounts and Supabase for the profile: GD-Sync account documents are written by
  the client, and Supabase has no official Godot SDK.
