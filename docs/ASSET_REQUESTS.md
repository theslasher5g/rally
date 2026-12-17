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
| buggy | `/assets/karts/buggy/kart_buggy.glb` | GLB, ~2 m long, max 15k tris | — | Light fast sand buggy, open roll-cage. Same node layout as kart_default. | P2 | requested |
| truck | `/assets/karts/truck/kart_truck.glb` | GLB, ~2 m long, max 15k tris | — | Heavy pickup-style kart, high ground clearance, big mud tires. Same node layout as kart_default. | P2 | requested |
| rocket | `/assets/karts/rocket/kart_rocket.glb` | GLB, ~2 m long, max 15k tris | — | Low sleek kart with fins, speed-focused. Same node layout as kart_default. | P2 | requested |

### Kart texture

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| default | `/assets/karts/default/kart_default_albedo.png` | PNG | 2048x2048 PNG sRGB | Texture for kart_default. Keep a neutral light base color on body so dirt overlays read well. | P0 | delivered |
| default | `/assets/karts/default/kart_default_normal.png` | PNG | 2048x2048 PNG, OpenGL (+Y) | Texture for kart_default. Keep a neutral light base color on body so dirt overlays read well. | P0 | delivered |
| default | `/assets/karts/default/kart_default_orm.png` | PNG | 2048x2048 PNG, R=AO G=Roughness B=Metallic | Texture for kart_default. Keep a neutral light base color on body so dirt overlays read well. | P0 | delivered |

### Character

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| rusty | `/assets/characters/rusty/char_rusty.glb` | GLB, max 8k tris | — | Grinning mechanic with goggles, all-rounder. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P0 | delivered |
| rusty | `/assets/characters/rusty/char_rusty_portrait.png` | PNG transparent | 512x512 | Portrait of rusty, comic ink outline, expressive face. | P0 | delivered |
| rusty | `/assets/characters/rusty/char_rusty_icon.png` | PNG transparent | 128x128 | Round head icon of rusty for HUD/minimap. | P0 | delivered |
| bella | `/assets/characters/bella/char_bella.glb` | GLB, max 8k tris | — | Fearless farm girl, braids, overalls. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | delivered |
| bella | `/assets/characters/bella/char_bella_portrait.png` | PNG transparent | 512x512 | Portrait of bella, comic ink outline, expressive face. | P2 | delivered |
| bella | `/assets/characters/bella/char_bella_icon.png` | PNG transparent | 128x128 | Round head icon of bella for HUD/minimap. | P2 | delivered |
| kodiak | `/assets/characters/kodiak/char_kodiak.glb` | GLB, max 8k tris | — | Huge bearded lumberjack, heavy. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | delivered |
| kodiak | `/assets/characters/kodiak/char_kodiak_portrait.png` | PNG transparent | 512x512 | Portrait of kodiak, comic ink outline, expressive face. | P2 | delivered |
| kodiak | `/assets/characters/kodiak/char_kodiak_icon.png` | PNG transparent | 128x128 | Round head icon of kodiak for HUD/minimap. | P2 | delivered |
| zippy | `/assets/characters/zippy/char_zippy.glb` | GLB, max 8k tris | — | Tiny hyperactive racer in oversized helmet, light. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | requested |
| zippy | `/assets/characters/zippy/char_zippy_portrait.png` | PNG transparent | 512x512 | Portrait of zippy, comic ink outline, expressive face. | P2 | requested |
| zippy | `/assets/characters/zippy/char_zippy_icon.png` | PNG transparent | 128x128 | Round head icon of zippy for HUD/minimap. | P2 | requested |
| nova | `/assets/characters/nova/char_nova.glb` | GLB, max 8k tris | — | Neon-city courier in futuristic jacket. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | requested |
| nova | `/assets/characters/nova/char_nova_portrait.png` | PNG transparent | 512x512 | Portrait of nova, comic ink outline, expressive face. | P2 | requested |
| nova | `/assets/characters/nova/char_nova_icon.png` | PNG transparent | 128x128 | Round head icon of nova for HUD/minimap. | P2 | requested |
| professor_gear | `/assets/characters/professor_gear/char_professor_gear.glb` | GLB, max 8k tris | — | Eccentric inventor, wild hair, drift specialist. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | requested |
| professor_gear | `/assets/characters/professor_gear/char_professor_gear_portrait.png` | PNG transparent | 512x512 | Portrait of professor_gear, comic ink outline, expressive face. | P2 | requested |
| professor_gear | `/assets/characters/professor_gear/char_professor_gear_icon.png` | PNG transparent | 128x128 | Round head icon of professor_gear for HUD/minimap. | P2 | requested |
| chief_tiki | `/assets/characters/chief_tiki/char_chief_tiki.glb` | GLB, max 8k tris | — | Jungle ruins guide with feather headdress. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | requested |
| chief_tiki | `/assets/characters/chief_tiki/char_chief_tiki_portrait.png` | PNG transparent | 512x512 | Portrait of chief_tiki, comic ink outline, expressive face. | P2 | requested |
| chief_tiki | `/assets/characters/chief_tiki/char_chief_tiki_icon.png` | PNG transparent | 128x128 | Round head icon of chief_tiki for HUD/minimap. | P2 | requested |
| frosty | `/assets/characters/frosty/char_frosty.glb` | GLB, max 8k tris | — | Cheerful ice-fisher in parka, high grip. Comic proportions (big head), seated pose in kart with hands on steering wheel + 3 poses: idle, win, lose (animations in GLB). | P2 | requested |
| frosty | `/assets/characters/frosty/char_frosty_portrait.png` | PNG transparent | 512x512 | Portrait of frosty, comic ink outline, expressive face. | P2 | requested |
| frosty | `/assets/characters/frosty/char_frosty_icon.png` | PNG transparent | 128x128 | Round head icon of frosty for HUD/minimap. | P2 | requested |

