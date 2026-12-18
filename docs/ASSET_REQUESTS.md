# ASSET REQUESTS

Living list of every asset the game needs. Hand this file 1:1 to the asset artist (ChatGPT "Astra"). **The code loads assets only via these exact paths** (see `src/core/asset_loader.gd`); missing assets fall back to generated placeholders, so deliver in any order.

## Global rules

- File names: lowercase, snake_case. Units: meters. Axes: +Y up, -Z forward.
- Textures: PBR, ORM packing (R=AO, G=Roughness, B=Metallic), sRGB for albedo only.
- Kart ≈ 2 m long, max 15k tris; character max 8k tris; items max 3k tris.
- Style: **"Comic meets detail"** — stylized comic look with bold colors and clean shapes (the game adds cel-shading and outlines in the shader, so do NOT bake outlines or hard shadows into 3D textures), but detailed, believable materials (mud, metal, rubber).
- Karts need neutral light paint so dirt accumulation (mud brown, sand beige, snow white) is visible.
- Validate with `python3 tools/validate_assets.py` before delivery.

## Priorities

- **P0**: Needed for M1 (driving feel / first look)
- **P1**: Needed for M2/M3 (look + race)
- **P2**: Needed for M4-M6 (content, polish)
- **P3**: Nice to have

## Asset list

### Kart

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| default | `/assets/karts/default/kart_default.glb` | GLB, ~2 m long, max 15k tris | — | Comic/cel-shaded rally kart, chunky proportions, big wheels, visible suspension arms, exposed engine/exhaust, antenna with small flag (separate mesh 'antenna' for sway). Clean paint areas so the dirt-mask shader can accumulate mud. Separate nodes: Body, Wheel_FL/FR/RL/RR, Antenna, Spoiler. Origin at center of the four wheel contacts on the ground, forward = -Z, up = +Y. Balanced all-rounder, red/orange. | P0 | delivered |
| buggy | `/assets/karts/buggy/kart_buggy.glb` | GLB, ~2 m long, max 15k tris | — | Dune Hopper (buggy): Light sand buggy: open tubular roll cage, long-travel suspension, big rear paddle tyres, bucket seat. Light sand/orange paint. Same node layout as kart_default (Body, Wheel_FL/FR/RL/RR, Antenna, Spoiler). Clean light paint areas for dirt accumulation; origin at the center of the wheel contacts, forward -Z. | P2 | delivered |
| quad | `/assets/karts/quad/kart_quad.glb` | GLB, ~2 m long, max 15k tris | — | Mud Crab (quad / ATV): Wide four-wheel ATV: fat knobby tyres, handlebars, front and rear racks, mud guards. Light neutral paint. Same node layout as kart_default (Body, Wheel_FL/FR/RL/RR, Antenna, Spoiler). Clean light paint areas for dirt accumulation; origin at the center of the wheel contacts, forward -Z. | P2 | delivered |
| bike | `/assets/karts/bike/kart_bike.glb` | GLB, ~2 m long, max 15k tris | — | Dirt Hornet (enduro motorbike): Enduro motorbike with rider seat position matching the character pose (seated, hands on handlebar), knobby tyres, high fender, number plate. Nodes: Body, Wheel_F, Wheel_R, Handlebar, Antenna. Lean is done in code (rotate the whole model).  Clean light paint areas for dirt accumulation; origin at the center of the wheel contacts, forward -Z. | P2 | delivered |
| truck | `/assets/karts/truck/kart_truck.glb` | GLB, ~2 m long, max 15k tris | — | Iron Bull (trophy truck): Heavy pickup-style trophy truck: roll cage, high ground clearance, big mud tyres, roof lights, spare tyre on the bed. Light paint. Same node layout as kart_default (Body, Wheel_FL/FR/RL/RR, Antenna, Spoiler). Clean light paint areas for dirt accumulation; origin at the center of the wheel contacts, forward -Z. | P2 | delivered |
| coupe | `/assets/karts/coupe/kart_coupe.glb` | GLB, ~2 m long, max 15k tris | — | Gravel Fury (rally coupe): Rear-wheel-drive gravel rally coupe in classic Group B style: boxy flares, wide arches, roof scoop, auxiliary lamps, rally mudflaps. Light paint with space for sponsor decals. Same node layout as kart_default (Body, Wheel_FL/FR/RL/RR, Antenna, Spoiler). Clean light paint areas for dirt accumulation; origin at the center of the wheel contacts, forward -Z. | P2 | delivered |

### Kart texture

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| default | `/assets/karts/default/kart_default_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_default. Keep a neutral light base color on body so dirt overlays read well. | P0 | delivered |
| default | `/assets/karts/default/kart_default_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_default. Keep a neutral light base color on body so dirt overlays read well. | P0 | delivered |
| default | `/assets/karts/default/kart_default_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_default. Keep a neutral light base color on body so dirt overlays read well. | P0 | delivered |
| buggy | `/assets/karts/buggy/kart_buggy_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_buggy. Neutral light base color so dirt overlays read well. | P2 | delivered |
| buggy | `/assets/karts/buggy/kart_buggy_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_buggy. Neutral light base color so dirt overlays read well. | P2 | delivered |
| buggy | `/assets/karts/buggy/kart_buggy_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_buggy. Neutral light base color so dirt overlays read well. | P2 | delivered |
| quad | `/assets/karts/quad/kart_quad_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_quad. Neutral light base color so dirt overlays read well. | P2 | delivered |
| quad | `/assets/karts/quad/kart_quad_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_quad. Neutral light base color so dirt overlays read well. | P2 | delivered |
| quad | `/assets/karts/quad/kart_quad_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_quad. Neutral light base color so dirt overlays read well. | P2 | delivered |
| bike | `/assets/karts/bike/kart_bike_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_bike. Neutral light base color so dirt overlays read well. | P2 | delivered |
| bike | `/assets/karts/bike/kart_bike_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_bike. Neutral light base color so dirt overlays read well. | P2 | delivered |
| bike | `/assets/karts/bike/kart_bike_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_bike. Neutral light base color so dirt overlays read well. | P2 | delivered |
| truck | `/assets/karts/truck/kart_truck_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_truck. Neutral light base color so dirt overlays read well. | P2 | delivered |
| truck | `/assets/karts/truck/kart_truck_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_truck. Neutral light base color so dirt overlays read well. | P2 | delivered |
| truck | `/assets/karts/truck/kart_truck_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_truck. Neutral light base color so dirt overlays read well. | P2 | delivered |
| coupe | `/assets/karts/coupe/kart_coupe_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_coupe. Neutral light base color so dirt overlays read well. | P2 | delivered |
| coupe | `/assets/karts/coupe/kart_coupe_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_coupe. Neutral light base color so dirt overlays read well. | P2 | delivered |
| coupe | `/assets/karts/coupe/kart_coupe_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_coupe. Neutral light base color so dirt overlays read well. | P2 | delivered |

### Character

Drivers are cosmetic (looks, gags, voice). Only a tiny optional passive (max +-3 %, off by default) exists, see `docs/GAME_DESIGN.md`. The briefs describe looks and personality.

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| rusty | `/assets/characters/rusty/char_rusty.glb` | GLB, max 8k tris | — | Grinning mechanic with goggles. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P0 | delivered |
| rusty | `/assets/characters/rusty/char_rusty_portrait.png` | PNG transparent | 512x512 | Portrait of rusty, comic ink outline, expressive face. | P0 | delivered |
| rusty | `/assets/characters/rusty/char_rusty_icon.png` | PNG transparent | 128x128 | Round head icon of rusty for HUD/minimap. | P0 | delivered |
| bella | `/assets/characters/bella/char_bella.glb` | GLB, max 8k tris | — | Fearless farm girl, braids, overalls. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | delivered |
| bella | `/assets/characters/bella/char_bella_portrait.png` | PNG transparent | 512x512 | Portrait of bella, comic ink outline, expressive face. | P2 | delivered |
| bella | `/assets/characters/bella/char_bella_icon.png` | PNG transparent | 128x128 | Round head icon of bella for HUD/minimap. | P2 | delivered |
| kodiak | `/assets/characters/kodiak/char_kodiak.glb` | GLB, max 8k tris | — | Huge bearded lumberjack. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | delivered |
| kodiak | `/assets/characters/kodiak/char_kodiak_portrait.png` | PNG transparent | 512x512 | Portrait of kodiak, comic ink outline, expressive face. | P2 | delivered |
| kodiak | `/assets/characters/kodiak/char_kodiak_icon.png` | PNG transparent | 128x128 | Round head icon of kodiak for HUD/minimap. | P2 | delivered |
| bolt_9000 | `/assets/characters/bolt_9000/char_bolt_9000.glb` | GLB, max 8k tris | — | Bolt-9000: Clunky workshop robot built from scrap parts, slightly rusty, flashlight eyes. Gags (animation `gag_*` + nodes): `Bolt Eyes` with `Eyes_Arrow` (eyes turn into arrows on boost), `OilDrip` (drips oil when hit), `EarPipe_L`/`EarPipe_R` (smoke on water item). Comic proportions (big head), seated pose in kart + animations `idle`, `win`, `lose`, `gag_*`. | P1 | delivered |
| bolt_9000 | `/assets/characters/bolt_9000/char_bolt_9000_portrait.png` | PNG transparent | 512x512 | Portrait of bolt_9000, comic ink outline, expressive face. | P1 | delivered |
| bolt_9000 | `/assets/characters/bolt_9000/char_bolt_9000_icon.png` | PNG transparent | 128x128 | Round head icon of bolt_9000 for HUD/minimap. | P1 | delivered |
| schnitzel_sue | `/assets/characters/schnitzel_sue/char_schnitzel_sue.glb` | GLB, max 8k tris | — | Schnitzel Sue: Stocky rally pig with aviator goggles and helmet, curly tail, confident. Nodes: `Sue Tail` (whirls in drift), `MudTub` (podium mud bath; win pose). Comic proportions (big head), seated pose in kart + animations `idle`, `win`, `lose`, `gag_*`. | P1 | delivered |
| schnitzel_sue | `/assets/characters/schnitzel_sue/char_schnitzel_sue_portrait.png` | PNG transparent | 512x512 | Portrait of schnitzel_sue, comic ink outline, expressive face. | P1 | delivered |
| schnitzel_sue | `/assets/characters/schnitzel_sue/char_schnitzel_sue_icon.png` | PNG transparent | 128x128 | Round head icon of schnitzel_sue for HUD/minimap. | P1 | delivered |
| opa_hubert | `/assets/characters/opa_hubert/char_opa_hubert.glb` | GLB, max 8k tris | — | Grandpa Hubert: Gnarled old farmer with flat cap, rubber boots and moustache; combine-harvester look on the kart. Node: `Hubert Horn` (honks constantly). Extra file: `deco_opa_hubert_combine.glb` (kart deco). Falls asleep briefly when leading (`gag_sleep`). Comic proportions (big head), seated pose in kart + animations `idle`, `win`, `lose`, `gag_*`. | P1 | delivered |
| opa_hubert | `/assets/characters/opa_hubert/char_opa_hubert_portrait.png` | PNG transparent | 512x512 | Portrait of opa_hubert, comic ink outline, expressive face. | P1 | delivered |
| opa_hubert | `/assets/characters/opa_hubert/char_opa_hubert_icon.png` | PNG transparent | 128x128 | Round head icon of opa_hubert for HUD/minimap. | P1 | delivered |
| captain_kiesel | `/assets/characters/captain_kiesel/char_captain_kiesel.glb` | GLB, max 8k tris | — | Captain Kiesel: Good-natured quarry giant of gravel and rock with hi-vis vest, hard hat and moustache. Nodes: `Kiesel Pebble_01`..`Kiesel Pebble_10` (pebbles crumble on hits and are picked up again). Extra file: `prop_kiesel_pebble.glb`. Comic proportions (big head), seated pose in kart + animations `idle`, `win`, `lose`, `gag_*`. | P1 | delivered |
| captain_kiesel | `/assets/characters/captain_kiesel/char_captain_kiesel_portrait.png` | PNG transparent | 512x512 | Portrait of captain_kiesel, comic ink outline, expressive face. | P1 | delivered |
| captain_kiesel | `/assets/characters/captain_kiesel/char_captain_kiesel_icon.png` | PNG transparent | 128x128 | Round head icon of captain_kiesel for HUD/minimap. | P1 | delivered |
| mia_matschbaum | `/assets/characters/mia_matschbaum/char_mia_matschbaum.glb` | GLB, max 8k tris | — | Mia Mudtree: Hyperactive forest ranger with pigtails, squirrel co-driver, kart decorated with branches. Nodes: `Mia Squirrel` (throws nuts as deco particles), `Rope` (squirrel pulls the kart free when stuck). Extra files: `deco_mia_branches.glb`, `prop_mia_nut.glb`. Comic proportions (big head), seated pose in kart + animations `idle`, `win`, `lose`, `gag_*`. | P1 | delivered |
| mia_matschbaum | `/assets/characters/mia_matschbaum/char_mia_matschbaum_portrait.png` | PNG transparent | 512x512 | Portrait of mia_matschbaum, comic ink outline, expressive face. | P1 | delivered |
| mia_matschbaum | `/assets/characters/mia_matschbaum/char_mia_matschbaum_icon.png` | PNG transparent | 128x128 | Round head icon of mia_matschbaum for HUD/minimap. | P1 | delivered |
| driver extras | `/assets/characters/<id>/deco_opa_hubert_combine.glb`, `deco_mia_branches.glb`, `prop_kiesel_pebble.glb`, `prop_mia_nut.glb` | GLB | — | Extra props named in the rows above. | P1 | delivered |

