# MUD RUSH: game design canon

**Binding reference.** Content here comes from the project owner's design canon. Resources in `data/` must match it; change this file together with the data. 18 items are live (item pool reworked in the comeback pass) (`ItemPool.ACTIVE_IDS`). Timed effects live in `ItemStatus` (`KartBody.fx`); thrown objects are `ItemProjectile` subclasses.

## 1. Drivers: cosmetic, tiny optional passive

Drivers (`DriverData`) are cosmetic: model, portrait, icon, voice set, horn, win pose, gags. All drivers are free from the start. Performance (speed, accel, weight, handling, grip) comes from the **vehicle** (`KartStats`). Gags are visual/audio only (`DriverGags`, local, never networked, no effect on physics, items or position).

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

| Vehicle (EN / DE) | Resource | Class | Speed | Accel | Mass | Handling | Grip | Drift | Unlock | Character |
|---|---|---|---|---|---|---|---|---|---|---|
| Mud Runner / Matsch-Flitzer | `kart_default` | kart | 38 | 18 | 1.0 | 1.0 | 1.0 | 1.0 | free | Balanced all-rounder rally kart. |
| Mud Crab / Matsch-Krabbe | `kart_quad` | quad | 34 | 20 | 0.9 | 1.0 | 1.35 | 0.8 | Gold in Mud Cup | ATV: wide tyres, best traction in mud and snow, slow and stable. |
| Dune Hopper / Dünen-Hüpfer | `kart_buggy` | buggy | 42 | 22 | 0.8 | 1.15 | 0.9 | 1.2 | free | Light sand buggy with long-travel suspension: quick, good over jumps and sand, a bit loose. |
| Dirt Hornet / Dreck-Hornisse | `kart_bike` | bike | 41 | 24 | 0.55 | 1.6 | 0.85 | 1.4 | free | Enduro motorbike: lightest, sharpest steering, fastest drift charge, but low grip and thrown around by hits. |
| Iron Bull / Eiserner Bulle | `kart_truck` | truck | 37 | 16 | 2.0 | 0.7 | 1.15 | 0.7 | Gold in Ice Cup | Trophy truck: very heavy, high clearance, shrugs off hits, slow to accelerate and turn. |
| Gravel Fury / Schotter-Furie | `kart_coupe` | coupe | 45 | 15 | 1.15 | 0.85 | 0.85 | 1.5 | Gold in Sun Cup | Rear-wheel-drive gravel rally coupe: highest top speed, tail-happy, loves long asphalt and gravel. |

Extra hooks per vehicle:

| Resource | Wheels | Max lean | Ground clearance | Off-road resistance | Knock-back |
|---|---|---|---|---|---|
| `kart_default` | 4 | 0° | 0.5 m | 0.5 | x1.0 |
| `kart_quad` | free | 0° | 0.6 m | 0.85 | x0.9 |
| `kart_buggy` | Gold in Mud Cup | 0° | 0.8 m | 0.6 | x1.1 |
| `kart_bike` | free | 35° | 0.7 m | 0.7 | x1.8 |
| `kart_truck` | free | 0° | 0.9 m | 0.75 | x0.5 |
| `kart_coupe` | Gold in Ice Cup | 0° | 0.3 m | 0.25 | x0.9 |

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

## 4. Tracks (14 tracks, 3 variants)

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
| 13 | Crystal Cave / Kristallhöhle | `cave` | rock, dust, water, clay | `cave_collapse` | Night Cup only. Parts of the cave collapse during the race (two geometry states), bridges over shafts break; chasms respawn the kart. Light only from light shafts and crystals. |
| 14 | Funfair by Night / Nacht-Jahrmarkt | `funfair` | asphalt, wood, cobblestone | `rides_lightshow` | Night Cup only. Carousels, ferris wheel and roller-coaster rails move through the track and open or close lanes; the light show blinds periodically and reveals a shortcut. |

Variants (`city_night` is in the Night Cup; `quarry_floodlight` and `village_fog` are reserved for challenges and season events):

| Resource | Base | Time of day | Difference |
|---|---|---|---|
| `city_night` | `city` | night | Same circuit at night: street lights and car lights only. |
| `quarry_floodlight` | `quarry` | night | Same mine at night under floodlight towers. |
| `village_fog` | `village` | fog | Same village in dense autumn fog (short visibility, uses the fog light item). Not in a cup since the Night Cup rework; reserved for daily challenges and season events. |

The harbor, cave and funfair tracks are night-only by design. Savanna is in two cups on purpose (as specified).

## 5. Cups