### Track texture

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm | `/assets/tracks/farm/farm_road_asphalt.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| farm | `/assets/tracks/farm/farm_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| farm | `/assets/tracks/farm/farm_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| farm | `/assets/tracks/farm/farm_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. (Provide matching _normal/_orm with same base name if possible.) | P1 | delivered |
| volcano | `/assets/tracks/volcano/volcano_road_asphalt.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | requested |
| volcano | `/assets/tracks/volcano/volcano_ground_main.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | requested |
| volcano | `/assets/tracks/volcano/volcano_ground_secondary.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | requested |
| volcano | `/assets/tracks/volcano/volcano_ground_wet.png` | PNG tiling | 2048x2048 | Seamless tiling PBR albedo, comic painted style, theme: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. (Provide matching _normal/_orm with same base name if possible.) | P1 | requested |

### Track skybox

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm | `/assets/tracks/farm/skybox_farm.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for farm. | P1 | delivered |
| volcano | `/assets/tracks/volcano/skybox_volcano.png` | PNG equirectangular | 4096x2048 | Stylized comic sky for volcano. | P1 | requested |

### Track props

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm | `/assets/tracks/farm/prop_farm_<name>.glb` | GLB, <5k tris each | — | Props: Muddy farm: barn, silo, hay bales, fences, tractor, puddles, trees, crates, barrels. Destructible ones (crate, barrel, hay bale, fence) as separate GLBs with a *_broken variant (pre-fractured pieces). | P1 | requested |
| volcano | `/assets/tracks/volcano/prop_volcano_<name>.glb` | GLB, <5k tris each | — | Props: Volcano rally: rock spires, lava rocks, obsidian, lava river, bridge, falling boulders. Destructible ones (crate, barrel, hay bale, fence) as separate GLBs with a *_broken variant (pre-fractured pieces). | P1 | requested |

