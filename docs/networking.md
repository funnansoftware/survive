# Networking experiment

Use Godot 4.8's [WebSocketMultiplayerPeer](https://docs.godotengine.org/en/4.8/classes/class_websocketmultiplayerpeer.html) for desktop and browser clients. A native process owns the shared simulation. For solo play, run the same simulation directly in the client. This works in a single-threaded Web export, where Godot can [connect to a WebSocket server but cannot host one](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html#networking).

[Issue #6](https://github.com/funnansoftware/survive/issues/6) uses a separate [moving-square scene](../tests/network/probe.tscn). The normal game still boots into the single-player field. The experiment has no accounts, saved characters, gameplay rules or client-side prediction.

## What worked

We ran Godot 4.8 standard on an Apple silicon Mac, the x86-64 Linux Dedicated Server release in Docker, and the single-threaded Web release in Chrome 159. Both network clients were connected at the same time.

| Case | Observed result |
| --- | --- |
| Native desktop client | The macOS headless client joined the exported Linux server over WebSocket. Its player count went from one to two when the browser joined, then back to one when the browser closed. |
| Browser client | Arrow input moved the browser's square. Both clients reported the same peer ID and position for the move. The server had no player of its own. |
| Browser solo | Arrow input moved the square with zero WebSocket connections. The simulation ran in the tab. |

Both the experiment and the regular Linux Dedicated Server export passed the eight-frame headless smoke check.

### HTTPS and TLS

For an HTTPS release such as itch.io, use **`wss://` with a browser-trusted certificate matching the WebSocket hostname**. Chrome blocked `ws://probe.test` from an HTTPS page with a mixed-content `SecurityError`. With TLS termination in front of the same server, the Web client joined and moved over `wss://`. The test used a local hostname and a temporary certificate trusted only in the test browser profile. We did not deploy to itch.io.

A reverse proxy can hold the certificate and forward the upgraded connection to Godot on loopback. Keep plain `ws://` for local HTTP testing. See [MDN's WebSocket security guidance](https://developer.mozilla.org/en-US/docs/Web/API/WebSockets_API/Writing_WebSocket_client_applications#security_considerations). The experiment connects to the page's hostname. A hosted game will need a way to select a separate server address.

### Hidden browser tabs

During a three-second switch to another tab, Chrome delivered zero animation frames and the client sent zero WebSocket frames. The socket stayed open and server frames continued to arrive. Rendering and outgoing traffic resumed on return. A short switch does not establish a guaranteed timeout. [Longer suspensions can disconnect a Web client](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html#background-processing).

[The simulation](../tests/network/motion.gd) expires direction input after 250 ms. Even if a key release goes missing, the player stops. The server keeps ticking independently. Clients send directions and receive full position snapshots at 20 Hz. The server identifies the sender from the RPC, limits speed and clamps movement to the board. The next networking milestone should handle reconnects and restore authoritative state after longer absences.

## Reproduce the experiment

Install the Godot 4.8 standard editor, Linux x86-64 release template and single-threaded Web release template. Run from the repository root.

```sh
python3 tools/ci.py test
python3 tools/ci.py probe
```

The first command includes an offline test and two clients on separate multiplayer roots connected to a real loopback WebSocket server. It checks movement, sender isolation, input expiry, bounds and disconnects. The second stages the experiment in a temporary project and exports it under `dist/probe/` using the game's presets.

Start the server on x86-64 Linux, then run the desktop client and HTTP server in separate terminals.

```sh
dist/probe/linux-server/survive-server.x86_64 --headless
godot --path . --scene res://tests/network/probe.tscn -- --net-probe=join
python3 -m http.server 8971 --bind 127.0.0.1 --directory dist/probe/web
```

On another OS, substitute the following command for the Linux executable to run the server from source.

```sh
godot --headless --path . --scene res://tests/network/probe.tscn -- --net-probe=server
```

1. Open [Join](http://127.0.0.1:8971/?net_probe=join). Both windows should show two squares. Each player moves their gold square with the arrow keys and sees the other player's square in teal.
2. Switch tabs for a few seconds, then return. Close the browser client and check that the desktop player count drops to one.
3. Stop the network server. Open [Solo](http://127.0.0.1:8971/?net_probe=solo) and move with the arrow keys. The browser's Network panel should show no WebSocket.

The listener defaults to `127.0.0.1:17850`. To change ports, pass `--port=18000` after `--` on both native commands and use `?net_probe=join&port=18000` in the browser. For Docker, pass `-- --bind=0.0.0.0` to the server inside the container and publish only `127.0.0.1:17850:17850`. Keep the unauthenticated experiment on a trusted machine.
