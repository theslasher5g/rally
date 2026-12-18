# MUD RUSH: game design canon

**Binding reference.** Content here comes from the project owner's design canon. Resources in `data/` must match it; change this file together with the data. All 22 items are live since M5 (`ItemPool.ACTIVE_IDS`). Timed effects live in `ItemStatus` (`KartBody.fx`); thrown objects are `ItemProjectile` subclasses.

## 1. Drivers: cosmetic, tiny optional passive

Drivers (`DriverData`) are cosmetic: model, portrait, icon, voice set, horn, win pose, gags, unlock price. Performance (speed, accel, weight, handling, grip) comes from the **vehicle** (`KartStats`). Gags are visual/audio only (`DriverGags`, local, never networked, no effect on physics, items or position).

Optional passive: at most one value, max **+-3 %** (`DriverBonus.MAX_PERCENT`), default 0. It applies only if the lobby switch **"Fahrer-Boni"** (`GameSession.driver_bonuses`, default OFF) is on. Limit is enforced by `DriverBonus` and tested in `tests/unit/test_driver_bonus.gd`. There must never be a "best driver".

| Driver | id | Gags | Passive |
|---|---|---|---|
| Rusty, Bella, Kodiak | `default`, `bella`, `kodiak` | none | none |
| Bolt-9000 (robot) | `bolt_9000` | oil drip on hit, smoke from ears on water item, arrow eyes on boost | none |
| Schnitzel-Sue (pig) | `schnitzel_sue` | tail whirls in drift, mud bath on podium | +2 % grip on mud |
| Opa Hubert (farmer) | `opa_hubert` | constant horn, speech bubbles on overtake, naps when leading | none |
| Captain Kiesel (quarry giant) | `captain_kiesel` | pebbles crumble on hit and are collected again | none |
| Mia Matschbaum (ranger) | `mia_matschbaum` | squirrel throws nuts, pulls kart free when stuck | none |

## 2. Vehicles

Six vehicles (the default plus five new ones), all grounded in real rally and off-road machines. Stats are `KartStats` values in `data/karts/`; the kart builder (progression thread) combines parts of these. The extra fields (`vehicle_class`, `wheel_count`, `lean_max_deg`, `ground_clearance`, `off_road_resistance`, `knockback_multiplier`) are data hooks that the physics will consume later; `KartPhysics` ignores them for now.

| Vehicle (EN / DE) | Resource | Class | Speed | Accel | Mass | Handling | Grip | Drift | Price | Character |
|---|---|---|---|---|---|---|---|---|---|---|
| Mud Runner / Matsch-Flitzer | `kart_default` | kart | 38 | 18 | 1.0 | 1.0 | 1.0 | 1.0 | 0 | Balanced all-rounder rally kart. |
| Mud Crab / Matsch-Krabbe | `kart_quad` | quad | 34 | 20 | 0.9 | 1.0 | 1.35 | 0.8 | 300 | ATV: wide tyres, best traction in mud and snow, slow and stable. |
| Dune Hopper / Dünen-Hüpfer | `kart_buggy` | buggy | 42 | 22 | 0.8 | 1.15 | 0.9 | 1.2 | 300 | Light sand buggy with long-travel suspension: quick, good over jumps and sand, a bit loose. |
| Dirt Hornet / Dreck-Hornisse | `kart_bike` | bike | 41 | 24 | 0.55 | 1.6 | 0.85 | 1.4 | 600 | Enduro motorbike: lightest, sharpest steering, fastest drift charge, but low grip and thrown around by hits. |
| Iron Bull / Eiserner Bulle | `kart_truck` | truck | 37 | 16 | 2.0 | 0.7 | 1.15 | 0.7 | 600 | Trophy truck: very heavy, high clearance, shrugs off hits, slow to accelerate and turn. |
| Gravel Fury / Schotter-Furie | `kart_coupe` | coupe | 45 | 15 | 1.15 | 0.85 | 0.85 | 1.5 | 750 | Rear-wheel-drive gravel rally coupe: highest top speed, tail-happy, loves long asphalt and gravel. |

