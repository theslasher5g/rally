# M0 – Known limitations
- Godot was not run in the cloud environment: scripts are syntax-checked with gdtoolkit only. First editor run may reveal small API/typing fixes.
- GodotSteam and GUT are not committed; install via `tools/setup_addons.sh`.
- `steam_appid.txt` not committed (use 480 for tests; real App ID needed for release).
- Audio buses are created at runtime; no `default_bus_layout.tres` yet.
- No gameplay scenes yet (M1).
