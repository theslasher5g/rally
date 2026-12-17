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
- Projectiles (all thrown/placed items) are simulated only on the host. Positions go out at 30 Hz (`net_projectiles`, `NetCodec.encode_projectiles`); clients show visual-only copies (`visual_only`) and drop them when they vanish from the packet. Timed item effects (invert, giant, mini, reflect, spare, armor, fog, magnet, compass, draft, extra nitro charges) are one `fx` bit field per kart in the snapshot (`ItemStatus.flags`) so own-kart prediction matches. Tow Rope, Water Cannon, Chaos Dice (uses the seeded race RNG) and Radio Call run on the host; `item_effect_started` is forwarded reliably. Item boxes and coins: the host sends one bit per pickup (`NetCodec.encode_pickups`, same `RaceManager.pickups` order on every machine, 15 Hz); clients run `Pickup` with `net_driven` (no local respawn timer) and never roll items themselves.
- **Modes online (M5):** the host picks single race, time trial, balloon battle or capture the flag in the lobby (`mode` in the race config; Grand Prix stays offline). Battle: `BattleMode` rules run only on the host; a client instance (`net_client`) applies the packet `net_battle` (10 Hz, absolute state: clock, balloons per kart, team score, flag carrier and position, end flag) and shows pops, eliminations and the HUD from it. Battles use the `arena` track and have no mirror. Time trial: no bots and no items, only human slots, kart-to-kart collision off; every machine records and plays back the ghost of its own best run from its local save (time comes from the host clock).
- Kart-to-kart collisions are resolved by the host; the client sees them as a correction.
- No host migration, no reconnect, no voice or chat.
- Online there is no podium or post-race menu yet; players leave with Esc. Online Grand Prix is not implemented.
