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
`SurfaceType`, `KartStats`, `DriverData`, `ItemData`, `TrackData`, `CupData` are Resource classes in `src/data`; instances live in `data/`.
Surfaces carry grip, speed, acceleration, drag, drift factor, dirt colour/rate, particles, decal, audio and rumble.
Track collision shapes will reference a `SurfaceType` through node metadata `surface_id` (M1).

## Look and VFX (M2, `src/vfx`, `src/shaders`)
- `cel.gdshader`: 3 light bands, halftone dots in shadow, rim light, Albedo/Normal/ORM, triplanar dirt mask (bottom-up). `outline.gdshader` is an inverted-hull `next_pass`. `CelMaterial` builds both.
- `DirtModel` (pure rules) is stepped in `KartBody._physics_process` (deterministic, ready for netcode). Mud/sand/snow add dirt, water washes it off.
- `KartFx` (child of `KartVisual`) drives the dirt uniforms, `WheelFx` particles (spray per surface, drift sparks, boost flame) and `TireTracks` (120-decal ring buffer, fades over 14 s).
- `ComicVfx` (CanvasLayer) shows onomatopoeia popups (via `EventBus.comic_popup_requested` or kart events), speedlines, impact flash and the screen mud splat.
- Missing textures fall back to `PlaceholderTextures`. CI job `render-check` runs `scenes/drive_test.tscn --autodrive --screenshots` with software Vulkan and fails on shader/script errors.

## Netcode plan (M4)
Host-authoritative. Kart physics will run in a deterministic fixed-step function (60 Hz) separate from rendering so that client prediction and rollback/reconciliation are possible. `NetSim` (already present) simulates latency, jitter and packet loss for tests.

## Physics layers
1 world, 2 karts, 3 items, 4 triggers, 5 destructibles.
