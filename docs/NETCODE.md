# Netcode and lobbies (M4)

## Split screen (M4a)
`SplitScreen` builds one `SubViewport` per local player (shared 3D world) with its own `ChaseCamera`, `ComicVfx` and `RaceHud`. 2 players are stacked, 3 and 4 use a 2x2 grid (the free cell shows the standings). `LocalInput` polls one device (keyboard or one gamepad) through the shared InputMap bindings. `race_test.tscn -- --players=N` starts it offline.

## Online (M4b)
Host-authoritative. `NetSession` (autoload) owns connection, roster and race start; `NetRace` runs inside the race scene.

| Part | File |
|---|---|
| Wire format (inputs, snapshots) | `src/net/net_codec.gd` |
| Jitter buffer for remote inputs (host) | `src/net/net_input_buffer.gd` |
| Prediction of rival karts | `src/net/net_interp.gd` |
| Prediction error handling | `src/net/net_reconcile.gd` |
| Session, roster, config, NetSim hook | `src/net/net_session.gd` |
| Steam lobbies | `src/net/steam_lobby.gd` |
| In-race host/client logic | `src/net/net_race.gd` |
| Lobby screen | `src/ui/menu/lobby_menu.gd` |

- **Transport:** ENet (direct IP, always available) or `SteamMultiplayerPeer` (GodotSteam). Lobby types: public, friends only, private, plus quick match (join an open public lobby, otherwise create one). Up to 8 humans; each machine can bring 1-4 local split-screen players. Remaining grid slots are bots (host-simulated).
- **Common start:** the race scene waits ("Waiting for players") until every client has reported its scene as loaded, plus 0.7 s to settle, at most 40 s. Then the host starts the countdown.
- **Host:** simulates everything. Each remote kart has a `NetInputBuffer`: exactly one client tick is consumed per host tick, so both sides simulate the same input sequence. The buffer grows when it runs dry and shrinks when it stays full. Input packets carry the last 4 commands. After 0.75 s without input the kart lets go of the pedals. Snapshots of all karts go out at 30 Hz, race events reliably (`net_event`).
- **Client clock:** the client runs ahead of the host by round trip plus buffer (`_lead`). Race clock (twists, moving obstacles), rival karts and projectiles are predicted to the same moment, so a player bumps into rivals where the host will have them.
- **Own kart:** normal physics plus the race rules that move a kart (`RaceManager.step_predicted`: shortcut penalty, slipstream, tow rope), boost pads and the start boost. Vehicle stats are built from the race config on every machine (kart, tires, spoiler). While the host drives it (Rally Rocket, finished, eliminated) the own kart is a puppet too.
- **Reconciliation:** compared at the acknowledged tick: ignored (<6 cm), blended (20 % per snapshot) or snapped (>3 m), rotation included; velocity jumps above 5 m/s are taken over at once. Corrections are also applied to the stored history.
- **Rivals:** frozen puppets, dead reckoning with acceleration and turn rate; a wrong guess decays as an offset instead of jumping.
- **Disconnects:** a bot drives the kart of a lost player. The client tries to reconnect for 30 s and gets its kart back (session token). New players who come in during a race wait in the lobby for the next one. If the host leaves, clients return to the lobby with a message. Different `PROTOCOL` versions are refused.
- **Test mode:** `NetSim` (F3 overlay) is applied to all unreliable game packets for lag, jitter and loss.

## Known limitations (M4)
- Written without running tests (project rule: testing resumes at M6). Nothing of M4b has been run in the cloud; expect fixes at the first test.
- Steam lobbies use the GodotSteam API from memory of the 4.x docs and the `SteamMultiplayerPeer` extension; they need a first test with two Steam accounts (app id 480).
- Projectiles (all thrown/placed items) are simulated only on the host. Positions go out at 30 Hz (`net_projectiles`, `NetCodec.encode_projectiles`); clients show visual-only copies (`visual_only`) and drop them when they vanish from the packet. Timed item effects (invert, giant, mini, reflect, spare, armor, fog, magnet, compass, draft, extra nitro charges) are one `fx` bit field per kart in the snapshot (`ItemStatus.flags`) so own-kart prediction matches. Tow Rope, Water Cannon, Chaos Dice (uses the seeded race RNG) and Radio Call run on the host; `item_effect_started` is forwarded reliably. Item boxes and coins: the host sends one bit per pickup (`NetCodec.encode_pickups`, same `RaceManager.pickups` order on every machine, 15 Hz); clients run `Pickup` with `net_driven` (no local respawn timer) and never roll items themselves.
- **Modes online (M5):** the host picks single race, time trial, balloon battle or capture the flag in the lobby (`mode` in the race config; Grand Prix stays offline). Battle: `BattleMode` rules run only on the host; a client instance (`net_client`) applies the packet `net_battle` (10 Hz, absolute state: clock, balloons per kart, team score, flag carrier and position, end flag) and shows pops, eliminations and the HUD from it. Battles use the `arena` track and have no mirror. Time trial: no bots and no items, only human slots, kart-to-kart collision off; every machine records and plays back the ghost of its own best run from its local save (time comes from the host clock).
- Kart-to-kart collisions are decided by the host; the client predicts them against the predicted rivals and corrects the rest.
- No host migration, no voice or chat.
- Online Grand Prix is not implemented.
