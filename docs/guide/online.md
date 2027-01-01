# Online play

One-on-one friendly matches with a room code, using the
[GD-Sync](https://www.gd-sync.com/) service. You need your own GD-Sync project keys.

!!! warning "Status"
    Tested with a simulated connection and GD-Sync's local transport. The cloud relay and
    matches across different networks have not been validated yet. Test them before you
    publish a game.

## Setup

1. Create a [GD-Sync account](https://www.gd-sync.com/) and generate a public/private key
   pair under **API Keys**.
2. Install GD-Sync **1.0.2** in `addons/GD-Sync/`. It is not part of the repository or the
   source download. Keep its editor plugin **disabled**: the game starts it only when you
   go online.
3. Copy `modules/online/gdsync_keys.example.cfg` to `addons/GD-Sync/keys.cfg` and fill it:

    ```ini
    [keys]
    publicKey="YOUR_PUBLIC_KEY"
    privateKey="YOUR_PRIVATE_KEY"
    ```

    You can use the `GDSYNC_PUBLIC_KEY` and `GDSYNC_PRIVATE_KEY` environment variables
    instead.

!!! danger "Keys"
    Do not commit your keys or paste them into logs. Note that native builds include
    `keys.cfg` when it exists at export time.

## Play

1. One player chooses **Play online**, creates a room and shares the eight-character code.
2. The other joins with that code.
3. Both pick a deck and press **Ready**. The creator starts the match.

Both players need the same game version, rules module, cards and match settings.

## How it behaves

- The creator is the **host** and runs the rules. The other player only receives their own
  view and sends the actions they want.
- A dishonest host could inspect both hands, so this is meant for play between friends.
- A lost connection ends the match. There is no reconnection or host migration.

Online play is a [module](modules.md): without `modules/online/` the game is offline only. To
use another network service, return your own `MultiplayerProvider`
(`game/modules/multiplayer_provider.gd`) from `create_provider()` in
`modules/online/online_module.gd`. Protocol details are in
[MULTIPLAYER.md](https://github.com/blkdmr/OpenTCG/blob/main/docs/MULTIPLAYER.md).