### Track texture

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm | `/assets/tracks/farm/farm_road_asphalt.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| farm | `/assets/tracks/farm/farm_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| farm | `/assets/tracks/farm/farm_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| farm | `/assets/tracks/farm/farm_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| volcano | `/assets/tracks/volcano/volcano_road_asphalt.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| volcano | `/assets/tracks/volcano/volcano_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| volcano | `/assets/tracks/volcano/volcano_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| volcano | `/assets/tracks/volcano/volcano_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |

### Track skybox

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm | `/assets/tracks/farm/skybox_farm.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for farm. | P1 | delivered |
| volcano | `/assets/tracks/volcano/skybox_volcano.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for volcano. | P1 | delivered |

### Track props

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm | `/assets/tracks/farm/prop_farm_<name>.glb` | GLB, <5k tris each | — | Props: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. Destructible ones (crate, barrel, hay bale, fence) as separate GLBs with a *_broken variant (pre-fractured pieces). | P1 | delivered |
| volcano | `/assets/tracks/volcano/prop_volcano_<name>.glb` | GLB, <5k tris each | — | Props: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. Destructible ones (crate, barrel, hay bale, fence) as separate GLBs with a *_broken variant (pre-fractured pieces). | P1 | delivered |

### VFX

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_splash | `/assets/vfx/vfx_mud_splash_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Brown mud splash burst. Frame grid: 8x4 frames, 24 fps. | P1 | delivered |
| water_splash | `/assets/vfx/vfx_water_splash_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Water splash with droplets. Frame grid: 8x4, 24 fps. | P2 | delivered |
| dust_puff | `/assets/vfx/vfx_dust_puff_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Beige dust cloud. Frame grid: 8x4, 24 fps. | P1 | delivered |
| snow_puff | `/assets/vfx/vfx_snow_puff_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | White snow puff. Frame grid: 8x4, 24 fps. | P2 | delivered |
| boost_flame | `/assets/vfx/vfx_boost_flame_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Exhaust flame/boost, loopable. Frame grid: 8x2, 30 fps. | P1 | delivered |
| drift_spark | `/assets/vfx/vfx_drift_spark_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Drift sparks (white; tinted blue/orange/purple in code). Frame grid: 4x4, 30 fps. | P1 | delivered |
| impact_star | `/assets/vfx/vfx_impact_star_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Comic hit star burst. Frame grid: 4x4, 30 fps. | P1 | delivered |
| speedline | `/assets/vfx/vfx_speedline_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Radial comic speedlines overlay (tileable animated). Frame grid: 4x4, 30 fps. | P1 | delivered |
| explosion | `/assets/vfx/vfx_explosion_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Comic explosion. Frame grid: 8x4, 24 fps. | P1 | delivered |
| smoke_puff | `/assets/vfx/vfx_smoke_puff_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Grey smoke puff. Frame grid: 8x4, 24 fps. | P1 | delivered |

### VFX meta

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_splash | `/assets/vfx/vfx_mud_splash_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| water_splash | `/assets/vfx/vfx_water_splash_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P2 | delivered |
| dust_puff | `/assets/vfx/vfx_dust_puff_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| snow_puff | `/assets/vfx/vfx_snow_puff_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P2 | delivered |
| boost_flame | `/assets/vfx/vfx_boost_flame_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| drift_spark | `/assets/vfx/vfx_drift_spark_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| impact_star | `/assets/vfx/vfx_impact_star_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| speedline | `/assets/vfx/vfx_speedline_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| explosion | `/assets/vfx/vfx_explosion_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| smoke_puff | `/assets/vfx/vfx_smoke_puff_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |

### Onomatopoeia

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| bam | `/assets/vfx/onomatopoeia/ono_bam.png` | PNG transparent | 1024 wide | Comic lettering 'BAM!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| wham | `/assets/vfx/onomatopoeia/ono_wham.png` | PNG transparent | 1024 wide | Comic lettering 'WHAM!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| whoosh | `/assets/vfx/onomatopoeia/ono_whoosh.png` | PNG transparent | 1024 wide | Comic lettering 'WHOOSH!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| splash | `/assets/vfx/onomatopoeia/ono_splash.png` | PNG transparent | 1024 wide | Comic lettering 'SPLASH!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| boom | `/assets/vfx/onomatopoeia/ono_boom.png` | PNG transparent | 1024 wide | Comic lettering 'BOOM!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| zoom | `/assets/vfx/onomatopoeia/ono_zoom.png` | PNG transparent | 1024 wide | Comic lettering 'ZOOM!' with thick outline, bold colors, slight tilt. | P2 | delivered |
| crash | `/assets/vfx/onomatopoeia/ono_crash.png` | PNG transparent | 1024 wide | Comic lettering 'CRASH!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| splat | `/assets/vfx/onomatopoeia/ono_splat.png` | PNG transparent | 1024 wide | Comic lettering 'SPLAT!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| pow | `/assets/vfx/onomatopoeia/ono_pow.png` | PNG transparent | 1024 wide | Comic lettering 'POW!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| vroom | `/assets/vfx/onomatopoeia/ono_vroom.png` | PNG transparent | 1024 wide | Comic lettering 'VROOM!' with thick outline, bold colors, slight tilt. | P2 | delivered |
| yeah | `/assets/vfx/onomatopoeia/ono_yeah.png` | PNG transparent | 1024 wide | Comic lettering 'YEAH!' with thick outline, bold colors, slight tilt. | P2 | delivered |

### Decal

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_splat | `/assets/decals/decal_mud_splat.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Screen mud splat (sight obstruction) 2048x2048, comic-detailed. | P1 | delivered |
| tire_track | `/assets/decals/decal_tire_track.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Tire track strip, tileable along length, comic-detailed. | P1 | requested |
| mud_puddle | `/assets/decals/decal_mud_puddle.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Puddle blob, comic-detailed. | P2 | delivered |
| scorch | `/assets/decals/decal_scorch.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Burn mark, comic-detailed. | P2 | delivered |
| oil_stain | `/assets/decals/decal_oil_stain.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Oil stain, comic-detailed. | P2 | delivered |
| skid_mark | `/assets/decals/decal_skid_mark.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Skid mark, comic-detailed. | P2 | delivered |

### Dirt mask

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud | `/assets/dirt/dirt_mask_mud.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where mud accumulates; white = dirt appears first. | P1 | delivered |
| sand | `/assets/dirt/dirt_mask_sand.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where sand accumulates; white = dirt appears first. | P1 | delivered |
| snow | `/assets/dirt/dirt_mask_snow.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where snow accumulates; white = dirt appears first. | P1 | delivered |
| dust | `/assets/dirt/dirt_mask_dust.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where dust accumulates; white = dirt appears first. | P3 | delivered |

### UI

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| panel | `/assets/ui/ui_panel.png` | PNG transparent | 512x512 | Comic speech-bubble panel, 9-slice friendly. | P2 | delivered |
| button | `/assets/ui/ui_button.png` | PNG transparent | 512x128 | Menu button, normal state. | P2 | delivered |
| button_focus | `/assets/ui/ui_button_focus.png` | PNG transparent | 512x128 | Menu button, focused/pressed. | P2 | delivered |
| logo | `/assets/ui/ui_logo.png` | PNG transparent | 2048x1024 | MUD RUSH logo with mud drips. | P2 | delivered |
| minimap_frame | `/assets/ui/ui_minimap_frame.png` | PNG transparent | 512x512 | Minimap frame. | P1 | delivered |
| item_slot | `/assets/ui/ui_item_slot.png` | PNG transparent | 256x256 | Item slot frame. | P1 | delivered |
| position_badge | `/assets/ui/ui_position_badge.png` | PNG transparent | 2048x256 | Race position badges 1-8 in one sheet. | P1 | delivered |
| lap_banner | `/assets/ui/ui_lap_banner.png` | PNG transparent | 512x128 | Lap counter banner. | P1 | delivered |
| coin | `/assets/ui/ui_coin.png` | PNG transparent | 128x128 | Coin icon. | P2 | delivered |
| speed_bubble | `/assets/ui/ui_speed_bubble.png` | PNG transparent | 512x512 | Speech-bubble for popups. | P2 | delivered |
| lock_icon | `/assets/ui/ui_lock.png` | PNG transparent | 128x128 | Padlock icon for locked drivers/karts in the selection menu (used by the menu M-UI, optional). | P2 | delivered |
| menu_bg | `/assets/ui/ui_menu_bg.png` | PNG | 1920x1080 | Optional comic menu backdrop (sunburst + halftone). Until delivered the menus draw this procedurally. | P3 | delivered |
| slider_knob | `/assets/ui/ui_slider_knob.png` | PNG transparent | 64x64 | Slider grabber for the options menu (procedural circle until delivered). | P3 | delivered |

### UI font

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| title | `/assets/ui/fonts/<name>.ttf` | TTF/OTF | — | Comic display font for titles (OFL/commercial-OK licence required). | P2 | requested |
| body | `/assets/ui/fonts/<name>.ttf` | TTF/OTF | — | Readable comic body font, supports ä ö ü ß. | P2 | requested |

### Item

