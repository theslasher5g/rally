# Architecture (M0)

## Autoloads (load order matters)
EventBus -> Settings -> Localization -> AssetLoader -> SteamService -> SaveManager -> AudioManager -> Pool -> DebugOverlay

| Autoload | Purpose |
|---|---|
| EventBus | Signal-only hub (race, kart, item, presentation, service events) |
| Settings | Versioned `user://settings.cfg`: graphics presets, resolution, vsync, FOV, shake, volumes, key bindings |
| Localization | Loads `data/localization/strings.csv` into TranslationServer (DE/EN) |
| AssetLoader | Manifest path builders + placeholder fallbacks for models, textures, audio |
| SteamService | GodotSteam wrapper (init, achievements, stats, cloud); offline-safe |
| SaveManager | Versioned `user://save.json` with migration and Steam Cloud mirroring |
| AudioManager | Creates buses Master/Music/SFX/Engine/UI/Voice |
| Pool | Generic object pool |
| DebugOverlay | F3 stats, F4 free cam, NetSim settings |

## Data-driven content
The binding content canon (vehicles, surfaces, 12 tracks, 4 cups, 22 items with rarity odds) is `docs/GAME_DESIGN.md`. Drivers are cosmetic and have no stats; only `KartStats` (vehicles) carry performance.
`SurfaceType`, `KartStats`, `DriverData`, `ItemData`, `TrackData`, `CupData` are Resource classes in `src/data`; instances live in `data/`.
Surfaces carry grip, speed, acceleration, drag, drift factor, dirt colour/rate, particles, decal, audio and rumble.
Track collision shapes will reference a `SurfaceType` through node metadata `surface_id` (M1).

## Look and VFX (M2, `src/vfx`, `src/shaders`)
- `cel.gdshader`: 3 light bands, halftone dots in shadow, rim light, Albedo/Normal/ORM, triplanar dirt mask (bottom-up). `outline.gdshader` is an inverted-hull `next_pass`. `CelMaterial` builds both.
- `DirtModel` (pure rules) is stepped in `KartBody._physics_process` (deterministic, ready for netcode). Mud/sand/snow add dirt, water washes it off.
- `KartFx` (child of `KartVisual`) drives the dirt uniforms, `WheelFx` particles (spray per surface, drift sparks, boost flame) and `TireTracks` (120-decal ring buffer, fades over 14 s).
- `ComicVfx` (CanvasLayer) shows onomatopoeia popups (via `EventBus.comic_popup_requested` or kart events), speedlines, impact flash and the screen mud splat.
- Missing textures fall back to `PlaceholderTextures`. CI job `render-check` runs `scenes/drive_test.tscn --autodrive --screenshots` with software Vulkan and fails on shader/script errors.

## Menus (`src/ui/menu`, `scenes/menu`)
- `MenuScreen` is the base for every menu: applies `ComicTheme`, draws `ComicBackdrop`, plays UI sounds, handles Back (ui_cancel / B), restores controller focus and rebuilds on `locale_changed`. Scenes are just a root `Control` with a script; the UI is built in code.
- `main_menu` (Play / Options / Quit), `options_menu` (tabs Graphics, Audio, Gameplay, Controls; LB/RB or PageUp/PageDown switch tabs; every row is bound to `Settings`, saved on exit; key and gamepad rebinding via `Settings.rebind_action`), `select_menu` (driver + kart with `PreviewStage` 3D turntable, stat bars from `KartStats` (drivers have none), locked entries can be unlocked with coins, choice stored in `SaveManager.data.selected`).
- `MenuScreen.RACE_SCENE` is the single place that decides which scene starts after selection (currently `drive_test.tscn`; M3 swaps it for the race flow).
- Final `ui_panel`, `ui_button`, `ui_button_focus` textures (9-slice, margin 48) are picked up automatically when present; otherwise flat comic styleboxes are used.

## Netcode plan (M4)
Host-authoritative. Kart physics will run in a deterministic fixed-step function (60 Hz) separate from rendering so that client prediction and rollback/reconciliation are possible. `NetSim` (already present) simulates latency, jitter and packet loss for tests.

## Physics layers
1 world, 2 karts, 3 items, 4 triggers, 5 destructibles.

