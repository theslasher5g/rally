# M3 (Race and items) - Known limitations
- Only the graybox track exists. The volcano track and the farm art come with batch 3 and M5; checkpoints, grid and pickups are generated from the centerline.
- Item icons, HUD frames, checkpoint arches and impact VFX are generated placeholders (AssetLoader fallbacks). Real files under the manifest paths replace them without code changes.
- Coins are counted and shown but have no gameplay effect yet (no top-speed bonus, not saved).
- Bots tune is a first pass: hard bots still crash occasionally (they respawn) and bots do not take items on purpose or block. Rubber-banding is not implemented.
- Slipstream, trick and start-boost values are first guesses and need playtesting. Tricks have no animation beyond a spin of the kart body.
- Kart-to-kart collisions are plain rigid-body contacts. Respawn has no invulnerability or fade.
- Only the player kart has camera, comic VFX and HUD; split screen is not planned.
- Race results screen, rematch flow and online play are not part of M3 (M4/M5). Unit tests for physics-heavy parts (items hitting karts) are covered by the headless race smoke test, not by GUT.
- Local test runs here used a small GUT stand-in because GUT could not be downloaded in the cloud container; CI uses the real GUT.