Extra hooks per vehicle:

| Resource | Wheels | Max lean | Ground clearance | Off-road resistance | Knock-back |
|---|---|---|---|---|---|
| `kart_default` | 4 | 0° | 0.5 m | 0.5 | x1.0 |
| `kart_quad` | 4 | 0° | 0.6 m | 0.85 | x0.9 |
| `kart_buggy` | 4 | 0° | 0.8 m | 0.6 | x1.1 |
| `kart_bike` | 2 | 35° | 0.7 m | 0.7 | x1.8 |
| `kart_truck` | 4 | 0° | 0.9 m | 0.75 | x0.5 |
| `kart_coupe` | 4 | 0° | 0.3 m | 0.25 | x0.9 |

### Balance and showcase tracks (Paradestrecken)

No vehicle is a must-buy: Gravel Fury's top speed was cut from 48 to 45 (and its grip, handling and off-road resistance lowered, price 900 to 750), so it only leads on fast, grippy surfaces and loses on loose or technical ones. Every vehicle has 2-3 showcase tracks where it is best:

| Vehicle | Showcase tracks | Why |
|---|---|---|
| Mud Runner | village, savanna | Mixed surfaces reward the all-rounder; no weak spot. |
| Mud Crab | farm, jungle, nordic | Grip 1.35 and off-road 0.85 beat mud, clay, water and packed snow. |
| Dune Hopper | canyon, coast, savanna | Sand and dust plus jumps: light, long-travel suspension. |
| Dirt Hornet | city, village, harbor | Narrow, twisty lines: handling 1.6 and fastest drift charge. |
| Iron Bull | quarry, volcano, jungle | Rough ground, rocks, water and hits: clearance, mass, knock-back x0.5. |
| Gravel Fury | city, harbor, quarry | Top speed pays off on asphalt and hard gravel; weak on mud, sand, snow and in traffic. |

Design rule: a vehicle's lead on its showcase tracks is about 2-4 % lap time; on its worst surfaces it is 3-5 % behind the all-rounder.

### Motorbike physics notes (`kart_bike`)

- Two contact points: model it with the same body as the karts but add a **lean angle** (visual and physical): lean follows steering input and speed, capped at `lean_max_deg`; lean shifts the contact patch sideways, which gives the sharp turn-in.
- No lateral stability at standstill: below about 4 m/s steering is damped and the bike is held upright by a stabiliser (so it is never harder to start than a kart).
- Lower `grip` and `mass` mean it loses speed on loose surfaces earlier but wins on narrow lines (`off_road_resistance` 0.7 offsets part of that).
- `knockback_multiplier` 1.8: collisions and hits throw it about twice as far; a heavy hit can drop the rider into a short stun/recover animation instead of a flip.
- Drift is a "slide" with lean into the corner; the mini-turbo charge rate comes from `drift_boost` 1.4.
- Quad, buggy, truck and coupe need no special model; they differ through the stat table and the hooks above (e.g. buggy: suspension travel lets it land jumps without a speed penalty; truck: `ground_clearance` 0.9 makes water and rocks harmless).

## 3. Surfaces

New surface resources for the tracks (values in `data/surfaces/`, tuned relative to asphalt = 1.0):

| Id | EN / DE | Notes |
|---|---|---|

