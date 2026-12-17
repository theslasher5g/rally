# Netcode and lobbies (M4)

## Split screen (M4a)
`SplitScreen` builds one `SubViewport` per local player (shared 3D world) with its own `ChaseCamera`, `ComicVfx` and `RaceHud`. 2 players are stacked, 3 and 4 use a 2x2 grid (the free cell shows the standings). `LocalInput` polls one device (keyboard or one gamepad) through the shared InputMap bindings. `race_test.tscn -- --players=N` starts it offline.

## Online (M4b)
Host-authoritative. `NetSession` (autoload) owns connection, roster and race start; `NetRace` runs inside the race scene.

| Part | File |
|---|---|
| Wire format (inputs, snapshots) | `src/net/net_codec.gd` |
| Interpolation buffer for remote karts | `src/net/net_interp.gd` |
| Prediction error handling | `src/net/net_reconcile.gd` |
| Session, roster, config, NetSim hook | `src/net/net_session.gd` |
| Steam lobbies | `src/net/steam_lobby.gd` |
| In-race host/client logic | `src/net/net_race.gd` |
| Lobby screen | `src/ui/menu/lobby_menu.gd` |

- **Transport:** ENet (direct IP, always available) or `SteamMultiplayerPeer` (GodotSteam). Lobby types: public, friends only, private, plus quick match (join an open public lobby, otherwise create one). Up to 8 humans; each machine can bring 1-4 local split-screen players. Remaining grid slots are bots (host-simulated).
- **Host:** simulates everything. Remote humans' `KartInput` is filled from input packets (60 Hz, last 4 commands per packet so one lost packet loses nothing; item/trick presses are OR-ed). Snapshots of all karts go out at 30 Hz. Item rolls use the race's seeded RNG (`seed` in the race config); item received/used, hit and respawn events are forwarded reliably and re-emitted on the EventBus.
- **Client prediction:** own karts run their normal physics immediately. `RaceManager` is not stepped on clients; its state (place, lap, items, countdown) is mirrored from snapshots.
- **Reconciliation:** Godot physics is not deterministic enough for input replay. The client stores its predicted state per tick, compares it with the host state at the acknowledged tick and ignores (<6 cm), blends (20 % per snapshot) or snaps (>3 m) the difference; applied corrections are also subtracted from the stored history so an error is not corrected twice. Hits, shield, slip and boost come from the host state.
- **Remote karts:** frozen puppets following snapshots interpolated 100 ms in the past, extrapolated for up to 200 ms.
- **Test mode:** `NetSim` (F3 overlay) is applied to all unreliable game packets for lag, jitter and loss.

## Known limitations (M4)
- Written without running tests (project rule: testing resumes at M6). Nothing of M4b has been run in the cloud; expect fixes at the first test.
- Steam lobbies use the GodotSteam API from memory of the 4.x docs and the `SteamMultiplayerPeer` extension; they need a first test with two Steam accounts (app id 480).
- Projectiles (rockets, mud bombs, oil slicks) and item box state are only simulated on the host and are not shown on clients yet. Their effects (stun, slip, shield) arrive through the kart state.
- Kart-to-kart collisions are resolved by the host; the client sees them as a correction.
- No host migration, no reconnect, no voice or chat.
- Everything starts a race with the default 3 laps on the farm track; track and lap selection in the lobby come with the cup flow.