Full item list with categories, rarity and odds: `docs/GAME_DESIGN.md` (22 items; `mini_tornado` was dropped, its rows are removed).

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_bomb | `/assets/items/item_mud_bomb.glb` | GLB, max 3k tris | — | Mud bomb: lumpy brown sphere with fuse. ~0.5 m, origin at center. | P0 | delivered |
| mud_bomb | `/assets/items/item_mud_bomb_icon.png` | PNG transparent | 256x256 | HUD icon for mud_bomb, bold outline. | P0 | delivered |
| nitro | `/assets/items/item_nitro.glb` | GLB, max 3k tris | — | Nitro canister with blue flame decals. ~0.5 m, origin at center. | P1 | delivered |
| nitro | `/assets/items/item_nitro_icon.png` | PNG transparent | 256x256 | HUD icon for nitro, bold outline. | P1 | delivered |
| oil_slick | `/assets/items/item_oil_slick.glb` | GLB, max 3k tris | — | Oil can / flat puddle model. ~0.5 m, origin at center. | P1 | delivered |
| oil_slick | `/assets/items/item_oil_slick_icon.png` | PNG transparent | 256x256 | HUD icon for oil_slick, bold outline. | P1 | delivered |
| homing_rocket | `/assets/items/item_homing_rocket.glb` | GLB, max 3k tris | — | Signal rocket: red/white flare rocket (realistic shape, comic proportions). ~0.5 m, origin at center. | P1 | delivered |
| homing_rocket | `/assets/items/item_homing_rocket_icon.png` | PNG transparent | 256x256 | HUD icon for homing_rocket, bold outline. | P1 | delivered |
| leader_hunter | `/assets/items/item_leader_hunter.glb` | GLB, max 3k tris | — | Blue flare shell (Leuchtgeschoss) with a light-trail tail, hunts the 1st place kart. ~0.5 m, origin at center. | P1 | delivered |
| leader_hunter | `/assets/items/item_leader_hunter_icon.png` | PNG transparent | 256x256 | HUD icon for leader_hunter, bold outline. | P1 | delivered |
| shield | `/assets/items/item_shield.glb` | GLB, max 3k tris | — | Translucent bubble shell (unlit-friendly). ~0.5 m, origin at center. | P1 | delivered |
| shield | `/assets/items/item_shield_icon.png` | PNG transparent | 256x256 | HUD icon for shield, bold outline. | P1 | delivered |
| magnet | `/assets/items/item_magnet.glb` | GLB, max 3k tris | — | Red/silver horseshoe magnet. ~0.5 m, origin at center. | P1 | delivered |
| magnet | `/assets/items/item_magnet_icon.png` | PNG transparent | 256x256 | HUD icon for magnet, bold outline. | P1 | delivered |
| tow_rope | `/assets/items/item_tow_rope.glb` | GLB, max 3k tris | — | Rope with hook. ~0.5 m, origin at center. | P1 | delivered |
| tow_rope | `/assets/items/item_tow_rope_icon.png` | PNG transparent | 256x256 | HUD icon for tow_rope, bold outline. | P1 | delivered |
| water_cannon | `/assets/items/item_water_cannon.glb` | GLB, max 3k tris | — | Chunky water cannon / hose nozzle. ~0.5 m, origin at center. | P1 | delivered |
| water_cannon | `/assets/items/item_water_cannon_icon.png` | PNG transparent | 256x256 | HUD icon for water_cannon, bold outline. | P1 | delivered |
| tire_stack | `/assets/items/item_tire_stack.glb` | GLB, max 3k tris | — | Stack of 4 tyres tied with a strap, ~0.6 m, rolls like a barrel. ~0.5 m, origin at center. Rarity: common. | P2 | delivered |
| tire_stack | `/assets/items/item_tire_stack_icon.png` | PNG transparent | 256x256 | HUD icon for tire_stack, bold outline; rarity frame colour is added in code. | P2 | delivered |
| rock_cannon | `/assets/items/item_rock_cannon.glb` | GLB, max 3k tris | — | Small rugged mortar/cannon on a tripod loaded with grey rocks. ~0.5 m, origin at center. Rarity: epic. | P2 | delivered |
| rock_cannon | `/assets/items/item_rock_cannon_icon.png` | PNG transparent | 256x256 | HUD icon for rock_cannon, bold outline; rarity frame colour is added in code. | P2 | delivered |
| spare_tire | `/assets/items/item_spare_tire.glb` | GLB, max 3k tris | — | Spare wheel with tyre and rim, ~0.6 m, rear-mount bracket. ~0.5 m, origin at center. Rarity: common. | P2 | delivered |
| spare_tire | `/assets/items/item_spare_tire_icon.png` | PNG transparent | 256x256 | HUD icon for spare_tire, bold outline; rarity frame colour is added in code. | P2 | delivered |
| fog_light | `/assets/items/item_fog_light.glb` | GLB, max 3k tris | — | Round yellow rally auxiliary lamp on a bracket with light cone mesh. ~0.5 m, origin at center. Rarity: common. | P2 | delivered |
| fog_light | `/assets/items/item_fog_light_icon.png` | PNG transparent | 256x256 | HUD icon for fog_light, bold outline; rarity frame colour is added in code. | P2 | delivered |
| mud_armor | `/assets/items/item_mud_armor.glb` | GLB, max 3k tris | — | Chunky plate-like armour shell of caked brown mud with rivets, wraps around a kart; dirt colour is tinted in code. ~0.5 m, origin at center. Rarity: epic. | P2 | delivered |
| mud_armor | `/assets/items/item_mud_armor_icon.png` | PNG transparent | 256x256 | HUD icon for mud_armor, bold outline; rarity frame colour is added in code. | P2 | delivered |
| jump_ramp | `/assets/items/item_jump_ramp.glb` | GLB, max 3k tris | — | Folding wooden/steel kicker ramp, ~2 m wide, deploys flat on the ground (origin at the ground, ramp pointing -Z). ~0.5 m, origin at center. Rarity: common. | P2 | delivered |
| jump_ramp | `/assets/items/item_jump_ramp_icon.png` | PNG transparent | 256x256 | HUD icon for jump_ramp, bold outline; rarity frame colour is added in code. | P2 | delivered |
| slipstream_capsule | `/assets/items/item_slipstream_capsule.glb` | GLB, max 3k tris | — | Aerodynamic streamlined pod with swirling air streaks (stylised). ~0.5 m, origin at center. Rarity: rare. | P2 | delivered |
| slipstream_capsule | `/assets/items/item_slipstream_capsule_icon.png` | PNG transparent | 256x256 | HUD icon for slipstream_capsule, bold outline; rarity frame colour is added in code. | P2 | delivered |
| workshop_boost | `/assets/items/item_workshop_boost.glb` | GLB, max 3k tris | — | Spray gun / pressure washer lance with soap suds and a wrench badge. ~0.5 m, origin at center. Rarity: rare. | P2 | delivered |
| workshop_boost | `/assets/items/item_workshop_boost_icon.png` | PNG transparent | 256x256 | HUD icon for workshop_boost, bold outline; rarity frame colour is added in code. | P2 | delivered |
| nitro_triple | `/assets/items/item_nitro_triple.glb` | GLB, max 3k tris | — | Three nitro canisters in a rack with blue flame decals. ~0.5 m, origin at center. Rarity: epic. | P2 | delivered |
| nitro_triple | `/assets/items/item_nitro_triple_icon.png` | PNG transparent | 256x256 | HUD icon for nitro_triple, bold outline; rarity frame colour is added in code. | P2 | delivered |
| compass | `/assets/items/item_compass.glb` | GLB, max 3k tris | — | Brass compass with a stopwatch fused on top. ~0.5 m, origin at center. Rarity: common. | P2 | delivered |
| compass | `/assets/items/item_compass_icon.png` | PNG transparent | 256x256 | HUD icon for compass, bold outline; rarity frame colour is added in code. | P2 | delivered |
| rear_reflector | `/assets/items/item_rear_reflector.glb` | GLB, max 3k tris | — | Round convex rear-view mirror with chrome rim and a shine highlight. ~0.5 m, origin at center. Rarity: rare. | P2 | delivered |
| rear_reflector | `/assets/items/item_rear_reflector_icon.png` | PNG transparent | 256x256 | HUD icon for rear_reflector, bold outline; rarity frame colour is added in code. | P2 | delivered |
| radio_call | `/assets/items/item_radio_call.glb` | GLB, max 3k tris | — | Handheld rally radio with a coiled antenna and speech-bubble waves. ~0.5 m, origin at center. Rarity: rare. | P2 | delivered |
| radio_call | `/assets/items/item_radio_call_icon.png` | PNG transparent | 256x256 | HUD icon for radio_call, bold outline; rarity frame colour is added in code. | P2 | delivered |
| chaos_dice | `/assets/items/item_chaos_dice.glb` | GLB, max 3k tris | — | Big six-sided die ~0.7 m with different glowing symbols (small tyre, huge tyre, swirl), gold and purple, legendary look; glow and sparkle in code. ~0.5 m, origin at center. Rarity: legendary. | P2 | delivered |
| chaos_dice | `/assets/items/item_chaos_dice_icon.png` | PNG transparent | 256x256 | HUD icon for chaos_dice, bold outline; rarity frame colour is added in code. | P2 | delivered |
| item_box | `/assets/items/item_box.glb` | GLB, max 2k tris | — | Floating item box with '?' (comic, rotating idle). | P0 | delivered |
| item_box | `/assets/items/item_box_icon.png` | PNG transparent | 256x256 | Item box icon. | P1 | delivered |

### Audio SFX

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| engine_idle | `/assets/audio/sfx_engine_idle.ogg` | OGG Vorbis, 44.1 kHz | — | loopable engine idle. | P1 | delivered (synth) |
| engine_rev | `/assets/audio/sfx_engine_rev.ogg` | OGG Vorbis, 44.1 kHz | — | loopable engine at high rpm. | P1 | delivered (synth) |
| drift_loop | `/assets/audio/sfx_drift_loop.ogg` | OGG Vorbis, 44.1 kHz | — | tire squeal loop. | P1 | delivered (synth) |
| boost | `/assets/audio/sfx_boost.ogg` | OGG Vorbis, 44.1 kHz | — | boost whoosh. | P1 | delivered (synth) |
| mini_turbo | `/assets/audio/sfx_mini_turbo.ogg` | OGG Vorbis, 44.1 kHz | — | mini-turbo trigger. | P2 | delivered (synth) |
| item_pickup | `/assets/audio/sfx_item_pickup.ogg` | OGG Vorbis, 44.1 kHz | — | item box collected. | P2 | delivered (synth) |
| item_roulette | `/assets/audio/sfx_item_roulette.ogg` | OGG Vorbis, 44.1 kHz | — | item roulette tick. | P2 | delivered (synth) |
| hit | `/assets/audio/sfx_hit.ogg` | OGG Vorbis, 44.1 kHz | — | kart hit by item. | P1 | delivered (synth) |
| bump | `/assets/audio/sfx_bump.ogg` | OGG Vorbis, 44.1 kHz | — | kart-kart collision. | P2 | delivered (synth) |
| land | `/assets/audio/sfx_land.ogg` | OGG Vorbis, 44.1 kHz | — | landing thud. | P2 | delivered (synth) |
| splash | `/assets/audio/sfx_splash.ogg` | OGG Vorbis, 44.1 kHz | — | water splash. | P2 | delivered (synth) |
| mud_loop | `/assets/audio/sfx_mud_loop.ogg` | OGG Vorbis, 44.1 kHz | — | driving through mud loop. | P2 | delivered (synth) |
| sand_loop | `/assets/audio/sfx_sand_loop.ogg` | OGG Vorbis, 44.1 kHz | — | driving on sand loop. | P2 | delivered (synth) |
| gravel_loop | `/assets/audio/sfx_gravel_loop.ogg` | OGG Vorbis, 44.1 kHz | — | gravel loop. | P2 | delivered (synth) |
| asphalt_loop | `/assets/audio/sfx_asphalt_loop.ogg` | OGG Vorbis, 44.1 kHz | — | asphalt loop. | P2 | delivered (synth) |
| countdown_beep | `/assets/audio/sfx_countdown_beep.ogg` | OGG Vorbis, 44.1 kHz | — | countdown beep. | P2 | delivered (synth) |
| countdown_go | `/assets/audio/sfx_countdown_go.ogg` | OGG Vorbis, 44.1 kHz | — | countdown GO. | P2 | delivered (synth) |
| lap | `/assets/audio/sfx_lap.ogg` | OGG Vorbis, 44.1 kHz | — | lap completed. | P2 | delivered (synth) |
| win | `/assets/audio/sfx_win.ogg` | OGG Vorbis, 44.1 kHz | — | victory jingle. | P2 | delivered (synth) |
| ui_move | `/assets/audio/sfx_ui_move.ogg` | OGG Vorbis, 44.1 kHz | — | menu navigate. | P2 | delivered (synth) |
| ui_select | `/assets/audio/sfx_ui_select.ogg` | OGG Vorbis, 44.1 kHz | — | menu select. | P2 | delivered (synth) |
| ui_back | `/assets/audio/sfx_ui_back.ogg` | OGG Vorbis, 44.1 kHz | — | menu back. | P2 | delivered (synth) |
| crate_break | `/assets/audio/sfx_crate_break.ogg` | OGG Vorbis, 44.1 kHz | — | crate smash. | P2 | delivered (synth) |
| wash | `/assets/audio/sfx_wash.ogg` | OGG Vorbis, 44.1 kHz | — | water cannon wash. | P2 | delivered (synth) |

### Audio music

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm_base | `/assets/audio/music_farm_base.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'base' for farm track (all layers start in sync; lead/drums fade in at last lap). | P2 | delivered (ElevenLabs Music, 1 loop per track, layers = filtered versions) |
| farm_drums | `/assets/audio/music_farm_drums.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'drums' for farm track (all layers start in sync; lead/drums fade in at last lap). | P2 | delivered (ElevenLabs Music, 1 loop per track, layers = filtered versions) |
| farm_lead | `/assets/audio/music_farm_lead.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'lead' for farm track (all layers start in sync; lead/drums fade in at last lap). | P2 | delivered (ElevenLabs Music, 1 loop per track, layers = filtered versions) |
| volcano_base | `/assets/audio/music_volcano_base.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'base' for volcano track (all layers start in sync; lead/drums fade in at last lap). | P2 | delivered (ElevenLabs Music, 1 loop per track, layers = filtered versions) |
| volcano_drums | `/assets/audio/music_volcano_drums.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'drums' for volcano track (all layers start in sync; lead/drums fade in at last lap). | P2 | delivered (ElevenLabs Music, 1 loop per track, layers = filtered versions) |
| volcano_lead | `/assets/audio/music_volcano_lead.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'lead' for volcano track (all layers start in sync; lead/drums fade in at last lap). | P2 | delivered (ElevenLabs Music, 1 loop per track, layers = filtered versions) |


### Batch 2 additions (M2 look + farm track + branding)

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| tire_track_mud | `/assets/decals/decal_tire_track_mud.png` | PNG transparent, tileable along length | 256x1024 | Double tire track in wet mud, raised edges, comic-detailed | P1 | delivered |
| tire_track_sand | `/assets/decals/decal_tire_track_sand.png` | PNG transparent, tileable along length | 256x1024 | Soft, shallow tire track in sand | P1 | delivered |
| tire_track_snow | `/assets/decals/decal_tire_track_snow.png` | PNG transparent, tileable along length | 256x1024 | Compressed tire track in snow | P1 | delivered |
| hay_bale | `/assets/tracks/farm/prop_farm_hay_bale.glb` | GLB, <2k tris | — | Round hay bale ~1.5 m; plus `prop_farm_hay_bale_broken.glb` (pre-fractured) | P1 | delivered |
| fence | `/assets/tracks/farm/prop_farm_fence.glb` | GLB, <1.5k tris | — | Wooden fence segment, 3 m wide; plus `prop_farm_fence_broken.glb` | P1 | delivered |
| barrel | `/assets/tracks/farm/prop_farm_barrel.glb` | GLB, <1.5k tris | — | Barrel ~0.9 m; plus `prop_farm_barrel_broken.glb` | P1 | delivered |
| crate | `/assets/tracks/farm/prop_farm_crate.glb` | GLB, <1k tris | — | Wooden crate 1 m; plus `prop_farm_crate_broken.glb` | P1 | delivered |
| steam_capsule_main | `/assets/branding/steam_capsule_main_616x353.png` | PNG | 616x353 | Main capsule: logo + kart in mud action, comic style | P2 | delivered |
| steam_header | `/assets/branding/steam_header_460x215.png` | PNG | 460x215 | Header capsule | P2 | delivered |
| steam_small | `/assets/branding/steam_small_231x87.png` | PNG | 231x87 | Small capsule (logo readable) | P2 | delivered |
| steam_vertical | `/assets/branding/steam_vertical_374x448.png` | PNG | 374x448 | Vertical capsule | P2 | delivered |
| steam_library_capsule | `/assets/branding/steam_library_capsule_600x900.png` | PNG | 600x900 | Library capsule (portrait) | P2 | delivered |
| steam_library_hero | `/assets/branding/steam_library_hero_3840x1240.png` | PNG | 3840x1240 | Library hero, no logo text | P2 | delivered |
| steam_library_logo | `/assets/branding/steam_library_logo_1280x720.png` | PNG transparent | 1280x720 | Logo only, transparent | P2 | delivered |

### Batch 3 additions (M3 race, HUD, items + second track volcano)