### VFX

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_splash | `/assets/vfx/vfx_mud_splash_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Brown mud splash burst. Frame grid: 8x4 frames, 24 fps. | P1 | delivered |
| water_splash | `/assets/vfx/vfx_water_splash_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Water splash with droplets. Frame grid: 8x4, 24 fps. | P2 | requested |
| dust_puff | `/assets/vfx/vfx_dust_puff_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Beige dust cloud. Frame grid: 8x4, 24 fps. | P1 | delivered |
| snow_puff | `/assets/vfx/vfx_snow_puff_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | White snow puff. Frame grid: 8x4, 24 fps. | P2 | requested |
| boost_flame | `/assets/vfx/vfx_boost_flame_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Exhaust flame/boost, loopable. Frame grid: 8x2, 30 fps. | P1 | delivered |
| drift_spark | `/assets/vfx/vfx_drift_spark_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Drift sparks (white; tinted blue/orange/purple in code). Frame grid: 4x4, 30 fps. | P1 | delivered |
| impact_star | `/assets/vfx/vfx_impact_star_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Comic hit star burst. Frame grid: 4x4, 30 fps. | P1 | requested |
| speedline | `/assets/vfx/vfx_speedline_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Radial comic speedlines overlay (tileable animated). Frame grid: 4x4, 30 fps. | P1 | delivered |
| explosion | `/assets/vfx/vfx_explosion_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Comic explosion. Frame grid: 8x4, 24 fps. | P1 | requested |
| smoke_puff | `/assets/vfx/vfx_smoke_puff_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Grey smoke puff. Frame grid: 8x4, 24 fps. | P1 | requested |

### VFX meta

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_splash | `/assets/vfx/vfx_mud_splash_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| water_splash | `/assets/vfx/vfx_water_splash_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P2 | requested |
| dust_puff | `/assets/vfx/vfx_dust_puff_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| snow_puff | `/assets/vfx/vfx_snow_puff_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P2 | requested |
| boost_flame | `/assets/vfx/vfx_boost_flame_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| drift_spark | `/assets/vfx/vfx_drift_spark_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| impact_star | `/assets/vfx/vfx_impact_star_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | requested |
| speedline | `/assets/vfx/vfx_speedline_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | delivered |
| explosion | `/assets/vfx/vfx_explosion_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | requested |
| smoke_puff | `/assets/vfx/vfx_smoke_puff_sheet.json` | JSON | — | {"frames_x":N,"frames_y":N,"frame_count":N,"fps":N,"loop":true|false} | P1 | requested |

### Onomatopoeia

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| bam | `/assets/vfx/onomatopoeia/ono_bam.png` | PNG transparent | 1024 wide | Comic lettering 'BAM!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| wham | `/assets/vfx/onomatopoeia/ono_wham.png` | PNG transparent | 1024 wide | Comic lettering 'WHAM!' with thick outline, bold colors, slight tilt. | P1 | requested |
| whoosh | `/assets/vfx/onomatopoeia/ono_whoosh.png` | PNG transparent | 1024 wide | Comic lettering 'WHOOSH!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| splash | `/assets/vfx/onomatopoeia/ono_splash.png` | PNG transparent | 1024 wide | Comic lettering 'SPLASH!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| boom | `/assets/vfx/onomatopoeia/ono_boom.png` | PNG transparent | 1024 wide | Comic lettering 'BOOM!' with thick outline, bold colors, slight tilt. | P1 | requested |
| zoom | `/assets/vfx/onomatopoeia/ono_zoom.png` | PNG transparent | 1024 wide | Comic lettering 'ZOOM!' with thick outline, bold colors, slight tilt. | P2 | requested |
| crash | `/assets/vfx/onomatopoeia/ono_crash.png` | PNG transparent | 1024 wide | Comic lettering 'CRASH!' with thick outline, bold colors, slight tilt. | P1 | requested |
| splat | `/assets/vfx/onomatopoeia/ono_splat.png` | PNG transparent | 1024 wide | Comic lettering 'SPLAT!' with thick outline, bold colors, slight tilt. | P1 | delivered |
| pow | `/assets/vfx/onomatopoeia/ono_pow.png` | PNG transparent | 1024 wide | Comic lettering 'POW!' with thick outline, bold colors, slight tilt. | P1 | requested |
| vroom | `/assets/vfx/onomatopoeia/ono_vroom.png` | PNG transparent | 1024 wide | Comic lettering 'VROOM!' with thick outline, bold colors, slight tilt. | P2 | requested |
| yeah | `/assets/vfx/onomatopoeia/ono_yeah.png` | PNG transparent | 1024 wide | Comic lettering 'YEAH!' with thick outline, bold colors, slight tilt. | P2 | requested |

### Decal

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_splat | `/assets/decals/decal_mud_splat.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Screen mud splat (sight obstruction) 2048x2048, comic-detailed. | P1 | delivered |
| tire_track | `/assets/decals/decal_tire_track.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Tire track strip, tileable along length, comic-detailed. | P1 | requested |
| mud_puddle | `/assets/decals/decal_mud_puddle.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Puddle blob, comic-detailed. | P2 | requested |
| scorch | `/assets/decals/decal_scorch.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Burn mark, comic-detailed. | P2 | requested |
| oil_stain | `/assets/decals/decal_oil_stain.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Oil stain, comic-detailed. | P2 | requested |
| skid_mark | `/assets/decals/decal_skid_mark.png` | PNG transparent | 512x512 (mud_splat 2048x2048) | Skid mark, comic-detailed. | P2 | requested |