| `gravel` | Gravel / Schotter | grip 0.8, speed x0.92, accel x0.9, drag 0.4 |
| `black_sand` | Black Sand / Schwarzer Sand | grip 0.65, speed x0.78, accel x0.78, drag 1.0 |
| `cobblestone` | Cobblestone / Kopfsteinpflaster | grip 0.85, speed x0.95, accel x0.95, drag 0.2 |
| `leaves` | Wet Leaves / Nasses Laub | grip 0.55, speed x0.92, accel x0.85, drag 0.4 |
| `clay` | Clay / Lehm | grip 0.75, speed x0.85, accel x0.85, drag 0.7 |
| `dust` | Dust Track / Staubpiste | grip 0.8, speed x0.9, accel x0.9, drag 0.5 |
| `rock` | Rock / Fels | grip 0.95, speed x1.0, accel x1.0, drag 0.1 |
| `wood` | Wooden Planks / Holzplanken | grip 0.9, speed x0.97, accel x0.97, drag 0.1 |
| `packed_snow` | Packed Snow / Festgefahrener Schnee | grip 0.5, speed x1.0, accel x0.9, drag 0.1 |
| `rails` | Rails / Gleise | grip 0.6, speed x1.0, accel x1.0, drag 0.0 |
| `curb` | Curb / Kerb | grip 0.9, speed x0.95, accel x0.95, drag 0.2 |

Existing: asphalt, grass, mud, sand, ice, snow, water. Molten lava is not a surface but an out-of-bounds hazard (respawn); cooled lava fields on the volcano track use `rock`.

## 4. Tracks (12 tracks, 3 variants)

Every track brief for the artist must follow this table. `TrackData` carries `surfaces`, `twist_id`, `region`, `time_of_day` and `variant_of`. Variants reuse the base track (same layout and assets) with another time of day or weather.

| # | Track (EN / DE) | Resource | Surfaces | Twist (id) | Twist |
|---|---|---|---|---|---|
| 1 | Muddy Farm / Matschige Farm | `farm` | mud, grass, gravel | `weather_cycle` | Weather changes every lap; rain makes the track deeper and more slippery. Redesigned in M6: 1.9 km, ford on the start straight, snail hairpin with a meadow shortcut behind a hay-bale gate, esses through a corn belt, farmyard loop. |
| 2 | Volcano Rally (Iceland) / Vulkan-Rally (Island) | `volcano` | black_sand, rock, asphalt | `ash_fog_rockfall` | Fog and ash clouds cut visibility; rocks fall at fixed spots. |
| 3 | Glacier Pass (Alps) / Gletscher-Pass (Alpen) | `glacier` | snow, ice, gravel | `day_night_freeze` | Day-night cycle: at night the track freezes and ice patches grow. |
| 4 | Desert Canyon (Morocco) / Wüsten-Canyon (Marokko) | `canyon` | sand, rock, dust | `sandstorm_dunes` | Sandstorms come in waves; dunes shift the ideal line. |
| 5 | Jungle Trail (Southeast Asia) / Dschungel-Pfad (Südostasien) | `jungle` | clay, wood, water | `flash_flood` | Heavy rain fills river fords; the shortcut is only open at low water. |
| 6 | Coastal Road (Mediterranean) / Küstenstraße (Mittelmeer) | `coast` | asphalt, sand, cobblestone | `tides` | Tides: low tide opens a beach shortcut, high tide closes it. |
| 7 | Quarry / Open-pit Mine / Steinbruch / Tagebau | `quarry` | gravel, dust | `blasting_traffic` | Blasting changes the walls; excavators and dump trucks cross the track. |
| 8 | Mountain Village in Autumn / Bergdorf im Herbst | `village` | leaves, asphalt, cobblestone | `leaves_farm_traffic` | Leaves make the road slippery; tractors and hay wagons are moving obstacles. |
| 9 | Harbor City by Night / Nachtrennen Hafenstadt | `harbor` | asphalt, rails | `cranes_ferries` | Container cranes and ferries open and close paths; street lights are the only light. |
| 10 | Scandinavian Winter Forest / Skandinavischer Winterwald | `nordic` | packed_snow, ice | `aurora_moose_drifts` | Northern lights, moose crossing, snow drifts build up over the laps. |
| 11 | Savanna (Safari Rally) / Savanne (Safari-Rally) | `savanna` | clay, sand, grass | `season_cycle_herds` | Dry season and rainy season alternate; animal herds cross the track. |
| 12 | City Centre Circuit / Stadtkern-Rennstrecke | `city` | asphalt, curb, cobblestone | `roadworks_tram` | Roadworks close different lanes every lap; a tram crosses the track. |