Items (nitro, oil_slick, homing_rocket, shield, leader_hunter), HUD UI (item_slot, position_badge, lap_banner, minimap_frame, panel, button, button_focus, speed_bubble), VFX (impact_star, explosion, smoke_puff), onomatopoeia (boom, wham, pow, crash) and the volcano textures/skybox/props are already listed above (priorities raised where needed for M3). New entries:

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| checkpoint_gate | `/assets/tracks/common/prop_common_checkpoint_gate.glb` | GLB, <3k tris | — | Checkpoint arch over the track: two posts + top bar, inner opening 10 m wide x 5 m high, total ~12 m wide. Comic look, neutral light colors (code tints it per team/state), small flag on top. Origin on the ground, centered. Collision is handled in code. | P1 | delivered |
| start_gate | `/assets/tracks/common/prop_common_start_gate.glb` | GLB, <4k tris | — | Start/finish arch with checkered banner and 'START' lettering, opening 12 m wide x 5 m high. Origin on the ground, centered. | P1 | delivered |
| arrow_sign | `/assets/tracks/common/prop_common_arrow_sign.glb` | GLB, <1k tris | — | Big chevron direction sign on two posts, ~2 m wide, pointing right (code mirrors it for left). Bold yellow/black. | P1 | delivered |
| tire_stack | `/assets/tracks/common/prop_common_tire_stack.glb` | GLB, <1k tris | — | Stack of 3 tires ~0.9 m high as track border, plus `prop_common_tire_stack_broken.glb` (pre-fractured). | P1 | delivered |
| cone | `/assets/tracks/common/prop_common_cone.glb` | GLB, <500 tris | — | Traffic cone ~0.7 m, plus `prop_common_cone_broken.glb`. | P1 | delivered |
| boost_pad | `/assets/decals/decal_boost_pad.png` | PNG transparent | 512x1024 | Boost pad: row of glowing chevron arrows pointing up (= driving direction), emissive-friendly (bright cores). | P1 | delivered |
| start_line | `/assets/decals/decal_start_line.png` | PNG transparent, tileable horizontally | 2048x256 | Checkered start/finish line strip. | P1 | delivered |
| countdown_3 | `/assets/ui/ui_countdown_3.png` | PNG transparent | 512x512 | Comic number '3' with thick outline. | P1 | delivered |
| countdown_2 | `/assets/ui/ui_countdown_2.png` | PNG transparent | 512x512 | Comic number '2'. | P1 | delivered |
| countdown_1 | `/assets/ui/ui_countdown_1.png` | PNG transparent | 512x512 | Comic number '1'. | P1 | delivered |
| countdown_go | `/assets/ui/ui_countdown_go.png` | PNG transparent | 1024x512 | Comic 'GO!' burst. | P1 | delivered |
| wrong_way | `/assets/ui/ui_wrong_way.png` | PNG transparent | 1024x256 | Comic warning banner 'WRONG WAY!'. | P1 | delivered |
| finish_banner | `/assets/ui/ui_finish_banner.png` | PNG transparent | 1024x256 | Comic banner 'FINISH!'. | P1 | delivered |
| ember | `/assets/vfx/vfx_ember_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Glowing embers/sparks rising (volcano ambience). Frame grid: 8x4, 24 fps, loopable. | P2 | delivered |
| ember | `/assets/vfx/vfx_ember_sheet.json` | JSON | — | Meta file as for the other sheets. | P2 | delivered |
| volcano_lava | `/assets/tracks/volcano/volcano_lava.png` | PNG tiling | 2048x2048 | Seamless lava albedo, bright orange/yellow cracks on dark crust, emissive-friendly. Also `_normal` and `_orm`. | P1 | delivered |
| rock_spire | `/assets/tracks/volcano/prop_volcano_rock_spire.glb` | GLB, <3k tris | — | Tall jagged rock spire ~6 m, stylized, origin on the ground. | P1 | delivered |
| lava_rock | `/assets/tracks/volcano/prop_volcano_lava_rock.glb` | GLB, <1.5k tris | — | Dark rock with glowing cracks ~1.2 m. | P1 | delivered |
| obsidian | `/assets/tracks/volcano/prop_volcano_obsidian.glb` | GLB, <1.5k tris | — | Cluster of black glassy crystals ~1.5 m. | P2 | delivered |
| boulder | `/assets/tracks/volcano/prop_volcano_boulder.glb` | GLB, <1.5k tris | — | Round boulder ~2 m (falls onto the track); plus `prop_volcano_boulder_broken.glb` (pre-fractured). | P1 | delivered |
| bridge | `/assets/tracks/volcano/prop_volcano_bridge.glb` | GLB, <4k tris | — | Wooden plank bridge segment, 8 m long x 10 m wide, with rope rails, origin at the center of the deck surface. | P1 | delivered |

### Batch 4 additions (progression, kart builder, cosmetics)

All optional: missing files fall back to placeholders (colored boxes / silence).

- P2 Kart bodies: `assets/karts/buggy/` and `assets/karts/truck/` (same layout as `default`; Dune Buggy = light and agile, Mud Monster = heavy truck).
- P2 Tires and spoilers (visible on the kart): ids `tires_offroad|slick|drift|spiked`, `spoiler_wing|glider|turbo|rocket` (small GLB each, socketed at wheels / rear).
- P2 Stickers (decals 512x512 PNG with alpha): `sticker_checker|flame|star|skull`.
- P3 Horns (OGG, 0.5-1.5 s): `horn_default|cow|clown|trumpet`.
- P3 Victory poses (animations on every driver): `pose_default|fist|dance|flex`.
- P3 UI: icons for coins, XP star, level badge, lock (256x256 PNG).
### Batch 4b additions (new vehicles, items, ten new tracks)

Vehicles, items and characters are listed in their tables above. The tracks follow `docs/GAME_DESIGN.md` (surfaces and twists are binding). Per track: three ground textures (`ground_main`, `ground_secondary`, `ground_wet` = the state the twist switches to, e.g. wet, frozen, flooded; each with `_normal` and `_orm`), one skybox and a props set. Variants (`city_night`, `quarry_floodlight`, `village_fog`) reuse the base assets and need only their skyboxes.

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| glacier | `/assets/tracks/glacier/glacier_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the alpine glacier pass: snow, ice, grey gravel. Plus `_normal` and `_orm`. | P2 | delivered |
| glacier | `/assets/tracks/glacier/glacier_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the alpine glacier pass: snow, ice, grey gravel. Plus `_normal` and `_orm`. | P2 | delivered |
| glacier | `/assets/tracks/glacier/glacier_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: ice fully frozen and glossy (night state). Plus `_normal` and `_orm`. | P2 | delivered |
| glacier | `/assets/tracks/glacier/skybox_glacier.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the alpine glacier pass: snow, ice, grey gravel. | P2 | delivered |
| glacier | `/assets/tracks/glacier/prop_glacier_<name>.glb` | GLB, <5k tris each | — | Props: ice blocks, pine trees, wooden hut, snow poles, rock walls, ice bridge, mountain cable car pylon. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| canyon | `/assets/tracks/canyon/canyon_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the Moroccan desert canyon: sand, red rock, dust track. Plus `_normal` and `_orm`. | P2 | delivered |
| canyon | `/assets/tracks/canyon/canyon_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the Moroccan desert canyon: sand, red rock, dust track. Plus `_normal` and `_orm`. | P2 | delivered |
| canyon | `/assets/tracks/canyon/canyon_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: sand-blown track with drifting dune ripples. Plus `_normal` and `_orm`. | P2 | delivered |
| canyon | `/assets/tracks/canyon/skybox_canyon.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the Moroccan desert canyon: sand, red rock, dust track. | P2 | delivered |
| canyon | `/assets/tracks/canyon/prop_canyon_<name>.glb` | GLB, <5k tris each | — | Props: dunes, rock arches, palm trees, market stall, camels (static), tent, sandstorm banner posts. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| jungle | `/assets/tracks/jungle/jungle_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the Southeast-Asian jungle: clay, roots, wooden bridges, river fords. Plus `_normal` and `_orm`. | P2 | delivered |
| jungle | `/assets/tracks/jungle/jungle_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the Southeast-Asian jungle: clay, roots, wooden bridges, river fords. Plus `_normal` and `_orm`. | P2 | delivered |
| jungle | `/assets/tracks/jungle/jungle_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: flooded track with muddy water. Plus `_normal` and `_orm`. | P2 | delivered |
| jungle | `/assets/tracks/jungle/skybox_jungle.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the Southeast-Asian jungle: clay, roots, wooden bridges, river fords. | P2 | delivered |
| jungle | `/assets/tracks/jungle/prop_jungle_<name>.glb` | GLB, <5k tris each | — | Props: wooden bridge, stilt hut, bamboo, giant ferns, temple ruins, roots, rice terraces. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| coast | `/assets/tracks/coast/coast_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the Mediterranean coast road: asphalt, beach sand, cobblestones. Plus `_normal` and `_orm`. | P2 | delivered |
| coast | `/assets/tracks/coast/coast_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the Mediterranean coast road: asphalt, beach sand, cobblestones. Plus `_normal` and `_orm`. | P2 | delivered |
| coast | `/assets/tracks/coast/coast_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: wet beach (tide in). Plus `_normal` and `_orm`. | P2 | delivered |
| coast | `/assets/tracks/coast/skybox_coast.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the Mediterranean coast road: asphalt, beach sand, cobblestones. | P2 | delivered |
| coast | `/assets/tracks/coast/prop_coast_<name>.glb` | GLB, <5k tris each | — | Props: white houses, harbour wall, palm trees, parasols, sea railings, small boats, lighthouse. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| quarry | `/assets/tracks/quarry/quarry_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the quarry / open-pit mine: gravel, dust, ramps. Plus `_normal` and `_orm`. | P2 | delivered |
| quarry | `/assets/tracks/quarry/quarry_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the quarry / open-pit mine: gravel, dust, ramps. Plus `_normal` and `_orm`. | P2 | delivered |
| quarry | `/assets/tracks/quarry/quarry_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: blast-dusted track with fresh rubble. Plus `_normal` and `_orm`. | P2 | delivered |
| quarry | `/assets/tracks/quarry/skybox_quarry.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the quarry / open-pit mine: gravel, dust, ramps. | P2 | delivered |
| quarry | `/assets/tracks/quarry/prop_quarry_<name>.glb` | GLB, <5k tris each | — | Props: excavator, dump truck, rock walls, explosive crates, ramps, floodlight tower, conveyor belt. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| village | `/assets/tracks/village/village_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the alpine village in autumn: wet leaves, wet asphalt, cobblestone. Plus `_normal` and `_orm`. | P2 | delivered |
| village | `/assets/tracks/village/village_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the alpine village in autumn: wet leaves, wet asphalt, cobblestone. Plus `_normal` and `_orm`. | P2 | delivered |
| village | `/assets/tracks/village/village_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: thick wet leaf carpet. Plus `_normal` and `_orm`. | P2 | delivered |
| village | `/assets/tracks/village/skybox_village.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the alpine village in autumn: wet leaves, wet asphalt, cobblestone. | P2 | delivered |
| village | `/assets/tracks/village/prop_village_<name>.glb` | GLB, <5k tris each | — | Props: half-timbered houses, church, tractor, hay wagon, stacked firewood, autumn trees, fountain. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| harbor | `/assets/tracks/harbor/harbor_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the harbour city at night: asphalt, rails, quay. Plus `_normal` and `_orm`. | P2 | delivered |
| harbor | `/assets/tracks/harbor/harbor_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the harbour city at night: asphalt, rails, quay. Plus `_normal` and `_orm`. | P2 | delivered |
| harbor | `/assets/tracks/harbor/harbor_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: wet reflective quay after rain. Plus `_normal` and `_orm`. | P2 | delivered |
| harbor | `/assets/tracks/harbor/skybox_harbor.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the harbour city at night: asphalt, rails, quay. | P2 | delivered |
| harbor | `/assets/tracks/harbor/prop_harbor_<name>.glb` | GLB, <5k tris each | — | Props: container stacks, container crane, ferry, bollards, street lamps, warehouses, rail crossing. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| nordic | `/assets/tracks/nordic/nordic_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the Scandinavian winter forest: packed snow, ice. Plus `_normal` and `_orm`. | P2 | delivered |
| nordic | `/assets/tracks/nordic/nordic_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the Scandinavian winter forest: packed snow, ice. Plus `_normal` and `_orm`. | P2 | delivered |
| nordic | `/assets/tracks/nordic/nordic_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: deep snow drift state. Plus `_normal` and `_orm`. | P2 | delivered |
| nordic | `/assets/tracks/nordic/skybox_nordic.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the Scandinavian winter forest: packed snow, ice. | P2 | delivered |
| nordic | `/assets/tracks/nordic/prop_nordic_<name>.glb` | GLB, <5k tris each | — | Props: spruce trees, log cabin, moose (static), snow drifts, aurora sky, wooden signs, frozen lake edge. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| savanna | `/assets/tracks/savanna/savanna_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the savanna safari rally: red earth, dry riverbed, grass. Plus `_normal` and `_orm`. | P2 | delivered |
| savanna | `/assets/tracks/savanna/savanna_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the savanna safari rally: red earth, dry riverbed, grass. Plus `_normal` and `_orm`. | P2 | delivered |
| savanna | `/assets/tracks/savanna/savanna_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: rainy-season mud and standing water. Plus `_normal` and `_orm`. | P2 | delivered |
| savanna | `/assets/tracks/savanna/skybox_savanna.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the savanna safari rally: red earth, dry riverbed, grass. | P2 | delivered |
| savanna | `/assets/tracks/savanna/prop_savanna_<name>.glb` | GLB, <5k tris each | — | Props: acacia trees, termite mounds, safari jeep wreck, zebra/antelope herd (static), watering hole, rocks, grass tufts. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| city | `/assets/tracks/city/city_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: main surface of the city-centre circuit: asphalt, curbs, cobblestone. Plus `_normal` and `_orm`. | P2 | delivered |
| city | `/assets/tracks/city/city_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: secondary surface of the city-centre circuit: asphalt, curbs, cobblestone. Plus `_normal` and `_orm`. | P2 | delivered |
| city | `/assets/tracks/city/city_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style: wet asphalt. Plus `_normal` and `_orm`. | P2 | delivered |
| city | `/assets/tracks/city/skybox_city.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for the city-centre circuit: asphalt, curbs, cobblestone. | P2 | delivered |
| city | `/assets/tracks/city/prop_city_<name>.glb` | GLB, <5k tris each | — | Props: tram, tram stop, construction barriers, traffic lights, buildings, shop fronts, curbs with red/white stripes, crane. Destructible ones as separate GLB plus `*_broken` variant. | P2 | delivered |
| city_night | `/assets/tracks/city_night/skybox_city_night.png` | PNG equirectangular | 4096x2048 | Stylized comic sky: night sky over the city, street glow. | P2 | delivered |
| quarry_floodlight | `/assets/tracks/quarry_floodlight/skybox_quarry_floodlight.png` | PNG equirectangular | 4096x2048 | Stylized comic sky: night sky with floodlight haze over the mine. | P2 | delivered |
| village_fog | `/assets/tracks/village_fog/skybox_village_fog.png` | PNG equirectangular | 4096x2048 | Stylized comic sky: flat milky fog sky, mountains barely visible. | P2 | delivered |
| volcano | `/assets/tracks/volcano/volcano_ground_secondary.png` | — | — | Volcano canon: black sand, cooled lava fields, asphalt; fog and ash clouds (code), rockfall at fixed spots. Textures above stay valid; ground_secondary should read as black sand. | P1 | delivered |

<!-- ACH_ICONS_BEGIN (generated by tools/gen_achievement_docs.py) -->
### Steam achievement icons

256x256 PNG each, one **achieved** (full color, comic style, bold icon on a mud-brown rounded square) and one **unachieved** variant (`_off`, same motif, grey). Names/meaning: `docs/STEAM_ACHIEVEMENTS.md`.

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| ach_first_race | `/assets/steam/achievements/ach_first_race.png` + `ach_first_race_off.png` | PNG | 256x256 | Rolling Out: Finish your first race. | P2 | delivered |
| ach_races_10 | `/assets/steam/achievements/ach_races_10.png` + `ach_races_10_off.png` | PNG | 256x256 | Regular: Finish 10 races. | P2 | delivered |
| ach_races_50 | `/assets/steam/achievements/ach_races_50.png` + `ach_races_50_off.png` | PNG | 256x256 | Dirt Veteran: Finish 50 races. | P2 | delivered |
| ach_races_250 | `/assets/steam/achievements/ach_races_250.png` + `ach_races_250_off.png` | PNG | 256x256 | Rally Legend: Finish 250 races. | P2 | delivered |
| ach_first_win | `/assets/steam/achievements/ach_first_win.png` + `ach_first_win_off.png` | PNG | 256x256 | Winner!: Win your first race. | P2 | delivered |
| ach_wins_10 | `/assets/steam/achievements/ach_wins_10.png` + `ach_wins_10_off.png` | PNG | 256x256 | Habitual Winner: Win 10 races. | P2 | delivered |
| ach_wins_50 | `/assets/steam/achievements/ach_wins_50.png` + `ach_wins_50_off.png` | PNG | 256x256 | Unstoppable: Win 50 races. | P2 | delivered |
| ach_wins_100 | `/assets/steam/achievements/ach_wins_100.png` + `ach_wins_100_off.png` | PNG | 256x256 | Mud King: Win 100 races. | P2 | delivered |
| ach_podiums_25 | `/assets/steam/achievements/ach_podiums_25.png` + `ach_podiums_25_off.png` | PNG | 256x256 | Podium Regular: Reach the podium 25 times. | P2 | delivered |
| ach_last_place | `/assets/steam/achievements/ach_last_place.png` + `ach_last_place_off.png` | PNG | 256x256 | Scenic Route: Finish a race in last place. | P2 | delivered |
| ach_comeback | `/assets/steam/achievements/ach_comeback.png` + `ach_comeback_off.png` | PNG | 256x256 | Comeback Kid: Win a race after being in the bottom three. | P2 | delivered |
| ach_clean_win | `/assets/steam/achievements/ach_clean_win.png` + `ach_clean_win_off.png` | PNG | 256x256 | Spotless: Win a race without getting hit or respawning. | P2 | delivered |
| ach_gp_first | `/assets/steam/achievements/ach_gp_first.png` + `ach_gp_first_off.png` | PNG | 256x256 | Cup Rookie: Finish a Grand Prix. | P2 | delivered |
| ach_gp_gold | `/assets/steam/achievements/ach_gp_gold.png` + `ach_gp_gold_off.png` | PNG | 256x256 | Gold Cup: Win a cup. | P2 | delivered |
| ach_gp_all_gold | `/assets/steam/achievements/ach_gp_all_gold.png` + `ach_gp_all_gold_off.png` | PNG | 256x256 | Grand Slam: Win all four cups. | P2 | delivered |
| ach_tracks_won_5 | `/assets/steam/achievements/ach_tracks_won_5.png` + `ach_tracks_won_5_off.png` | PNG | 256x256 | Globetrotter: Win a race on 5 different tracks. | P2 | delivered |
| ach_tracks_won_12 | `/assets/steam/achievements/ach_tracks_won_12.png` + `ach_tracks_won_12_off.png` | PNG | 256x256 | Master of All Terrain: Win a race on 12 different tracks. | P2 | delivered |
| ach_tt_first | `/assets/steam/achievements/ach_tt_first.png` + `ach_tt_first_off.png` | PNG | 256x256 | Against the Clock: Finish a time trial. | P2 | delivered |
| ach_tt_record | `/assets/steam/achievements/ach_tt_record.png` + `ach_tt_record_off.png` | PNG | 256x256 | Record Breaker: Set a new time trial record. | P2 | delivered |
| ach_tt_records_10 | `/assets/steam/achievements/ach_tt_records_10.png` + `ach_tt_records_10_off.png` | PNG | 256x256 | Ghost Hunter: Set 10 time trial records. | P2 | delivered |
| ach_battle_first | `/assets/steam/achievements/ach_battle_first.png` + `ach_battle_first_off.png` | PNG | 256x256 | Battle Ready: Win a battle. | P2 | delivered |
| ach_battle_wins_10 | `/assets/steam/achievements/ach_battle_wins_10.png` + `ach_battle_wins_10_off.png` | PNG | 256x256 | Arena Champion: Win 10 battles. | P2 | delivered |
| ach_mirror_win | `/assets/steam/achievements/ach_mirror_win.png` + `ach_mirror_win_off.png` | PNG | 256x256 | Through the Looking Glass: Win a race in mirror mode. | P2 | delivered |
| ach_online_first | `/assets/steam/achievements/ach_online_first.png` + `ach_online_first_off.png` | PNG | 256x256 | Hello World: Finish an online race. | P2 | delivered |
| ach_online_wins_5 | `/assets/steam/achievements/ach_online_wins_5.png` + `ach_online_wins_5_off.png` | PNG | 256x256 | Online Ace: Win 5 online races. | P2 | delivered |
| ach_drifts_100 | `/assets/steam/achievements/ach_drifts_100.png` + `ach_drifts_100_off.png` | PNG | 256x256 | Sideways: Reach the highest drift level 100 times. | P2 | delivered |
| ach_drifts_500 | `/assets/steam/achievements/ach_drifts_500.png` + `ach_drifts_500_off.png` | PNG | 256x256 | Drift King: Reach the highest drift level 500 times. | P2 | delivered |
| ach_perfect_start | `/assets/steam/achievements/ach_perfect_start.png` + `ach_perfect_start_off.png` | PNG | 256x256 | Perfect Start: Nail a perfect start boost. | P2 | delivered |
| ach_perfect_starts_25 | `/assets/steam/achievements/ach_perfect_starts_25.png` + `ach_perfect_starts_25_off.png` | PNG | 256x256 | Hair Trigger: Nail 25 perfect start boosts. | P2 | delivered |
| ach_tricks_50 | `/assets/steam/achievements/ach_tricks_50.png` + `ach_tricks_50_off.png` | PNG | 256x256 | Stunt Driver: Perform 50 jump tricks. | P2 | delivered |
| ach_boosts_500 | `/assets/steam/achievements/ach_boosts_500.png` + `ach_boosts_500_off.png` | PNG | 256x256 | Turbo Addict: Trigger 500 boosts. | P2 | delivered |
| ach_items_all | `/assets/steam/achievements/ach_items_all.png` + `ach_items_all_off.png` | PNG | 256x256 | Toolbox Complete: Use every item type at least once. | P2 | delivered |
| ach_items_200 | `/assets/steam/achievements/ach_items_200.png` + `ach_items_200_off.png` | PNG | 256x256 | Item Fiend: Use 200 items. | P2 | delivered |
| ach_hits_100 | `/assets/steam/achievements/ach_hits_100.png` + `ach_hits_100_off.png` | PNG | 256x256 | Sandbag: Get hit by items 100 times. | P2 | delivered |
| ach_coins_5000 | `/assets/steam/achievements/ach_coins_5000.png` + `ach_coins_5000_off.png` | PNG | 256x256 | Coin Collector: Collect 5000 coins on the track. | P2 | delivered |
| ach_mud_100 | `/assets/steam/achievements/ach_mud_100.png` + `ach_mud_100_off.png` | PNG | 256x256 | Mud Lover: Drive into mud 100 times. | P2 | delivered |
| ach_level_10 | `/assets/steam/achievements/ach_level_10.png` + `ach_level_10_off.png` | PNG | 256x256 | Level 10: Reach player level 10. | P2 | delivered |
| ach_level_25 | `/assets/steam/achievements/ach_level_25.png` + `ach_level_25_off.png` | PNG | 256x256 | Level 25: Reach player level 25. | P2 | delivered |
| ach_level_50 | `/assets/steam/achievements/ach_level_50.png` + `ach_level_50_off.png` | PNG | 256x256 | Max Level: Reach player level 50. | P2 | delivered |
| ach_drivers_all | `/assets/steam/achievements/ach_drivers_all.png` + `ach_drivers_all_off.png` | PNG | 256x256 | Full Roster: Unlock all drivers. | P2 | delivered |
| ach_karts_all | `/assets/steam/achievements/ach_karts_all.png` + `ach_karts_all_off.png` | PNG | 256x256 | Full Garage: Unlock all karts. | P2 | delivered |
| ach_drivers_won_all | `/assets/steam/achievements/ach_drivers_won_all.png` + `ach_drivers_won_all_off.png` | PNG | 256x256 | Everyone Wins: Win a race with every driver. | P2 | delivered |
| ach_stuck | `/assets/steam/achievements/ach_stuck.png` + `ach_stuck_off.png` | PNG | 256x256 | Stuck in the Mud: Get your kart stuck. | P2 | delivered |
| ach_wrong_way | `/assets/steam/achievements/ach_wrong_way.png` + `ach_wrong_way_off.png` | PNG | 256x256 | Wrong Way, Go Back: Drive the wrong way. | P2 | delivered |
| ach_playtime_10h | `/assets/steam/achievements/ach_playtime_10h.png` + `ach_playtime_10h_off.png` | PNG | 256x256 | Dedicated: Play 10 hours in races. | P2 | delivered |
<!-- ACH_ICONS_END -->

### Batch 5 additions (props catalogue, extra VFX/UI, cosmetics)

Exact prop names per track are listed in `docs/` prompt batch 5 (project file `mudrush/chatgpt_asset_prompt_batch5_final.md`). Previously listed `prop_<track>_<name>.glb` rows stay valid. New entries:

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| ui_xp_star | `/assets/ui/ui_xp_star.png` | PNG transparent | 256x256 | XP star icon. | P2 | delivered |
| ui_level_badge | `/assets/ui/ui_level_badge.png` | PNG transparent | 256x256 | Level badge with free field for the number. | P2 | delivered |
| ui_check | `/assets/ui/ui_check.png` | PNG transparent | 128x128 | Check mark. | P3 | delivered |
| ui_arrow_left | `/assets/ui/ui_arrow_left.png` | PNG transparent | 128x128 | Selection arrow left. | P3 | delivered |
| ui_arrow_right | `/assets/ui/ui_arrow_right.png` | PNG transparent | 128x128 | Selection arrow right. | P3 | delivered |
| ui_stat_bar | `/assets/ui/ui_stat_bar.png` | PNG transparent | 512x64 | Stat bar frame for the garage menu, inside free. | P3 | delivered |
| ui_rarity_glow | `/assets/ui/ui_rarity_glow.png` | PNG transparent | 256x256 | Neutral white soft frame glow, tinted in code. | P3 | delivered |
| ui_cup_trophy | `/assets/ui/ui_cup_trophy.png` | PNG transparent | 512x512 | Neutral gold trophy. | P3 | delivered |
| ui_cup_icons | `/assets/ui/ui_cup_icon_<mud|ice|sand|night>.png` | PNG transparent | 256x256 | Cup symbols. | P3 | delivered |
| font_title | `/assets/ui/fonts/font_title.ttf` | TTF | — | OFL comic display font with umlauts; plus `LICENSE_font_title.txt`. | P2 | delivered |
| font_body | `/assets/ui/fonts/font_body.ttf` | TTF | — | OFL rounded body font with umlauts (optional `font_body_bold.ttf`); plus `LICENSE_font_body.txt`. | P2 | delivered |
| extra_vfx | `/assets/vfx/vfx_<sand_puff|leaf_swirl|rain_streak|snowflake>_sheet.png` + `.json` | PNG sprite sheet | 2048x1024 or 2048x2048 | Optional ambience sheets. | P3 | delivered |
| extra_ono | `/assets/vfx/onomatopoeia/ono_<splosh|crunch|whack|zap>.png` | PNG transparent | 1024 wide | Optional lettering. | P3 | delivered |
| extra_decals | `/assets/decals/decal_<leaf_litter|snow_patch|skid_mark_wet>.png` | PNG transparent | 512x512 | Optional decals. | P3 | delivered |
| part_tires | `/assets/parts/part_tires_<default|offroad|slick|drift|spiked>.glb` | GLB, max 2k tris | — | Single wheel, origin at wheel centre, axis +X, dia ~0.5 m. | P3 | delivered |
| part_spoilers | `/assets/parts/part_spoiler_<default|wing|glider|turbo|rocket>.glb` | GLB, max 2k tris | — | Origin at rear mount, width ~1.2 m, neutral colours. | P3 | delivered |
| stickers | `/assets/parts/sticker_<checker|flame|star|skull>.png` | PNG transparent | 512x512 | Kart side stickers; optional lightning, mud_drop, number_1, wrench. | P3 | delivered |
| paint_jobs | `/assets/karts/<id>/kart_<id>_albedo_paint_<sunset|forest|ice>.png` | PNG | 2048x2048 | Alternative albedo, same UV as main texture. Optional. | P3 | delivered |
| detail_common | `/assets/tracks/common/prop_common_detail_<name>_<a|b>.glb` | GLB, max 300 tris | — | Scatter detail props (bottle, bottle_plastic, can, paper_cup, litter_bag, stone_small, stone_flat, stone_cluster, pebbles, twig, grass_tuft, weed, wrench, hammer, jerrycan, rope_coil, plank, tire_single, bucket, bolt_nut, mud_clump, feather, bone, sock), 2-3 variants, shared atlas. | P2 | delivered |
| detail_track | `/assets/tracks/<id>/prop_<id>_detail_<name>_<a|b>.glb` | GLB, max 300 tris | — | Per-track scatter details (min 6 per track, ideas in prompt batch 5 part J) plus `prop_<id>_detail_filler_<name>_<a|b>.glb` (max 1k tris roadside fillers). Shared 1024 atlas per track. | P2 | delivered |
| win_poses | `/assets/characters/<id>/char_<id>.glb` | GLB animations | — | Extra animations `pose_fist`, `pose_dance`, `pose_flex` on all 8 drivers. | P3 | delivered |

## M2: how assets are consumed (so the artist knows what shows up where)

Everything below already renders with generated fallbacks; dropping the final file at the path is enough.

| Asset | Used by | Notes for the artist |
|---|---|---|
| `kart_default_albedo/normal/orm.png` | Cel shader (`src/shaders/cel.gdshader`) | Delivered. Shader adds 3 light bands, halftone and rim light itself, so keep textures un-shaded. |
| `dirt_mask_mud/sand/snow.png` | Dirt accumulation on karts | Delivered. White = dirt appears first, dirt grows from the bottom up. `dirt_mask_dust.png` (P3) is not used yet. |
| `decal_tire_track_mud/sand/snow.png` | `TireTracks` (ring buffer of 120 decals) | Fallback is a generated double stripe. Texture length axis = V, 1 m per decal. |
| `decal_mud_splat.png` | Screen mud splat (`ComicVfx`) | Fallback is a generated blob cluster. Shown full-screen at ~60 % opacity, so keep the centre fairly empty and put the mass at the edges. |
| `vfx_mud_splash_sheet.png` + `.json` | Spray particles at the rear wheels | Used for all surfaces, tinted per surface. Separate `dust_puff`, `snow_puff`, `water_splash` sheets are requested but not yet picked per surface. |
| `vfx_drift_spark_sheet.png`, `vfx_boost_flame_sheet.png` | Drift sparks (tinted blue/orange/purple) and boost flame | Fallback is a soft circle. Sprite sheets are not animated in code yet (only the spray reads the JSON). |
| `vfx/onomatopoeia/ono_<word>.png` | `ComicVfx` popups | Words used now: bam, whoosh, splash, splat (also wham, boom, pow ready). Fallback is outlined text. |
| `vfx_speedline_sheet.png`, `vfx_impact_star_sheet.png` | Not used | Speedlines are a shader; impact flash is a white screen flash. Sheets can be skipped (P1 to P3). |

## Changelog

- M0: initial list created.
- M1: P0 batch delivered; batch 2 (tire tracks, farm props, Steam branding) added.
- M2: look implemented in code (see "M2: how assets are consumed" below); no new asset rows needed.
- M2: batch 2 delivered and statuses updated; batch 3 (race gates, HUD, items, impact VFX, volcano) added.
- M3: race, items and HUD implemented with generated fallbacks. Where batch 3 files will be picked up automatically (same names as listed above): `item_<id>_icon.png` (HUD slot), `item_<id>.glb` (projectile/placed object, ids: mud_bomb, oil_slick, homing_rocket; nitro and shield have no world model yet), `ui_*` for the HUD (the HUD still draws its own panels and does not read the `ui_*` files yet; wiring them is a small M3.1 task once delivered). New requests from M3: none. Not yet consumed: checkpoint arches, impact VFX sheets, volcano track.


### Batch 4 additions (audio logic)

Audio is loaded by manifest name; until a file exists a generated placeholder tone plays. Drop the real OGG into `/assets/audio/` and it replaces the placeholder with no code change.

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| final_lap | `/assets/audio/sfx_final_lap.ogg` | OGG Vorbis, 44.1 kHz | — | Final-lap fanfare sting, ~1 s, urgent. | P2 | delivered (synth) |
| item_use | `/assets/audio/sfx_item_use.ogg` | OGG Vorbis, 44.1 kHz | — | Generic item use whoosh/launch, short. | P2 | delivered (synth) |
| coin | `/assets/audio/sfx_coin.ogg` | OGG Vorbis, 44.1 kHz | — | Coin pickup ping, very short. | P2 | delivered (synth) |
| voice_hit | `/assets/audio/voice_<driver>_hit_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Per driver (default, bella, kodiak): comic yelp when hit. 3 variants. | P2 | delivered (ElevenLabs, EN) |
| voice_overtake | `/assets/audio/voice_<driver>_overtake_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Triumphant shout after passing someone. | P2 | delivered (ElevenLabs, EN) |
| voice_overtaken | `/assets/audio/voice_<driver>_overtaken_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Annoyed grunt when passed. | P3 | delivered (ElevenLabs, EN) |
| voice_win | `/assets/audio/voice_<driver>_win_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Victory cheer (top 3 finish). | P2 | delivered (ElevenLabs, EN) |
| voice_lose | `/assets/audio/voice_<driver>_lose_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Disappointed groan (finish below 3rd). | P3 | delivered (ElevenLabs, EN) |
| voice_boost | `/assets/audio/voice_<driver>_boost_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Excited "Woohoo" on a boost. | P3 | delivered (ElevenLabs, EN) |
| voice_item | `/assets/audio/voice_<driver>_item_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Short gleeful line on getting an item. | P3 | delivered (ElevenLabs, EN) |
| voice_final_lap | `/assets/audio/voice_<driver>_final_lap_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | "Last lap!" shout. | P3 | delivered (ElevenLabs, EN) |

Notes: the existing engine, surface, drift, item, countdown, UI and `music_<track>_<base|drums|lead>` entries above are now wired up. All music stems of one track must have identical length and BPM (they start in sync and loop together).

### Farm track additions (weather twist)

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| barn | `/assets/tracks/farm/prop_farm_barn.glb` | GLB, <6k tris | ~16x9x22 m | Red barn, static, origin at ground center. Placeholder box until delivered. | P1 | delivered |
| silo | `/assets/tracks/farm/prop_farm_silo.glb` | GLB, <3k tris | ~5x14x5 m | Metal silo, static. | P1 | delivered |
| tractor | `/assets/tracks/farm/prop_farm_tractor.glb` | GLB, <5k tris | ~2.4x2.6x4 m | Parked tractor, static decoration. | P2 | delivered |
| puddle decal | `/assets/decals/decal_puddle.png` | PNG alpha | 512x512 | Muddy puddle with reflection highlight, shown when it rains. | P2 | requested |
| rain loop | `/assets/audio/sfx_rain_loop.ogg` | OGG, loopable | — | Rain on gravel, layered by intensity (light/storm). | P2 | delivered (synth) |
| thunder | `/assets/audio/sfx_thunder.ogg` | OGG | — | Distant thunder, storm laps. | P2 | delivered (synth) |
| prop break | `/assets/audio/sfx_prop_break.ogg` | OGG | — | Wood crack and straw thud for broken props (event `prop_break`). | P2 | delivered (synth) |
- Design canon: drivers have no abilities; five new vehicles (quad, buggy, bike, truck, coupe) replace the old buggy/truck/rocket requests; 22-item list with rarities (mini_tornado dropped, 13 new items); 12 tracks and 4 cups. Batch 4 above lists the new track assets. See `docs/GAME_DESIGN.md`.

### M5 tracks (batch 3/4 not delivered, graybox in use)

Missing per track (code falls back to flat colours and primitive boxes/cylinders). Path scheme `/assets/tracks/{id}/`: ground, road and secondary textures (PBR, ORM), skybox, 6-10 props, and the twist objects below.

| Track id | Twist objects needed (GLB) |
|---|---|
| volcano | falling rock, ash cloud sprite, lava glow decal |
| glacier | ice patch decal, ice crystal props, night sky |
| canyon | dune mesh, sandstorm sprite sheet, rock arches |
| jungle | river ford water mesh, wooden bridge, shortcut gate (flood water) |
| coast | tide water plane, beach shortcut props, harbour houses |
| quarry | rock pile (3 variants), excavator, dump truck, floodlight tower |
| village | leaf decal, tractor, hay wagon, half-timbered houses |
| harbor | container (3 colours), crane arm, ferry, street lamp |
| nordic | aurora sky, moose, snow drift mesh, pine trees |
| savanna | animal herd (zebra/antelope), acacia tree, dry/rainy ground variants |
| city | roadworks barrier, tram, buildings, street lamp |

## Batch 5 delivery index

Each path is relative to the repository root. The 2-second driver pose clips return to the starting pose. The existing win clip supplies the default victory pose. The UI uses Bangers and Fredoka (Regular and Bold). The achievement and menu illustrations incorporate Noto Color Emoji glyphs.

### C · Driver victory poses

| Path | Status |
|---|---|
| `/assets/characters/bella/char_bella.glb` | delivered |
| `/assets/characters/bolt_9000/char_bolt_9000.glb` | delivered |
| `/assets/characters/captain_kiesel/char_captain_kiesel.glb` | delivered |
| `/assets/characters/kodiak/char_kodiak.glb` | delivered |
| `/assets/characters/mia_matschbaum/char_mia_matschbaum.glb` | delivered |
| `/assets/characters/opa_hubert/char_opa_hubert.glb` | delivered |
| `/assets/characters/rusty/char_rusty.glb` | delivered |
| `/assets/characters/schnitzel_sue/char_schnitzel_sue.glb` | delivered |

Godot uses the following per-driver import settings for continuous playback of all three named pose clips.

| Import settings | Status |
|---|---|
| `/assets/characters/bella/char_bella.glb.import` | delivered |
| `/assets/characters/bolt_9000/char_bolt_9000.glb.import` | delivered |
| `/assets/characters/captain_kiesel/char_captain_kiesel.glb.import` | delivered |
| `/assets/characters/kodiak/char_kodiak.glb.import` | delivered |
| `/assets/characters/mia_matschbaum/char_mia_matschbaum.glb.import` | delivered |
| `/assets/characters/opa_hubert/char_opa_hubert.glb.import` | delivered |
| `/assets/characters/rusty/char_rusty.glb.import` | delivered |
| `/assets/characters/schnitzel_sue/char_schnitzel_sue.glb.import` | delivered |

### D · Track props

| Path | Status |
|---|---|
| `/assets/tracks/canyon/prop_canyon_camel.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_clay_pot.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_clay_pot_broken.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_dune.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_market_stall.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_market_stall_broken.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_palm.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_rock_arch.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_rock_pillar.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_sand_pole.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_sand_pole_broken.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_tent.glb` | delivered |
| `/assets/tracks/city/prop_city_barrier_roadwork.glb` | delivered |
| `/assets/tracks/city/prop_city_barrier_roadwork_broken.glb` | delivered |
| `/assets/tracks/city/prop_city_bench_trash.glb` | delivered |
| `/assets/tracks/city/prop_city_bench_trash_broken.glb` | delivered |
| `/assets/tracks/city/prop_city_building_a.glb` | delivered |
| `/assets/tracks/city/prop_city_building_b.glb` | delivered |
| `/assets/tracks/city/prop_city_building_c.glb` | delivered |
| `/assets/tracks/city/prop_city_bus_stop_sign.glb` | delivered |
| `/assets/tracks/city/prop_city_construction_crane.glb` | delivered |
| `/assets/tracks/city/prop_city_curb_stripe.glb` | delivered |
| `/assets/tracks/city/prop_city_kiosk.glb` | delivered |
| `/assets/tracks/city/prop_city_kiosk_broken.glb` | delivered |
| `/assets/tracks/city/prop_city_traffic_light.glb` | delivered |
| `/assets/tracks/city/prop_city_tram.glb` | delivered |
| `/assets/tracks/city/prop_city_tram_stop.glb` | delivered |
| `/assets/tracks/coast/prop_coast_boat.glb` | delivered |
| `/assets/tracks/coast/prop_coast_bollard_rope.glb` | delivered |
| `/assets/tracks/coast/prop_coast_cypress.glb` | delivered |
| `/assets/tracks/coast/prop_coast_harbor_wall.glb` | delivered |
| `/assets/tracks/coast/prop_coast_house_white.glb` | delivered |
| `/assets/tracks/coast/prop_coast_house_white_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_ice_cream_cart.glb` | delivered |
| `/assets/tracks/coast/prop_coast_ice_cream_cart_broken.glb` | delivered |
| `/assets/tracks/coast/prop_coast_lighthouse.glb` | delivered |
| `/assets/tracks/coast/prop_coast_palm.glb` | delivered |
| `/assets/tracks/coast/prop_coast_parasol.glb` | delivered |
| `/assets/tracks/coast/prop_coast_parasol_broken.glb` | delivered |
| `/assets/tracks/coast/prop_coast_railing.glb` | delivered |
| `/assets/tracks/coast/prop_coast_railing_broken.glb` | delivered |
| `/assets/tracks/farm/prop_farm_barn.glb` | delivered |
| `/assets/tracks/farm/prop_farm_chicken_coop.glb` | delivered |
| `/assets/tracks/farm/prop_farm_gate.glb` | delivered |
| `/assets/tracks/farm/prop_farm_gate_broken.glb` | delivered |
| `/assets/tracks/farm/prop_farm_hay_wagon.glb` | delivered |
| `/assets/tracks/farm/prop_farm_hay_wagon_broken.glb` | delivered |
| `/assets/tracks/farm/prop_farm_haystack_pile.glb` | delivered |
| `/assets/tracks/farm/prop_farm_mailbox.glb` | delivered |
| `/assets/tracks/farm/prop_farm_mailbox_broken.glb` | delivered |
| `/assets/tracks/farm/prop_farm_puddle.glb` | delivered |
| `/assets/tracks/farm/prop_farm_puddle_large.glb` | delivered |
| `/assets/tracks/farm/prop_farm_rock_small.glb` | delivered |
| `/assets/tracks/farm/prop_farm_scarecrow.glb` | delivered |
| `/assets/tracks/farm/prop_farm_scarecrow_broken.glb` | delivered |
| `/assets/tracks/farm/prop_farm_silo.glb` | delivered |
| `/assets/tracks/farm/prop_farm_tractor.glb` | delivered |
| `/assets/tracks/farm/prop_farm_tree_birch.glb` | delivered |
| `/assets/tracks/farm/prop_farm_tree_oak.glb` | delivered |
| `/assets/tracks/farm/prop_farm_trough.glb` | delivered |
| `/assets/tracks/farm/prop_farm_trough_broken.glb` | delivered |
| `/assets/tracks/farm/prop_farm_windmill.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_cable_pylon.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_hut.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_ice_block.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_ice_block_broken.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_ice_bridge.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_ice_spikes.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_pine_snow.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_rock_wall.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_snow_pole.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_snow_pole_broken.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_snowman.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_snowman_broken.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_bollard.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_container_crane.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_container_single.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_container_single_broken.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_container_stack.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_crane_hook_loose.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_ferry.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_forklift.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_forklift_broken.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_pallet_stack.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_pallet_stack_broken.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_rail_crossing.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_rail_crossing_broken.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_street_lamp.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_warehouse.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_bamboo.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_bamboo_broken.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_bridge.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_fern.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_ford_stones.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_idol_statue.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_idol_statue_broken.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_rice_terrace.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_root_arch.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_stilt_hut.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_temple_ruin.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_tree_banyan.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_birch_bare.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_frozen_lake_edge.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_ice_fishing_hole.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_log_cabin.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_moose.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_sauna_hut.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_sign_wood.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_sign_wood_broken.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_snow_drift.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_snow_drift_large.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_spruce.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_spruce_small.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_barrier_jersey.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_barrier_jersey_broken.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_conveyor.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_crusher.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_dump_truck.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_excavator.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_explosive_crate.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_explosive_crate_broken.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_floodlight_tower.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_gravel_pile.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_ramp.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_rock_wall.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_rock_wall_blasted.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_acacia.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_antelope.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_baobab.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_elephant.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_grass_tuft.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_grass_tuft_broken.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_jeep_wreck.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_jeep_wreck_broken.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_rock_kopje.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_safari_sign.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_safari_sign_broken.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_termite_mound.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_waterhole.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_zebra.glb` | delivered |
| `/assets/tracks/village/prop_village_church.glb` | delivered |
| `/assets/tracks/village/prop_village_firewood_stack.glb` | delivered |
| `/assets/tracks/village/prop_village_firewood_stack_broken.glb` | delivered |
| `/assets/tracks/village/prop_village_fountain.glb` | delivered |
| `/assets/tracks/village/prop_village_hay_wagon.glb` | delivered |
| `/assets/tracks/village/prop_village_house_timber.glb` | delivered |
| `/assets/tracks/village/prop_village_house_timber_b.glb` | delivered |
| `/assets/tracks/village/prop_village_lamp_post.glb` | delivered |
| `/assets/tracks/village/prop_village_leaf_pile.glb` | delivered |
| `/assets/tracks/village/prop_village_leaf_pile_broken.glb` | delivered |
| `/assets/tracks/village/prop_village_market_stall.glb` | delivered |
| `/assets/tracks/village/prop_village_market_stall_broken.glb` | delivered |
| `/assets/tracks/village/prop_village_tractor.glb` | delivered |
| `/assets/tracks/village/prop_village_tree_autumn.glb` | delivered |
| `/assets/tracks/village/prop_village_tree_autumn_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_ash_mound.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_dead_tree.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_lava_stream.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_rock_arch.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_steam_vent.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_warning_sign.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_warning_sign_broken.glb` | delivered |

### E · Effects, lettering and decals

| Path | Status |
|---|---|
| `/assets/decals/decal_leaf_litter.png` | delivered |
| `/assets/decals/decal_mud_puddle.png` | delivered |
| `/assets/decals/decal_oil_stain.png` | delivered |
| `/assets/decals/decal_scorch.png` | delivered |
| `/assets/decals/decal_skid_mark.png` | delivered |
| `/assets/decals/decal_skid_mark_wet.png` | delivered |
| `/assets/decals/decal_snow_patch.png` | delivered |
| `/assets/dirt/dirt_mask_dust.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_crunch.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_splosh.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_vroom.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_whack.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_yeah.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_zap.png` | delivered |
| `/assets/vfx/onomatopoeia/ono_zoom.png` | delivered |
| `/assets/vfx/vfx_leaf_swirl_sheet.json` | delivered |
| `/assets/vfx/vfx_leaf_swirl_sheet.png` | delivered |
| `/assets/vfx/vfx_rain_streak_sheet.json` | delivered |
| `/assets/vfx/vfx_rain_streak_sheet.png` | delivered |
| `/assets/vfx/vfx_sand_puff_sheet.json` | delivered |
| `/assets/vfx/vfx_sand_puff_sheet.png` | delivered |
| `/assets/vfx/vfx_snow_puff_sheet.json` | delivered |
| `/assets/vfx/vfx_snow_puff_sheet.png` | delivered |
| `/assets/vfx/vfx_snowflake_sheet.json` | delivered |
| `/assets/vfx/vfx_snowflake_sheet.png` | delivered |
| `/assets/vfx/vfx_water_splash_sheet.json` | delivered |
| `/assets/vfx/vfx_water_splash_sheet.png` | delivered |

### F · Menu UI and typefaces

| Path | Status |
|---|---|
| `/assets/ui/fonts/LICENSE_font_body.txt` | delivered |
| `/assets/ui/fonts/LICENSE_font_title.txt` | delivered |
| `/assets/ui/fonts/font_body.ttf` | delivered |
| `/assets/ui/fonts/font_body_bold.ttf` | delivered |
| `/assets/ui/fonts/font_title.ttf` | delivered |
| `/assets/ui/ui_arrow_left.png` | delivered |
| `/assets/ui/ui_arrow_right.png` | delivered |
| `/assets/ui/ui_check.png` | delivered |
| `/assets/ui/ui_coin.png` | delivered |
| `/assets/ui/ui_cup_icon_ice.png` | delivered |
| `/assets/ui/ui_cup_icon_mud.png` | delivered |
| `/assets/ui/ui_cup_icon_night.png` | delivered |
| `/assets/ui/ui_cup_icon_sand.png` | delivered |
| `/assets/ui/ui_cup_trophy.png` | delivered |
| `/assets/ui/ui_level_badge.png` | delivered |
| `/assets/ui/ui_lock.png` | delivered |
| `/assets/ui/ui_menu_bg.png` | delivered |
| `/assets/ui/ui_rarity_glow.png` | delivered |
| `/assets/ui/ui_slider_knob.png` | delivered |
| `/assets/ui/ui_stat_bar.png` | delivered |
| `/assets/ui/ui_xp_star.png` | delivered |

### G · Garage cosmetics

| Path | Status |
|---|---|
| `/assets/karts/bike/kart_bike_albedo_paint_forest.png` | delivered |
| `/assets/karts/bike/kart_bike_albedo_paint_ice.png` | delivered |
| `/assets/karts/bike/kart_bike_albedo_paint_sunset.png` | delivered |
| `/assets/karts/buggy/kart_buggy_albedo_paint_forest.png` | delivered |
| `/assets/karts/buggy/kart_buggy_albedo_paint_ice.png` | delivered |
| `/assets/karts/buggy/kart_buggy_albedo_paint_sunset.png` | delivered |
| `/assets/karts/coupe/kart_coupe_albedo_paint_forest.png` | delivered |
| `/assets/karts/coupe/kart_coupe_albedo_paint_ice.png` | delivered |
| `/assets/karts/coupe/kart_coupe_albedo_paint_sunset.png` | delivered |
| `/assets/karts/default/kart_default_albedo_paint_forest.png` | delivered |
| `/assets/karts/default/kart_default_albedo_paint_ice.png` | delivered |
| `/assets/karts/default/kart_default_albedo_paint_sunset.png` | delivered |
| `/assets/karts/quad/kart_quad_albedo_paint_forest.png` | delivered |
| `/assets/karts/quad/kart_quad_albedo_paint_ice.png` | delivered |
| `/assets/karts/quad/kart_quad_albedo_paint_sunset.png` | delivered |
| `/assets/karts/truck/kart_truck_albedo_paint_forest.png` | delivered |
| `/assets/karts/truck/kart_truck_albedo_paint_ice.png` | delivered |
| `/assets/karts/truck/kart_truck_albedo_paint_sunset.png` | delivered |
| `/assets/parts/part_spoiler_default.glb` | delivered |
| `/assets/parts/part_spoiler_glider.glb` | delivered |
| `/assets/parts/part_spoiler_rocket.glb` | delivered |
| `/assets/parts/part_spoiler_turbo.glb` | delivered |
| `/assets/parts/part_spoiler_wing.glb` | delivered |
| `/assets/parts/part_tires_default.glb` | delivered |
| `/assets/parts/part_tires_drift.glb` | delivered |
| `/assets/parts/part_tires_offroad.glb` | delivered |
| `/assets/parts/part_tires_slick.glb` | delivered |
| `/assets/parts/part_tires_spiked.glb` | delivered |
| `/assets/parts/sticker_checker.png` | delivered |
| `/assets/parts/sticker_flame.png` | delivered |
| `/assets/parts/sticker_lightning.png` | delivered |
| `/assets/parts/sticker_mud_drop.png` | delivered |
| `/assets/parts/sticker_number_1.png` | delivered |
| `/assets/parts/sticker_skull.png` | delivered |
| `/assets/parts/sticker_star.png` | delivered |
| `/assets/parts/sticker_wrench.png` | delivered |

### I · Steam achievements

| Path | Status |
|---|---|
| `/assets/steam/achievements/ach_battle_first.png` | delivered |
| `/assets/steam/achievements/ach_battle_first_off.png` | delivered |
| `/assets/steam/achievements/ach_battle_wins_10.png` | delivered |
| `/assets/steam/achievements/ach_battle_wins_10_off.png` | delivered |
| `/assets/steam/achievements/ach_boosts_500.png` | delivered |
| `/assets/steam/achievements/ach_boosts_500_off.png` | delivered |
| `/assets/steam/achievements/ach_clean_win.png` | delivered |
| `/assets/steam/achievements/ach_clean_win_off.png` | delivered |
| `/assets/steam/achievements/ach_coins_5000.png` | delivered |
| `/assets/steam/achievements/ach_coins_5000_off.png` | delivered |
| `/assets/steam/achievements/ach_comeback.png` | delivered |
| `/assets/steam/achievements/ach_comeback_off.png` | delivered |
| `/assets/steam/achievements/ach_drifts_100.png` | delivered |
| `/assets/steam/achievements/ach_drifts_100_off.png` | delivered |
| `/assets/steam/achievements/ach_drifts_500.png` | delivered |
| `/assets/steam/achievements/ach_drifts_500_off.png` | delivered |
| `/assets/steam/achievements/ach_drivers_all.png` | delivered |
| `/assets/steam/achievements/ach_drivers_all_off.png` | delivered |
| `/assets/steam/achievements/ach_drivers_won_all.png` | delivered |
| `/assets/steam/achievements/ach_drivers_won_all_off.png` | delivered |
| `/assets/steam/achievements/ach_first_race.png` | delivered |
| `/assets/steam/achievements/ach_first_race_off.png` | delivered |
| `/assets/steam/achievements/ach_first_win.png` | delivered |
| `/assets/steam/achievements/ach_first_win_off.png` | delivered |
| `/assets/steam/achievements/ach_gp_all_gold.png` | delivered |
| `/assets/steam/achievements/ach_gp_all_gold_off.png` | delivered |
| `/assets/steam/achievements/ach_gp_first.png` | delivered |
| `/assets/steam/achievements/ach_gp_first_off.png` | delivered |
| `/assets/steam/achievements/ach_gp_gold.png` | delivered |
| `/assets/steam/achievements/ach_gp_gold_off.png` | delivered |
| `/assets/steam/achievements/ach_hits_100.png` | delivered |
| `/assets/steam/achievements/ach_hits_100_off.png` | delivered |
| `/assets/steam/achievements/ach_items_200.png` | delivered |
| `/assets/steam/achievements/ach_items_200_off.png` | delivered |
| `/assets/steam/achievements/ach_items_all.png` | delivered |
| `/assets/steam/achievements/ach_items_all_off.png` | delivered |
| `/assets/steam/achievements/ach_karts_all.png` | delivered |
| `/assets/steam/achievements/ach_karts_all_off.png` | delivered |
| `/assets/steam/achievements/ach_last_place.png` | delivered |
| `/assets/steam/achievements/ach_last_place_off.png` | delivered |
| `/assets/steam/achievements/ach_level_10.png` | delivered |
| `/assets/steam/achievements/ach_level_10_off.png` | delivered |
| `/assets/steam/achievements/ach_level_25.png` | delivered |
| `/assets/steam/achievements/ach_level_25_off.png` | delivered |
| `/assets/steam/achievements/ach_level_50.png` | delivered |
| `/assets/steam/achievements/ach_level_50_off.png` | delivered |
| `/assets/steam/achievements/ach_mirror_win.png` | delivered |
| `/assets/steam/achievements/ach_mirror_win_off.png` | delivered |
| `/assets/steam/achievements/ach_mud_100.png` | delivered |
| `/assets/steam/achievements/ach_mud_100_off.png` | delivered |
| `/assets/steam/achievements/ach_online_first.png` | delivered |
| `/assets/steam/achievements/ach_online_first_off.png` | delivered |
| `/assets/steam/achievements/ach_online_wins_5.png` | delivered |
| `/assets/steam/achievements/ach_online_wins_5_off.png` | delivered |
| `/assets/steam/achievements/ach_perfect_start.png` | delivered |
| `/assets/steam/achievements/ach_perfect_start_off.png` | delivered |
| `/assets/steam/achievements/ach_perfect_starts_25.png` | delivered |
| `/assets/steam/achievements/ach_perfect_starts_25_off.png` | delivered |
| `/assets/steam/achievements/ach_playtime_10h.png` | delivered |
| `/assets/steam/achievements/ach_playtime_10h_off.png` | delivered |
| `/assets/steam/achievements/ach_podiums_25.png` | delivered |
| `/assets/steam/achievements/ach_podiums_25_off.png` | delivered |
| `/assets/steam/achievements/ach_races_10.png` | delivered |
| `/assets/steam/achievements/ach_races_10_off.png` | delivered |
| `/assets/steam/achievements/ach_races_250.png` | delivered |
| `/assets/steam/achievements/ach_races_250_off.png` | delivered |
| `/assets/steam/achievements/ach_races_50.png` | delivered |
| `/assets/steam/achievements/ach_races_50_off.png` | delivered |
| `/assets/steam/achievements/ach_stuck.png` | delivered |
| `/assets/steam/achievements/ach_stuck_off.png` | delivered |
| `/assets/steam/achievements/ach_tracks_won_12.png` | delivered |
| `/assets/steam/achievements/ach_tracks_won_12_off.png` | delivered |
| `/assets/steam/achievements/ach_tracks_won_5.png` | delivered |
| `/assets/steam/achievements/ach_tracks_won_5_off.png` | delivered |
| `/assets/steam/achievements/ach_tricks_50.png` | delivered |
| `/assets/steam/achievements/ach_tricks_50_off.png` | delivered |
| `/assets/steam/achievements/ach_tt_first.png` | delivered |
| `/assets/steam/achievements/ach_tt_first_off.png` | delivered |
| `/assets/steam/achievements/ach_tt_record.png` | delivered |
| `/assets/steam/achievements/ach_tt_record_off.png` | delivered |
| `/assets/steam/achievements/ach_tt_records_10.png` | delivered |
| `/assets/steam/achievements/ach_tt_records_10_off.png` | delivered |
| `/assets/steam/achievements/ach_wins_10.png` | delivered |
| `/assets/steam/achievements/ach_wins_100.png` | delivered |
| `/assets/steam/achievements/ach_wins_100_off.png` | delivered |
| `/assets/steam/achievements/ach_wins_10_off.png` | delivered |
| `/assets/steam/achievements/ach_wins_50.png` | delivered |
| `/assets/steam/achievements/ach_wins_50_off.png` | delivered |
| `/assets/steam/achievements/ach_wrong_way.png` | delivered |
| `/assets/steam/achievements/ach_wrong_way_off.png` | delivered |

### J · Shared atlases and trackside details

| Path | Status |
|---|---|
| `/assets/tracks/canyon/canyon_detail_atlas.png` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_baby_cactus_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_baby_cactus_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_cattle_skull_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_cattle_skull_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_desert_plant_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_desert_plant_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_pot_shards_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_pot_shards_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_sandbag_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_sandbag_b.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_waterskin_a.glb` | delivered |
| `/assets/tracks/canyon/prop_canyon_detail_waterskin_b.glb` | delivered |
| `/assets/tracks/city/city_detail_atlas.png` | delivered |
| `/assets/tracks/city/prop_city_detail_deposit_bottle_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_deposit_bottle_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_manhole_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_manhole_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_newspaper_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_newspaper_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_pizza_box_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_pizza_box_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_traffic_cone_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_traffic_cone_b.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_work_lamp_a.glb` | delivered |
| `/assets/tracks/city/prop_city_detail_work_lamp_b.glb` | delivered |
| `/assets/tracks/coast/coast_detail_atlas.png` | delivered |
| `/assets/tracks/coast/prop_coast_detail_beach_ball_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_beach_ball_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_lifering_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_lifering_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_net_scrap_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_net_scrap_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_sandal_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_sandal_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_scallop_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_scallop_b.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_starfish_a.glb` | delivered |
| `/assets/tracks/coast/prop_coast_detail_starfish_b.glb` | delivered |
| `/assets/tracks/common/common_detail_atlas.png` | delivered |
| `/assets/tracks/common/prop_common_detail_bolt_nut_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bolt_nut_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bone_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bone_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bottle_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bottle_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bottle_plastic_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bottle_plastic_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bucket_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_bucket_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_can_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_can_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_feather_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_feather_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_grass_tuft_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_grass_tuft_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_hammer_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_hammer_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_jerrycan_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_jerrycan_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_litter_bag_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_litter_bag_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_mud_clump_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_mud_clump_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_paper_cup_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_paper_cup_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_pebbles_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_pebbles_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_plank_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_plank_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_rope_coil_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_rope_coil_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_sock_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_sock_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_stone_cluster_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_stone_cluster_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_stone_flat_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_stone_flat_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_stone_small_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_stone_small_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_tire_single_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_tire_single_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_twig_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_twig_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_weed_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_weed_b.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_wrench_a.glb` | delivered |
| `/assets/tracks/common/prop_common_detail_wrench_b.glb` | delivered |
| `/assets/tracks/farm/farm_detail_atlas.png` | delivered |
| `/assets/tracks/farm/prop_farm_detail_egg_basket_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_egg_basket_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_feed_bowl_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_feed_bowl_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_milk_can_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_milk_can_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_pitchfork_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_pitchfork_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_rubber_boot_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_rubber_boot_b.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_straw_bundle_a.glb` | delivered |
| `/assets/tracks/farm/prop_farm_detail_straw_bundle_b.glb` | delivered |
| `/assets/tracks/glacier/glacier_detail_atlas.png` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_ice_shards_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_ice_shards_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_icicle_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_icicle_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_mitten_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_mitten_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_ski_pole_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_ski_pole_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_snow_clump_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_snow_clump_b.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_snow_shovel_a.glb` | delivered |
| `/assets/tracks/glacier/prop_glacier_detail_snow_shovel_b.glb` | delivered |
| `/assets/tracks/harbor/harbor_detail_atlas.png` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_anchor_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_anchor_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_fish_crate_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_fish_crate_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_gull_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_gull_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_net_heap_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_net_heap_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_oil_drum_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_oil_drum_b.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_rope_tangle_a.glb` | delivered |
| `/assets/tracks/harbor/prop_harbor_detail_rope_tangle_b.glb` | delivered |
| `/assets/tracks/jungle/jungle_detail_atlas.png` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_bamboo_cut_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_bamboo_cut_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_coconut_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_coconut_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_fern_leaf_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_fern_leaf_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_frog_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_frog_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_mushrooms_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_mushrooms_b.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_vine_a.glb` | delivered |
| `/assets/tracks/jungle/prop_jungle_detail_vine_b.glb` | delivered |
| `/assets/tracks/nordic/nordic_detail_atlas.png` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_birch_logs_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_birch_logs_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_bird_feeder_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_bird_feeder_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_fishing_rod_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_fishing_rod_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_ice_stool_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_ice_stool_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_pinecone_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_pinecone_b.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_snow_heap_a.glb` | delivered |
| `/assets/tracks/nordic/prop_nordic_detail_snow_heap_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_cable_coil_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_cable_coil_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_gravel_bucket_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_gravel_bucket_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_hard_hat_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_hard_hat_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_pickaxe_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_pickaxe_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_rubble_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_rubble_b.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_safety_cone_a.glb` | delivered |
| `/assets/tracks/quarry/prop_quarry_detail_safety_cone_b.glb` | delivered |
| `/assets/tracks/quarry/quarry_detail_atlas.png` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_bone_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_bone_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_dry_bush_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_dry_bush_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_dung_cluster_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_dung_cluster_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_gourd_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_gourd_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_skull_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_skull_b.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_termite_clod_a.glb` | delivered |
| `/assets/tracks/savanna/prop_savanna_detail_termite_clod_b.glb` | delivered |
| `/assets/tracks/savanna/savanna_detail_atlas.png` | delivered |
| `/assets/tracks/village/prop_village_detail_broom_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_broom_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_flower_pot_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_flower_pot_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_garden_gnome_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_garden_gnome_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_leaves_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_leaves_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_milk_can_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_milk_can_b.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_pumpkin_a.glb` | delivered |
| `/assets/tracks/village/prop_village_detail_pumpkin_b.glb` | delivered |
| `/assets/tracks/village/village_detail_atlas.png` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_ash_heap_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_ash_heap_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_charred_branch_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_charred_branch_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_filler_brush_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_filler_brush_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_filler_stones_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_filler_stones_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_lava_chunk_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_lava_chunk_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_obsidian_shards_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_obsidian_shards_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_pumice_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_pumice_b.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_sulfur_crystals_a.glb` | delivered |
| `/assets/tracks/volcano/prop_volcano_detail_sulfur_crystals_b.glb` | delivered |
| `/assets/tracks/volcano/volcano_detail_atlas.png` | delivered |