## Race and items (M3, `src/race`, `src/items`, `src/ui`)
- `RaceManager` steps everything in one fixed order from `_physics_process`: countdown and start boost, `RaceProgress` (ordered checkpoints and laps), ranking, wrong-way, respawn (off track, flipped, stuck), slipstream, pickups, item use, bots. Karts only see `KartInput`, so bots and (later) network inputs use the same path as a player.
- `TrackPath` is the closed centerline (nearest segment, curvature, racing line). `BotDriver` has 3 difficulties (`PROFILES`): racing line, cornering speed from curvature, drift, nitro, delayed item use, human mistakes, reversing out of walls.
- Drift nitro: `DriftSystem` still measures drift levels, but a finished drift no longer boosts directly. It fills the `NitroTank` (`NitroTank.release_gain`, plus a small trickle while drifting); the player burns it with the `nitro` action.
- Items: `ItemPool.ACTIVE_IDS` (mud_bomb, nitro, oil_slick, homing_rocket, shield), weights per position from `ItemData`, rolled with a seeded RNG. `KartItems` handles the roulette. Projectiles extend `ItemProjectile` and hit by distance checks. Shield and stun live on `KartBody` (`apply_hit`).
- HUD (`RaceHud`, `Minimap`) is built in code; icons go through `AssetLoader` so the batch 3 art drops in by file name.
- CI: `tests` job runs a headless 1-lap race smoke test (`--autorace`).

## Farm track and weather twist (`src/track`, `src/props`)
- `TrackSpline` turns control points (closed Catmull-Rom) into an evenly spaced centerline; `FarmTrack` builds road stretches per surface (gravel, mud), fences, puddles, scenery and `DestructibleProp`s, plus a hay-bale shortcut across the sharpest bend (shorter than one gate span, so lap counting stays valid).
- `Weather` holds the pure rules (seeded lap schedule, wetness stepping, blending a surface towards mud). `SurfaceRegistry.set_wetness` applies the wetness to every collider surface, so grip, speed, drag, drift and dirt follow the rain. `WeatherTwist` is the reusable node: sky/sun/fog, rain particles, wet materials, puddles (solid only when wet) and the HUD hint.
- `DestructibleProp` (layer 5) swaps to the pre-fractured `_broken` model when a kart hits it above its break speed; debris is capped and fades after 6 s.
- `race_scene.gd --track=farm|graybox|<M5 track id>` (default farm).

## M5 tracks and twists (`src/track`)
- `TrackDefs`: data of the 11 graybox tracks plus 3 variants (city_night, quarry_floodlight, village_fog): star-shaped spline (cannot self-cross), surface stretches, colours, time of day (sky/sun/fog presets).
- `RallyTrack`: generic builder (road per surface, ground, walls, MultiMesh scenery, lamps at night, optional shortcut with a gate). No textures yet: colours from the surface table.
- `TwistRules` (pure, seeded) defines lap levels (0..1), environment modifiers and object placements (crosser, blocker, patch) for the 11 twists. `TrackTwist` builds them as AnimatableBody3D on the track and drives them from the leader lap and `RaceManager.race_time`, so all peers match without net messages. Fog light item (`fx.fog`) cuts the twist fog for the viewed kart.

## Progression (save v2)

- `Progression` (src/core/progression.gd): pure XP curve, race rewards, level rewards. Works on the save dictionary.
- `UnlockCatalog`: scans `data/{drivers,karts,tracks,cups,parts}`. Rule per entry: cost 0/level 0 = default; cost 0/level N = free at level N; cost C = buyable (from level N if set).
- `PartData` (data/parts): tires, spoiler, paint, sticker, horn, pose, mode. Performance parts must sum to ~0 (tested): no pay-to-win, no lootboxes.
- `KartBuild`: body (`KartStats`) + tires + spoiler -> race stats. Drivers have no stats (cosmetic only).
- `SaveManager` v2 adds `equipped`, new unlock categories; `migrate()` keeps v1 progress.
- UI: `GarageMenu` (select menu -> Garage), `RewardPanel` after each race.

## Driver gags and passives

`DriverGags` (logic, local) maps gameplay events to `EventBus.driver_gag_requested`; `DriverGagFx` plays the model animation `gag_<id>`, flashes prop nodes, speech bubbles and the horn (`audio/horn_<set>_N.ogg`). `EventBus.kart_stuck` is a local cosmetic signal from `KartBody`. Passives: `KartBody.driver` + `driver_bonuses_on` (host's lobby switch `driver_bonuses` travels in the race config; each human's driver id travels in the roster) feed `DriverBonus.multiplier`. The winner's `DriverData.win_pose` plays on the podium.