### Dirt mask

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud | `/assets/dirt/dirt_mask_mud.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where mud accumulates; white = dirt appears first. | P1 | delivered |
| sand | `/assets/dirt/dirt_mask_sand.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where sand accumulates; white = dirt appears first. | P1 | delivered |
| snow | `/assets/dirt/dirt_mask_snow.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where snow accumulates; white = dirt appears first. | P1 | delivered |
| dust | `/assets/dirt/dirt_mask_dust.png` | PNG grayscale tiling | 1024x1024 | Grayscale noise/splatter pattern controlling where dust accumulates; white = dirt appears first. | P3 | requested |

### UI

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| panel | `/assets/ui/ui_panel.png` | PNG transparent | 512x512 | Comic speech-bubble panel, 9-slice friendly. | P2 | requested |
| button | `/assets/ui/ui_button.png` | PNG transparent | 512x128 | Menu button, normal state. | P2 | requested |
| button_focus | `/assets/ui/ui_button_focus.png` | PNG transparent | 512x128 | Menu button, focused/pressed. | P2 | requested |
| logo | `/assets/ui/ui_logo.png` | PNG transparent | 2048x1024 | MUD RUSH logo with mud drips. | P2 | delivered |
| minimap_frame | `/assets/ui/ui_minimap_frame.png` | PNG transparent | 512x512 | Minimap frame. | P1 | requested |
| item_slot | `/assets/ui/ui_item_slot.png` | PNG transparent | 256x256 | Item slot frame. | P1 | requested |
| position_badge | `/assets/ui/ui_position_badge.png` | PNG transparent | 2048x256 | Race position badges 1-8 in one sheet. | P1 | requested |
| lap_banner | `/assets/ui/ui_lap_banner.png` | PNG transparent | 512x128 | Lap counter banner. | P1 | requested |
| coin | `/assets/ui/ui_coin.png` | PNG transparent | 128x128 | Coin icon. | P2 | requested |
| speed_bubble | `/assets/ui/ui_speed_bubble.png` | PNG transparent | 512x512 | Speech-bubble for popups. | P2 | requested |
| lock_icon | `/assets/ui/ui_lock.png` | PNG transparent | 128x128 | Padlock icon for locked drivers/karts in the selection menu (used by the menu M-UI, optional). | P2 | requested |
| menu_bg | `/assets/ui/ui_menu_bg.png` | PNG | 1920x1080 | Optional comic menu backdrop (sunburst + halftone). Until delivered the menus draw this procedurally. | P3 | requested |
| slider_knob | `/assets/ui/ui_slider_knob.png` | PNG transparent | 64x64 | Slider grabber for the options menu (procedural circle until delivered). | P3 | requested |

### UI font

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| title | `/assets/ui/fonts/<name>.ttf` | TTF/OTF | — | Comic display font for titles (OFL/commercial-OK licence required). | P2 | requested |
| body | `/assets/ui/fonts/<name>.ttf` | TTF/OTF | — | Readable comic body font, supports ä ö ü ß. | P2 | requested |

### Item

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| mud_bomb | `/assets/items/item_mud_bomb.glb` | GLB, max 3k tris | — | Mud bomb: lumpy brown sphere with fuse. ~0.5 m, origin at center. | P0 | delivered |
| mud_bomb | `/assets/items/item_mud_bomb_icon.png` | PNG transparent | 256x256 | HUD icon for mud_bomb, bold outline. | P0 | delivered |
| nitro | `/assets/items/item_nitro.glb` | GLB, max 3k tris | — | Nitro canister with blue flame decals. ~0.5 m, origin at center. | P1 | requested |
| nitro | `/assets/items/item_nitro_icon.png` | PNG transparent | 256x256 | HUD icon for nitro, bold outline. | P1 | requested |
| oil_slick | `/assets/items/item_oil_slick.glb` | GLB, max 3k tris | — | Oil can / flat puddle model. ~0.5 m, origin at center. | P1 | requested |
| oil_slick | `/assets/items/item_oil_slick_icon.png` | PNG transparent | 256x256 | HUD icon for oil_slick, bold outline. | P1 | requested |
| homing_rocket | `/assets/items/item_homing_rocket.glb` | GLB, max 3k tris | — | Cartoon rocket with eyes on nose. ~0.5 m, origin at center. | P1 | requested |
| homing_rocket | `/assets/items/item_homing_rocket_icon.png` | PNG transparent | 256x256 | HUD icon for homing_rocket, bold outline. | P1 | requested |
| leader_hunter | `/assets/items/item_leader_hunter.glb` | GLB, max 3k tris | — | Winged spiky shell-like projectile (blue). ~0.5 m, origin at center. | P1 | requested |
| leader_hunter | `/assets/items/item_leader_hunter_icon.png` | PNG transparent | 256x256 | HUD icon for leader_hunter, bold outline. | P1 | requested |
| shield | `/assets/items/item_shield.glb` | GLB, max 3k tris | — | Translucent bubble shell (unlit-friendly). ~0.5 m, origin at center. | P1 | requested |
| shield | `/assets/items/item_shield_icon.png` | PNG transparent | 256x256 | HUD icon for shield, bold outline. | P1 | requested |
| magnet | `/assets/items/item_magnet.glb` | GLB, max 3k tris | — | Red/silver horseshoe magnet. ~0.5 m, origin at center. | P1 | requested |
| magnet | `/assets/items/item_magnet_icon.png` | PNG transparent | 256x256 | HUD icon for magnet, bold outline. | P1 | requested |
| mini_tornado | `/assets/items/item_mini_tornado.glb` | GLB, max 3k tris | — | Small swirling tornado, stylized. ~0.5 m, origin at center. | P1 | requested |
| mini_tornado | `/assets/items/item_mini_tornado_icon.png` | PNG transparent | 256x256 | HUD icon for mini_tornado, bold outline. | P1 | requested |
| tow_rope | `/assets/items/item_tow_rope.glb` | GLB, max 3k tris | — | Rope with hook. ~0.5 m, origin at center. | P1 | requested |
| tow_rope | `/assets/items/item_tow_rope_icon.png` | PNG transparent | 256x256 | HUD icon for tow_rope, bold outline. | P1 | requested |
| water_cannon | `/assets/items/item_water_cannon.glb` | GLB, max 3k tris | — | Chunky water cannon / hose nozzle. ~0.5 m, origin at center. | P1 | requested |
| water_cannon | `/assets/items/item_water_cannon_icon.png` | PNG transparent | 256x256 | HUD icon for water_cannon, bold outline. | P1 | requested |
| item_box | `/assets/items/item_box.glb` | GLB, max 2k tris | — | Floating item box with '?' (comic, rotating idle). | P0 | delivered |
| item_box | `/assets/items/item_box_icon.png` | PNG transparent | 256x256 | Item box icon. | P1 | delivered |

### Audio SFX

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| engine_idle | `/assets/audio/sfx_engine_idle.ogg` | OGG Vorbis, 44.1 kHz | — | loopable engine idle. | P1 | requested |
| engine_rev | `/assets/audio/sfx_engine_rev.ogg` | OGG Vorbis, 44.1 kHz | — | loopable engine at high rpm. | P1 | requested |
| drift_loop | `/assets/audio/sfx_drift_loop.ogg` | OGG Vorbis, 44.1 kHz | — | tire squeal loop. | P1 | requested |
| boost | `/assets/audio/sfx_boost.ogg` | OGG Vorbis, 44.1 kHz | — | boost whoosh. | P1 | requested |
| mini_turbo | `/assets/audio/sfx_mini_turbo.ogg` | OGG Vorbis, 44.1 kHz | — | mini-turbo trigger. | P2 | requested |
| item_pickup | `/assets/audio/sfx_item_pickup.ogg` | OGG Vorbis, 44.1 kHz | — | item box collected. | P2 | requested |
| item_roulette | `/assets/audio/sfx_item_roulette.ogg` | OGG Vorbis, 44.1 kHz | — | item roulette tick. | P2 | requested |
| hit | `/assets/audio/sfx_hit.ogg` | OGG Vorbis, 44.1 kHz | — | kart hit by item. | P1 | requested |
| bump | `/assets/audio/sfx_bump.ogg` | OGG Vorbis, 44.1 kHz | — | kart-kart collision. | P2 | requested |
| land | `/assets/audio/sfx_land.ogg` | OGG Vorbis, 44.1 kHz | — | landing thud. | P2 | requested |
| splash | `/assets/audio/sfx_splash.ogg` | OGG Vorbis, 44.1 kHz | — | water splash. | P2 | requested |
| mud_loop | `/assets/audio/sfx_mud_loop.ogg` | OGG Vorbis, 44.1 kHz | — | driving through mud loop. | P2 | requested |
| sand_loop | `/assets/audio/sfx_sand_loop.ogg` | OGG Vorbis, 44.1 kHz | — | driving on sand loop. | P2 | requested |
| gravel_loop | `/assets/audio/sfx_gravel_loop.ogg` | OGG Vorbis, 44.1 kHz | — | gravel loop. | P2 | requested |
| asphalt_loop | `/assets/audio/sfx_asphalt_loop.ogg` | OGG Vorbis, 44.1 kHz | — | asphalt loop. | P2 | requested |
| countdown_beep | `/assets/audio/sfx_countdown_beep.ogg` | OGG Vorbis, 44.1 kHz | — | countdown beep. | P2 | requested |
| countdown_go | `/assets/audio/sfx_countdown_go.ogg` | OGG Vorbis, 44.1 kHz | — | countdown GO. | P2 | requested |
| lap | `/assets/audio/sfx_lap.ogg` | OGG Vorbis, 44.1 kHz | — | lap completed. | P2 | requested |
| win | `/assets/audio/sfx_win.ogg` | OGG Vorbis, 44.1 kHz | — | victory jingle. | P2 | requested |
| ui_move | `/assets/audio/sfx_ui_move.ogg` | OGG Vorbis, 44.1 kHz | — | menu navigate. | P2 | requested |
| ui_select | `/assets/audio/sfx_ui_select.ogg` | OGG Vorbis, 44.1 kHz | — | menu select. | P2 | requested |
| ui_back | `/assets/audio/sfx_ui_back.ogg` | OGG Vorbis, 44.1 kHz | — | menu back. | P2 | requested |
| crate_break | `/assets/audio/sfx_crate_break.ogg` | OGG Vorbis, 44.1 kHz | — | crate smash. | P2 | requested |
| wash | `/assets/audio/sfx_wash.ogg` | OGG Vorbis, 44.1 kHz | — | water cannon wash. | P2 | requested |

### Audio music

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| farm_base | `/assets/audio/music_farm_base.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'base' for farm track (all layers start in sync; lead/drums fade in at last lap). | P2 | requested |
| farm_drums | `/assets/audio/music_farm_drums.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'drums' for farm track (all layers start in sync; lead/drums fade in at last lap). | P2 | requested |
| farm_lead | `/assets/audio/music_farm_lead.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'lead' for farm track (all layers start in sync; lead/drums fade in at last lap). | P2 | requested |
| volcano_base | `/assets/audio/music_volcano_base.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'base' for volcano track (all layers start in sync; lead/drums fade in at last lap). | P2 | requested |
| volcano_drums | `/assets/audio/music_volcano_drums.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'drums' for volcano track (all layers start in sync; lead/drums fade in at last lap). | P2 | requested |
| volcano_lead | `/assets/audio/music_volcano_lead.ogg` | OGG Vorbis, loopable, same BPM/length across layers | — | Stem layer 'lead' for volcano track (all layers start in sync; lead/drums fade in at last lap). | P2 | requested |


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
| checkpoint_gate | `/assets/tracks/common/prop_common_checkpoint_gate.glb` | GLB, <3k tris | — | Checkpoint arch over the track: two posts + top bar, inner opening 10 m wide x 5 m high, total ~12 m wide. Comic look, neutral light colors (code tints it per team/state), small flag on top. Origin on the ground, centered. Collision is handled in code. | P1 | requested |
| start_gate | `/assets/tracks/common/prop_common_start_gate.glb` | GLB, <4k tris | — | Start/finish arch with checkered banner and 'START' lettering, opening 12 m wide x 5 m high. Origin on the ground, centered. | P1 | requested |
| arrow_sign | `/assets/tracks/common/prop_common_arrow_sign.glb` | GLB, <1k tris | — | Big chevron direction sign on two posts, ~2 m wide, pointing right (code mirrors it for left). Bold yellow/black. | P1 | requested |
| tire_stack | `/assets/tracks/common/prop_common_tire_stack.glb` | GLB, <1k tris | — | Stack of 3 tires ~0.9 m high as track border, plus `prop_common_tire_stack_broken.glb` (pre-fractured). | P1 | requested |
| cone | `/assets/tracks/common/prop_common_cone.glb` | GLB, <500 tris | — | Traffic cone ~0.7 m, plus `prop_common_cone_broken.glb`. | P1 | requested |
| boost_pad | `/assets/decals/decal_boost_pad.png` | PNG transparent | 512x1024 | Boost pad: row of glowing chevron arrows pointing up (= driving direction), emissive-friendly (bright cores). | P1 | requested |
| start_line | `/assets/decals/decal_start_line.png` | PNG transparent, tileable horizontally | 2048x256 | Checkered start/finish line strip. | P1 | requested |
| countdown_3 | `/assets/ui/ui_countdown_3.png` | PNG transparent | 512x512 | Comic number '3' with thick outline. | P1 | requested |
| countdown_2 | `/assets/ui/ui_countdown_2.png` | PNG transparent | 512x512 | Comic number '2'. | P1 | requested |
| countdown_1 | `/assets/ui/ui_countdown_1.png` | PNG transparent | 512x512 | Comic number '1'. | P1 | requested |
| countdown_go | `/assets/ui/ui_countdown_go.png` | PNG transparent | 1024x512 | Comic 'GO!' burst. | P1 | requested |
| wrong_way | `/assets/ui/ui_wrong_way.png` | PNG transparent | 1024x256 | Comic warning banner 'WRONG WAY!'. | P1 | requested |
| finish_banner | `/assets/ui/ui_finish_banner.png` | PNG transparent | 1024x256 | Comic banner 'FINISH!'. | P1 | requested |
| ember | `/assets/vfx/vfx_ember_sheet.png` | PNG transparent sprite sheet | 2048x1024 or 2048x2048 | Glowing embers/sparks rising (volcano ambience). Frame grid: 8x4, 24 fps, loopable. | P2 | requested |
| ember | `/assets/vfx/vfx_ember_sheet.json` | JSON | — | Meta file as for the other sheets. | P2 | requested |
| volcano_lava | `/assets/tracks/volcano/volcano_lava.png` | PNG tiling | 2048x2048 | Seamless lava albedo, bright orange/yellow cracks on dark crust, emissive-friendly. Also `_normal` and `_orm`. | P1 | requested |
| rock_spire | `/assets/tracks/volcano/prop_volcano_rock_spire.glb` | GLB, <3k tris | — | Tall jagged rock spire ~6 m, stylized, origin on the ground. | P1 | requested |
| lava_rock | `/assets/tracks/volcano/prop_volcano_lava_rock.glb` | GLB, <1.5k tris | — | Dark rock with glowing cracks ~1.2 m. | P1 | requested |
| obsidian | `/assets/tracks/volcano/prop_volcano_obsidian.glb` | GLB, <1.5k tris | — | Cluster of black glassy crystals ~1.5 m. | P2 | requested |
| boulder | `/assets/tracks/volcano/prop_volcano_boulder.glb` | GLB, <1.5k tris | — | Round boulder ~2 m (falls onto the track); plus `prop_volcano_boulder_broken.glb` (pre-fractured). | P1 | requested |
| bridge | `/assets/tracks/volcano/prop_volcano_bridge.glb` | GLB, <4k tris | — | Wooden plank bridge segment, 8 m long x 10 m wide, with rope rails, origin at the center of the deck surface. | P1 | requested |

