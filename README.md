# MUD RUSH (working title)

Comic-style rally kart party racer for Steam. Godot 4.x, GDScript, GodotSteam.
Detailed, physical world (mud, dirt, tire tracks) meets cel-shaded comic look.

## Status
**Milestone M3 – race and items** (M0-M2 done). `scenes/race_test.tscn` is a full race: 8 karts (you + 7 bots), laps, checkpoints, positions, 5 items, drift nitro, HUD. Controls: WASD, Shift = drift, C / RB = burn nitro, E = item (hold R to throw backwards), Q = trick in the air, T = respawn. See `docs/ARCHITECTURE.md` and `docs/KNOWN_LIMITATIONS_M2.md`.

## Quick start (editor)
1. Install Godot 4.4+ (stable, standard build, not .NET).
2. `tools/setup_addons.sh gut` (test framework). Optional: `GODOTSTEAM_URL=<zip> tools/setup_addons.sh steam`.
3. Open `project.godot` in Godot, let it import, press **F5**. The boot scene prints a self-check
   (autoloads, audio buses, data resources, asset fallbacks). **F3** = debug overlay, **F4** = free camera.
4. Run tests: enable the GUT plugin (Project Settings → Plugins), open the GUT panel, or headless:
   `godot --headless -s addons/gut/gut_cmdln.gd -gexit`

Without GodotSteam the game runs offline. For Steam testing put `480` in `steam_appid.txt` next to the executable.

## Layout
| Path | Content |
|---|---|
| `src/core` | Autoloads and core services (EventBus, Settings, SaveManager, SteamService, AssetLoader, ...) |
| `src/data` | Resource classes (SurfaceType, KartStats, DriverData, ItemData, TrackData, CupData) |
| `data/` | `.tres` instances of the above plus `localization/strings.csv` |
| `assets/` | Final art/audio from the asset artist, strictly by manifest (`docs/ASSET_REQUESTS.md`) |
| `src/debug`, `src/ui`, `scenes/` | Debug tools, UI scripts, scenes |
| `tests/unit` | GUT tests |
| `tools/` | Addon setup, asset validation |

## Assets
All assets are loaded by manifest path through `AssetLoader`. Missing ones are replaced by generated placeholders.
`docs/ASSET_REQUESTS.md` is the living request list for the asset artist.
