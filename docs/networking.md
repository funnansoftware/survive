# Multiplayer boot

The regular game boots into `world/field.tscn` in every mode. Solo play works offline, including in a browser. A desktop host can play normally while accepting connections. A dedicated server advances the clock, dawn regrowth and wildlife without a local player.

Joining gives you a read-only view of the field. The clock and lighting follow the server. Player movement, animals, inventory and world edits are not replicated yet. Networked characters follow in [#11](https://github.com/funnansoftware/survive/issues/11).

## Main menu

The title screen shows the rainy crossroads at dusk. Your local save stays untouched until you choose **Play solo** or **Host**. The browser shows **Play solo** and **Join**. Android also offers **Quit**. Desktop builds include all four choices.

| Action | Gamepad | Keyboard |
| --- | --- | --- |
| Move between options and fields | D-pad or left stick up/down | Up/down arrows or Tab |
| Choose | A | Enter |
| Adjust the port | Left/right, hold to speed up | Type a number or use left/right arrows |
| Cancel a connection or go back | B | Esc |

You can also click or tap the buttons and text fields. **Join** remembers the last address and port on this device. Enter the server's hostname or IP address in the first field. Use `127.0.0.1` for a server on the same machine. On another device, enter the address of the machine running the server. The port defaults to `17850`.

**Connect** waits up to ten seconds for the first clock update. If the connection fails or the server disconnects, the main menu shows the reason and focuses **Join** for a retry. **Leave game**, B or Esc returns observers to the main menu.

**Host** starts your local game and listens on TCP port 17850 on all interfaces. Use trusted networks only while the listener has no authentication. To leave a solo or hosted game, open the gear with Start or Esc, then choose **Main menu** with X on a gamepad or H on a keyboard. This saves the field and closes any listener.

## Start from the command line

Use Godot 4.8 standard from the repository root. Run a listener and a client in separate terminals. Choose either the dedicated server or the playable host on a given port.

| Mode | Command |
| --- | --- |
| Main menu | `godot --path .` |
| Solo | `godot --path . -- --solo` |
| Dedicated server | `godot --headless --path . -- --server --bind 127.0.0.1 --port 17850` |
| Desktop host | `godot --path . -- --host --bind 127.0.0.1 --port 17850` |
| Client | `godot --path . -- --join 127.0.0.1 --port 17850` |

The Linux Dedicated Server export starts headlessly through the `dedicated_server` feature. Run `./survive-server.x86_64 -- --port 17850`. On a regular desktop build, pass `--headless` before `--` to run in the original process. If the desktop display is already active when `--server` reaches the game, it relaunches headlessly. Use the direct headless command for automation so engine flags such as `--quit-after` apply to the server.

Use `--bind 127.0.0.1` to keep tests local. Clients accept a hostname, IPv4 or IPv6 address, optionally prefixed with `ws://` or `wss://`. Supply the port separately. For TLS, put a reverse proxy in front of the listener.

For Web, serve the extracted Web package over HTTP or HTTPS. With the game served at `http://127.0.0.1:8971/`, open the [main menu](http://127.0.0.1:8971/) or [join directly](http://127.0.0.1:8971/?join=127.0.0.1&port=17850). A direct join link must name the page's own host. Players can enter a different host in the menu. HTTPS selects WSS.

## Session lifetime

The [Session autoload](../network/session.gd) owns the peer across field reloads. Read `Session.mode` and `Session.is_authority()` for gameplay decisions. Solo uses Godot's offline peer. `Session.host(port, bind_address)` opens the running desktop game and returns a Godot error code. `Session.stop_host()` closes the listener and resumes solo play in the same field.

Only solo and desktop hosts load and write the local field save. A dedicated world lives in memory for the lifetime of its process. A failed join or disconnect leaves the client without game authority. Headless clients exit with a nonzero status on failure. Exiting the game closes the session.

`python3 tools/ci.py test` checks offline authority, opening and closing a host, and real headless clients joining a separate server over loopback. One client leaves early and the other observes server shutdown. The Linux dedicated export's eight-frame smoke check also requires the server readiness message.

## Transport experiment

Use Godot 4.8's [WebSocketMultiplayerPeer](https://docs.godotengine.org/en/4.8/classes/class_websocketmultiplayerpeer.html) for desktop and browser clients. A native process owns the shared simulation. For solo play, run the same simulation directly in the client. This works in a single-threaded Web export, where Godot can [connect to a WebSocket server but cannot host one](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html#networking).

[Issue #6](https://github.com/funnansoftware/survive/issues/6) uses a separate [moving-square scene](../tests/network/probe.tscn). The experiment has no accounts, saved characters, gameplay rules or client-side prediction.

### What worked

We ran Godot 4.8 standard on an Apple silicon Mac, the x86-64 Linux Dedicated Server release in Docker, and the single-threaded Web release in Chrome 159. Both network clients were connected at the same time.

| Case | Observed result |
| --- | --- |
| Native desktop client | The macOS headless client joined the exported Linux server over WebSocket. Its player count went from one to two when the browser joined, then back to one when the browser closed. |
| Browser client | Arrow input moved the browser's square. Both clients reported the same peer ID and position for the move. The server had no player of its own. |
| Browser solo | Arrow input moved the square with zero WebSocket connections. The simulation ran in the tab. |

Both the experiment and the regular Linux Dedicated Server export passed the eight-frame headless smoke check.

#### HTTPS and TLS

For an HTTPS release such as itch.io, use **`wss://` with a browser-trusted certificate matching the WebSocket hostname**. Chrome blocked `ws://probe.test` from an HTTPS page with a mixed-content `SecurityError`. With TLS termination in front of the same server, the Web client joined and moved over `wss://`. The test used a local hostname and a temporary certificate trusted only in the test browser profile. We did not deploy to itch.io.

A reverse proxy can hold the certificate and forward the upgraded connection to Godot on loopback. Keep plain `ws://` for local HTTP testing. See [MDN's WebSocket security guidance](https://developer.mozilla.org/en-US/docs/Web/API/WebSockets_API/Writing_WebSocket_client_applications#security_considerations). The experiment connects to the page's hostname. A hosted game will need a way to select a separate server address.

#### Hidden browser tabs

During a three-second switch to another tab, Chrome delivered zero animation frames and the client sent zero WebSocket frames. The socket stayed open and server frames continued to arrive. Rendering and outgoing traffic resumed on return. A short switch does not establish a guaranteed timeout. [Longer suspensions can disconnect a Web client](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html#background-processing).

[The simulation](../tests/network/motion.gd) expires direction input after 250 ms. Even if a key release goes missing, the player stops. The server keeps ticking independently. Clients send directions and receive full position snapshots at 20 Hz. The server identifies the sender from the RPC, limits speed and clamps movement to the board. The next networking milestone should handle reconnects and restore authoritative state after longer absences.

### Reproduce the experiment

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