### Batch 4 additions (progression, kart builder, cosmetics)

All optional: missing files fall back to placeholders (colored boxes / silence).

- P2 Kart bodies: `assets/karts/buggy/` and `assets/karts/truck/` (same layout as `default`; Dune Buggy = light and agile, Mud Monster = heavy truck).
- P2 Tires and spoilers (visible on the kart): ids `tires_offroad|slick|drift|spiked`, `spoiler_wing|glider|turbo|rocket` (small GLB each, socketed at wheels / rear).
- P2 Stickers (decals 512x512 PNG with alpha): `sticker_checker|flame|star|skull`.
- P3 Horns (OGG, 0.5-1.5 s): `horn_default|cow|clown|trumpet`.
- P3 Victory poses (animations on every driver): `pose_default|fist|dance|flex`.
- P3 UI: icons for coins, XP star, level badge, lock (256x256 PNG).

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
| final_lap | `/assets/audio/sfx_final_lap.ogg` | OGG Vorbis, 44.1 kHz | — | Final-lap fanfare sting, ~1 s, urgent. | P2 | requested |
| item_use | `/assets/audio/sfx_item_use.ogg` | OGG Vorbis, 44.1 kHz | — | Generic item use whoosh/launch, short. | P2 | requested |
| coin | `/assets/audio/sfx_coin.ogg` | OGG Vorbis, 44.1 kHz | — | Coin pickup ping, very short. | P2 | requested |
| voice_hit | `/assets/audio/voice_<driver>_hit_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Per driver (default, bella, kodiak): comic yelp when hit. 3 variants. | P2 | requested |
| voice_overtake | `/assets/audio/voice_<driver>_overtake_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Triumphant shout after passing someone. | P2 | requested |
| voice_overtaken | `/assets/audio/voice_<driver>_overtaken_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Annoyed grunt when passed. | P3 | requested |
| voice_win | `/assets/audio/voice_<driver>_win_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Victory cheer (top 3 finish). | P2 | requested |
| voice_lose | `/assets/audio/voice_<driver>_lose_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Disappointed groan (finish below 3rd). | P3 | requested |
| voice_boost | `/assets/audio/voice_<driver>_boost_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Excited "Woohoo" on a boost. | P3 | requested |
| voice_item | `/assets/audio/voice_<driver>_item_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | Short gleeful line on getting an item. | P3 | requested |
| voice_final_lap | `/assets/audio/voice_<driver>_final_lap_1.ogg` (1..3) | OGG Vorbis, 44.1 kHz | — | "Last lap!" shout. | P3 | requested |

Notes: the existing engine, surface, drift, item, countdown, UI and `music_<track>_<base|drums|lead>` entries above are now wired up. All music stems of one track must have identical length and BPM (they start in sync and loop together).

### Farm track additions (weather twist)

| ID | Path | Format | Size | Style / notes | Prio | Status |
|---|---|---|---|---|---|---|
| barn | `/assets/tracks/farm/prop_farm_barn.glb` | GLB, <6k tris | ~16x9x22 m | Red barn, static, origin at ground center. Placeholder box until delivered. | P1 | requested |
| silo | `/assets/tracks/farm/prop_farm_silo.glb` | GLB, <3k tris | ~5x14x5 m | Metal silo, static. | P1 | requested |
| tractor | `/assets/tracks/farm/prop_farm_tractor.glb` | GLB, <5k tris | ~2.4x2.6x4 m | Parked tractor, static decoration. | P2 | requested |
| puddle decal | `/assets/decals/decal_puddle.png` | PNG alpha | 512x512 | Muddy puddle with reflection highlight, shown when it rains. | P2 | requested |
| rain loop | `/assets/audio/sfx_rain_loop.ogg` | OGG, loopable | — | Rain on gravel, layered by intensity (light/storm). | P2 | requested |
| thunder | `/assets/audio/sfx_thunder.ogg` | OGG | — | Distant thunder, storm laps. | P2 | requested |
| prop break | `/assets/audio/sfx_prop_break.ogg` | OGG | — | Wood crack and straw thud for broken props (event `prop_break`). | P2 | requested |