Variants (only used in the Night Cup):

| Resource | Base | Time of day | Difference |
|---|---|---|---|
| `city_night` | `city` | night | Same circuit at night: street lights and car lights only. |
| `quarry_floodlight` | `quarry` | night | Same mine at night under floodlight towers. |
| `village_fog` | `village` | fog | Same village in dense autumn fog (short visibility, uses the fog light item). |

The harbor track is night-only by design. Savanna is in two cups on purpose (as specified).

## 5. Cups

Points table for all cups: 15 / 12 / 10 / 8 / 6 / 4 / 2 / 1 (8 racers). Cup prices are coin prices for the progression system.

| Cup | Resource | Tracks | Price |
|---|---|---|---|
| Mud Cup / Matsch-Cup | `cup_mud` | farm, jungle, quarry, savanna | 0 |
| Ice Cup / Eis-Cup | `cup_ice` | glacier, nordic, village, volcano | 800 |
| Sun Cup / Sonnen-Cup | `cup_sun` | canyon, coast, city, savanna | 1200 |
| Night Cup / Nacht-Cup | `cup_night` | harbor, city_night, quarry_floodlight, village_fog | 1800 |

## 6. Items

Realistic and plausible; the comic part is only in the presentation. 22 item resources in `data/items/`. Rarity tiers: Common (Gewöhnlich), Rare (Selten), Epic (Episch), Legendary (Legendär). Exactly **one** legendary exists: the Chaos Dice.

Mapping of the M3 items: `mud_bomb`, `oil_slick`, `homing_rocket` (now "Signal Rocket"), `shield`, `nitro` are live and keep their ids; `leader_hunter` (flare), `water_cannon`, `magnet`, `tow_rope` keep their ids and data; `mini_tornado` was removed (not realistic, replaced by the Rockfall Cannon). `nitro` is the 1x variant, `nitro_triple` the 3x variant.