### H · Previously delivered

The Hubert and Mia kart attachments, Mia’s acorn and Kiesel’s pebble are present at their Batch 3 and 4 paths.

### Batch 6 (Night Cup rework: two new night tracks)

Tracks `cave` and `funfair` (see `docs/GAME_DESIGN.md` section 4) are new, night-only and ship with full asset sets like every base track. Brief: `/mnt/project-files/mudrush/chatgpt_night_cup_tracks.md`.

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| cave | `/assets/tracks/cave/track_cave.glb` + `.json` + `_preview.png` + `_driver_view.png` | GLB / JSON / PNG | — | Crystal cave loop with chasms, collapse states, `Ceiling_*`, `CaveLight_*`. | P1 | requested |
| cave | `/assets/tracks/cave/cave_ground_main.png`, `_secondary`, `_wet` | PNG tiling | 2048x2048 | Rock/dust, clay, wet rock with puddles; each with `_normal` and `_orm`. | P1 | requested |
| cave | `/assets/tracks/cave/skybox_cave.png` | PNG equirectangular | 4096x2048 | Cave ceiling and light shaft sky for openings. | P1 | requested |
| cave | `/assets/tracks/cave/prop_cave_<name>.glb` | GLB, <5k tris each | — | Crystals, stalactites, stalagmites, mine carts, rope bridges, glow mushrooms. | P1 | requested |
| funfair | `/assets/tracks/funfair/track_funfair.glb` + `.json` + `_preview.png` + `_driver_view.png` | GLB / JSON / PNG | — | Funfair loop with moving rides, light-show markers. | P1 | requested |
| funfair | `/assets/tracks/funfair/funfair_ground_main.png`, `_secondary`, `_wet` | PNG tiling | 2048x2048 | Asphalt with confetti, wooden boardwalk, cobblestone; each with `_normal` and `_orm`. | P1 | requested |
| funfair | `/assets/tracks/funfair/skybox_funfair.png` | PNG equirectangular | 4096x2048 | Comic night sky with fireworks haze and neon glow. | P1 | requested |
| funfair | `/assets/tracks/funfair/prop_funfair_<name>.glb` | GLB, <5k tris each | — | Ferris wheel, carousel, tents, stalls, balloons, light chains, ticket booth. | P1 | requested |