Points table for all cups: 15 / 12 / 10 / 8 / 6 / 4 / 2 / 1 (8 racers). Nothing here is bought with coins: the final Grand Prix rank gives a trophy (1st gold, 2nd silver, 3rd bronze). All four cups are open from the start; gold unlocks the cup's vehicle. Coins only buy cosmetics and parts (garage). Free from the start: all drivers, Mud Runner, Dune Hopper (buggy) and Dirt Hornet (bike).

| Cup | Resource | Tracks | Open | Gold trophy gives |
|---|---|---|---|---|
| Mud Cup / Matsch-Cup | `cup_mud` | farm, jungle, quarry, savanna | from start | Mud Crab (quad) |
| Ice Cup / Eis-Cup | `cup_ice` | glacier, nordic, village, volcano | from start | Iron Bull (truck) |
| Sun Cup / Sonnen-Cup | `cup_sun` | canyon, coast, city, savanna | from start | Gravel Fury (coupe) |
| Night Cup / Nacht-Cup | `cup_night` | harbor, cave, funfair, city_night | from start | trophy only |

## 6. Items

Realistic and plausible; the comic part is only in the presentation. 19 item resources in `data/items/` (18 in solo modes, `radio_call` is team-only). Rarity tiers: Common (Gewöhnlich), Rare (Selten), Epic (Episch), Legendary (Legendär). Exactly **one** legendary exists: the Chaos Dice.

Pool rework (item-pool pass): the 22 items were cut to 14 clearly different core items plus 3 crazy comic items and the Chaos Dice. Removed as too similar: `oil_slick` (trap, same job as Tire Stack), `spare_tire` (= Shield), `fog_light`, `compass`, `slipstream_capsule` and `nitro_triple` (= Nitro variants), `magnet`, `rear_reflector` (replaced by the Air Horn). The Oil Slick projectile class stays only so projectile packet ids do not shift.

| Item (EN / DE) | Id | Category | Rarity | Effect |
|---|---|---|---|---|
| Mud Bomb / Schlammbombe | `mud_bomb` | Attack | Common | Thrown ahead or dropped behind; splats the target's screen and adds dirt. |
| Tire Stack / Reifenstapel | `tire_stack` | Attack | Common | Tyres that roll backwards down the track and bump karts. |
| Turbo Nitro / Turbo-Nitro | `nitro` | Boost | Common | One nitro charge. |
| Jump Ramp / Sprungrampe | `jump_ramp` | Boost | Common | Folding ramp dropped ahead (shortcuts, others can use it). |
| Shield / Schutzschild | `shield` | Defense | Common | Bubble that blocks exactly one hit. |
| **Air Horn / Signalhorn** | `air_horn` | Defense | Common (more likely in front) | Sound wave shoots down every projectile within 24 m, including the Mud Comet, plus a tiny boost. The leader's answer to attacks. |
| Signal Rocket / Ziel-Rakete | `homing_rocket` | Attack | Rare | Homes on the next kart ahead. |
| Water Cannon / Wasserkanone | `water_cannon` | Attack | Rare | Pushes the kart ahead and washes its dirt off. |
| Workshop Boost / Werkstatt-Boost | `workshop_boost` | Boost | Rare | Cleans the kart; boost scales with the dirt removed. |
| Mud Armor / Schlamm-Panzer | `mud_armor` | Defense | Rare | Absorbs 1 (clean) to 4 (caked) hits. |
| **Disco Ball / Disco-Kugel** | `disco_ball` | Chaos (crazy) | Rare | Karts within 45 m steer inverted for 4 s; you get a small boost. |
| Radio Call / Funkspruch | `radio_call` | Tactics | Rare (team only) | Teammates get a boost and see your ping. |
| Leader Hunter Flare / Erster-Platz-Jäger | `leader_hunter` | Attack | Epic | Fast flare that hunts 1st place. Not for 1st/2nd. |
| Rockfall Cannon / Steinschlag-Kanone | `rock_cannon` | Attack | Epic | Rocks bounce along the track and block lanes. |
| Tow Rope / Abschleppseil | `tow_rope` | Boost | Epic | Tows you behind the kart ahead for 4 s. Not for 1st/2nd. |
| **Mud Comet / Schlamm-Komet** | `mud_comet` | Attack (comeback) | Epic, 4th place and back | The "blue shell" moment: flies over walls, cannot be reflected, always hunts 1st place, 2.2 s spin + full dirt, splash (9 m) hits karts next to the leader. The victim gets a `comet_warning` effect. Counters: Shield, Mud Armor (absorb hits), Air Horn (shoots it down). |
| **Shrink Ray / Schrumpfstrahl** | `shrink_ray` | Chaos (crazy) | Epic | The kart ahead (2nd place if you lead) gets Mini Tyres for 7 s. |
| **Monster Wheels / Monster-Reifen** | `monster_wheels` | Chaos (crazy) | Epic | 7 s Giant Wheels: ignore off-road, heavy, wide turns. |
| Chaos Dice / Chaos-Würfel | `chaos_dice` | Chaos | Legendary, 4th place and back | The one legendary, now a real highlight (announced with a `chaos_show` effect and a BOOM popup). One of 5 effects: Shrink Party (karts ahead mini + inverted), Giant Rush (giant wheels + big boost), Mud Storm (everybody else caked in mud and slowed), Comet Rain (two Mud Comets on the karts ahead), Jackpot (huge boost + giant wheels, everybody else inverted 3 s). |