| Item (EN / DE) | Id | Category | Rarity | Uses | Status | Effect |
|---|---|---|---|---|---|---|
| Mud Bomb / Schlammbombe | `mud_bomb` | Attack | Common | 1 | live (M3) | Thrown ahead or dropped behind; splats the target's screen and adds dirt. |
| Oil Slick / Ölfleck | `oil_slick` | Attack | Common | 1 | live (M3) | Drops an oil puddle; karts driving over it lose grip and spin. |
| Tire Stack / Reifenstapel | `tire_stack` | Attack | Common | 1 | live (M5) | Stack of tyres that rolls backwards down the track and bumps karts. |
| Signal Rocket / Ziel-Rakete | `homing_rocket` | Attack | Rare | 1 | live (M3) | Rocket in flare-signal design, homes on the next kart ahead. |
| Water Cannon / Wasserkanone | `water_cannon` | Attack | Rare | 1 | live (M5) | Hose that pushes the kart ahead and washes its dirt off (weakens Mud Armor). |
| Leader Hunter Flare / Erster-Platz-Jäger | `leader_hunter` | Attack | Epic | 1 | live (M5) | Flare shell (light projectile) that hunts the 1st place kart. Never given to 1st or 2nd. |
| Rockfall Cannon / Steinschlag-Kanone | `rock_cannon` | Attack | Epic | 1 | live (M5) | Fires rocks that bounce along the track ahead and block lanes. |
| Spare Tire / Ersatzreifen | `spare_tire` | Defense | Common | 1 | live (M5) | Mounted at the rear; absorbs the next hit from behind and gives a short grip bonus. |
| Fog Light / Nebelleuchte | `fog_light` | Defense | Common | 1 | live (M5) | For 15 s ignores fog, ash and sandstorm visibility penalties. |
| Shield / Schutzschild | `shield` | Defense | Rare | 1 | live (M3) | Protective bubble that blocks exactly one hit. |
| Mud Armor / Schlamm-Panzer | `mud_armor` | Defense | Epic | 1 | live (M5) | Protection scales with current dirtiness: the dirtier, the more hits are absorbed; each absorbed hit strips dirt. |
| Turbo Nitro / Turbo-Nitro | `nitro` | Boost / Mobility | Common | 1 | live (M3) | One nitro charge (fills the nitro tank). |
| Jump Ramp / Sprungrampe | `jump_ramp` | Boost / Mobility | Common | 1 | live (M5) | Folding ramp dropped ahead: jump over obstacles and shortcuts (others can use it too). |
| Slipstream Capsule / Windschatten-Kapsel | `slipstream_capsule` | Boost / Mobility | Rare | 1 | live (M5) | 8 s: slipstream charges 3x faster and works from a wider angle. |
| Workshop Boost / Werkstatt-Boost | `workshop_boost` | Boost / Mobility | Rare | 1 | live (M5) | Cleans the kart completely; the speed boost scales with the dirt removed. |
| Turbo Nitro x3 / Turbo-Nitro x3 | `nitro_triple` | Boost / Mobility | Epic | 3 | live (M5) | Three nitro charges to spend at will. |
| Tow Rope / Abschleppseil | `tow_rope` | Boost / Mobility | Epic | 1 | live (M5) | Hooks the kart ahead and tows you for 4 s. Not given to 1st or 2nd. |
| Compass & Split Timer / Kompass/Zeitnahme | `compass` | Tactics | Common | 1 | live (M5) | 15 s: shows ideal line, gaps to the karts ahead and behind, and reveals shortcuts. |
| Magnet / Magnet | `magnet` | Tactics | Rare | 1 | live (M5) | 10 s: pulls coins and item boxes within 25 m onto your line. |
| Rear-view Reflector / Rückspiegel-Reflektor | `rear_reflector` | Tactics | Rare | 1 | live (M5) | 8 s window: reflects the next incoming projectile back at its sender. |
| Radio Call / Funkspruch | `radio_call` | Tactics | Rare (team only) | 1 | live (M5) | Team modes only: teammate gets a short boost and sees your position. Never rolled in solo modes. |
| Chaos Dice / Chaos-Würfel | `chaos_dice` | Chaos | Legendary | 1 | live (M5) | The one legendary: for 10 s a random effect hits the field: Mini Tyres (karts ahead lose speed and grip), Giant Wheels (your own huge tyres: ignore off-road, heavy, wide turns) or Inverted Controls (karts ahead steer inverted). |

### Odds by race position

The back of the field gets rarer items. Chance per rarity tier in percent (every column sums to 100; legendary starts at 4th place). Defined in `ItemData.TIER_PERCENT`.

| Tier | 1st | 2nd | 3rd | 4th | 5th | 6th | 7th | 8th |
|---|---|---|---|---|---|---|---|---|
| Common | 62 | 55 | 48 | 42 | 36 | 30 | 26 | 22 |
| Rare | 30 | 33 | 36 | 37 | 37 | 36 | 34 | 32 |
| Epic | 8 | 12 | 16 | 20 | 25 | 30 | 34 | 38 |
| Legendary | 0 | 0 | 0 | 1 | 2 | 4 | 6 | 8 |

Inside a tier every eligible item has the same share. `leader_hunter` and `tow_rope` are not eligible for 1st and 2nd place (nobody to target / nothing to tow), their share goes to the other items of that tier. The per-item numbers are stored as `position_weights` (percent) in each item resource; `ItemData.roll` picks from them with the seeded RNG (deterministic for netcode). Team-only items (`radio_call`) are skipped unless `team_mode` is set.

## 7. Open design choices (proposals, change freely)

- Who the Chaos Dice hits: the three effects are applied to the karts ahead of the user (Mini Tyres, Inverted Controls) or the user (Giant Wheels), so it helps the back of the field. The brief only said "10 seconds".
- Item category "Boost" also holds Jump Ramp, Tow Rope and Workshop Boost as "Mobility".
- Vehicle names, prices and cup prices are proposals.
