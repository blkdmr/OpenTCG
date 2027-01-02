# Online play

One-on-one matches against anyone or with a friend. A [match server](server.md) runs the
rules, so no player can see the other's hand or change the result.

## Try it on one computer

With Docker or [Podman](server.md#podman), start the database, the account service and the match server:

```bash
docker compose -f modules/profile/server/docker-compose.yml up --build
```

Then run the game twice. In the editor, **Debug > Customize Run Instances** starts two copies.
Open **Account** in both, register a different player in each, and choose **Play online**.
Open both account screens before you register: copies on one computer share the saved login,
and a copy opened later would log in as the first player.

Without Docker, [play as guests](modules.md#accounts) and start only the match server:

```bash
godot --headless --path . server/main.tscn
```

## Play

1. Choose a deck.
2. Press **Find match** to play against the next person who does the same. To play with a
   friend, press **Create room** and share the eight-character code; your friend enters it
   under **Join room**.
3. The match starts as soon as both players are there.

Everyone needs the same rules module, cards and match settings as the server. Online decks
can have at most 200 cards.

## How it behaves

- Leaving or losing the connection after the match has started loses it. There is no
  reconnection.
- A turn that takes longer than two minutes is ended by the server.
- Players log in first, and an account can be connected once at a time. Without the
  [accounts module](modules.md#accounts) everyone is a guest.

## Point the game to your server

Edit `modules/online/server.cfg` before you export the game, and `modules/profile/server.cfg`
for the account service:

```ini
[server]

url="wss://play.example.com"
```

Use `wss://` for every server that is not on your own machine. With `ws://`, login tokens
travel unencrypted.

## Use another network service

Online play is a [module](modules.md): without `modules/online/` the game is offline only.
To change the transport, replace both ends: `MultiplayerProvider` on the client and
`ServerTransport` on the server. Protocol details are in
[MULTIPLAYER.md](https://github.com/blkdmr/OpenTCG/blob/main/docs/MULTIPLAYER.md).