### Odds by race position (item balance pass)

Odds are percent per race position and are stored as `position_weights` in each item resource (every position sums to 100; `ItemData.roll` uses the seeded RNG, deterministic for netcode). Team-only items (`radio_call`) are skipped unless `team_mode` is set. Rows are rounded, 1st..8th place:

- **Front (1st-3rd):** defense and traps dominate: Air Horn, Shield, Mud Bomb, Tire Stack, Mud Armor.
- **Middle:** attacks (Homing Rocket, Rock Cannon, Water Cannon) and Nitro / Workshop Boost.
- **Back (5th-8th):** more speed and comeback items: Nitro, **Triple Nitro**, **Rally Rocket**, Tow Rope, Leader Hunter, Mud Comet, Monster Wheels, Chaos Dice. Tow Rope range was raised to 160 m so it works reliably.
- Not eligible for 1st/2nd: Tow Rope, Leader Hunter, Triple Nitro (3rd+), Rally Rocket and Mud Comet (4th/5th+).

New items: **Triple Nitro** (`triple_nitro`, boost: three 1.4 s boosts 1.5 s apart), **Rally Rocket** (`rally_rocket`, boost/comeback like Bullet Bill: 4.5 s of AI-flown, invulnerable rocket flight at boost speed, only 5th place and back), **Mud Wave** (`mud_wave`, attack: wall of mud in a cone, 28 m ahead, slows and dirties every kart hit). Air Horn now also rattles (slows 22 %) karts within 16 m so it is more than a defence.

### Fairness and race tension

- **Difficulty** is picked in the mode menu (offline, stored as `gameplay/bot_level`): easy / normal / hard. Coins for the place and XP scale 0.8 / 1.0 / 1.3.
- **Field:** every race deals the bots a skill from rival (+1) to backmarker (-1), in a Grand Prix the same for all races. Each bot aims for its own gap to the nearest human (`BotDriver.PROFILES.gap`) and gets a few percent more or less pace (`catch`, `ease`). Bots behind get half the help in the last tenth of the race. The option "rubberbanding" turns this off offline.
- **Item boxes:** from 3rd place on the table row shifts with the real gap to the leader (35 / 140 / 260 m). No item twice in a row; Mud Comet, Chaos Dice, Rally Rocket and Leader Hunter have a minimum gap between two of a kind (`STRONG_ITEM_GAP`).
- **Mercy:** bots do not aim at a human who was hit moments ago (8 / 5 / 2 s).
- **Targets:** items only aim at karts still in the race and never at team mates. Homing Rocket and Leader Hunter follow the road, the Mud Comet flies over everybody except its target. Shields also stop Shrink Ray, Disco Ball and Water Cannon.
- **End of the race:** 12 s after the last human finishes the race is closed; bots still driving keep their order.
- **Battle:** unarmed bots fetch an item first. Capture the flag: a draw goes into 60 s of sudden death. Ties are broken by hits on others.

## 7. Open design choices (proposals, change freely)

- Who the Chaos Dice hits: the three effects are applied to the karts ahead of the user (Mini Tyres, Inverted Controls) or the user (Giant Wheels), so it helps the back of the field. The brief only said "10 seconds".
- Item category "Boost" also holds Jump Ramp, Tow Rope and Workshop Boost as "Mobility".
- Vehicle names are proposals.


## Twist randomisation
Lap levels (strength and order) and the assignment of the three level groups of blockers are derived from the race seed, so every race plays differently while host and clients stay in sync. Lap 1 is always the base state. Tracks should offer 2-3 shortcuts and 9+ twist spots (see `mudrush/chatgpt_track_addon_abkuerzungen_twist_varianten.md`).
