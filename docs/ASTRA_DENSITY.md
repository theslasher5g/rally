# MUD RUSH · Deko und Orientierung

[Materialien und Licht](ASTRA_LOOK.md) · [Shader-Vorschlag](ASTRA_TOON.md)

Die Stationen folgen der Hauptlinie ab Start, bei Rundkursen einschließlich des letzten Bogens zurück zum Start. Abkürzungen verändern die Stationierung nicht. Links und rechts gelten in Fahrtrichtung. Die drei Wetter- und Nachtvarianten nutzen die Spawn-Positionen ihrer Basisstrecke.

Die Tabellen beschreiben die in der GLB gesetzten Reihen. Jede Zahl ist auf 100 m normiert. Groß und mittel stehen getrennt für links und rechts, klein ist die Summe beider Seiten. Gezählt werden die neu verteilten Reihen ohne Landmarken, Gebäudegruppen, Tore, Schienen, Leiteinrichtungen und Funktionsobjekte. Die sichtbare Anzahl verändert sich mit Kurven, Verdeckung und der Sichtweite von 220 m.

* Im Band bis 5 m ab Fahrbahnrand wechseln Pflanzen, niedrige Steine und Bodendetails. Zwischen 5 und 25 m stehen zusätzlich größere Blöcke, Bäume und Landmarken. Jede Seite bekommt beide Reihen. Die Randbreite folgt dem 15 m breiten Straßenprofil mit Aufweitung an Start und Ziel.
* Die vier Zusatzmodelle heißen `verge_chips`, `verge_pool`, `verge_rut` und `verge_crack`. Kiesel sind Geometrie. Pfützen, Spuren und Risse liegen als dünne transparente Flächen 2,4 cm über dem lokalen Dreieck. Ihre Ausrichtung folgt der Flächennormalen.
* Felsdateien haben das Muster `prop_<basis>_<familie>_<form>.glb`. Die Formen sind `small`, `medium`, `large`, `slab`, `spire` und `cap`. Die Haube ist auf Glacier und Nordic Schnee, sonst Moos oder Flechten. Die Familienliste schließt Austauschmodelle ein.
* Neue Felsen haben ihren Ursprung in der Mitte der flachen Standfläche auf Y = 0. Der Spawn senkt sie um 14 % der skalierten Höhe ab. Andere neue Pflanzen und Bäume sinken um 12 %, große Bauwerke als Landmarken um 10 %. Die Platzierung nutzt die interpolierte Höhe des exportierten Geländes. Keine zweite Absenkung auf die GLB-Transforms anwenden. Schwebende, bewegliche und hängende Sonderobjekte behalten ihre eigenen Anker.
* Die Landmarken wechseln zwischen Felsnadeln, ortstypischen Motiven, bewachsenen oder verschneiten Köpfen und breiten Blöcken. Der Sollabstand ist 175 m. Die Reihe beginnt und endet etwa einen halben Abstand vom Start bzw. Ziel. An Kreuzungen und Abgründen kann die Position ausweichen. Das Feld `extras.landmark_m` am Spawn enthält die Station. Die Dateinamen in der Tabelle brauchen jeweils das Präfix `prop_<basis>_` und die Endung `.glb`.

[glacier](#glacier) · [volcano](#volcano) · [farm](#farm) · [canyon](#canyon) · [jungle](#jungle) · [coast](#coast) · [quarry](#quarry) · [village](#village) · [harbor](#harbor) · [nordic](#nordic) · [savanna](#savanna) · [city](#city) · [cave](#cave) · [funfair](#funfair) · [city_night](#city-night) · [quarry_floodlight](#quarry-floodlight) · [village_fog](#village-fog)

## glacier

**glacier** · 6600 m · Basis `glacier` · 38 Landmarken

Felsfamilien `glacier_rock`, `moraine`, `crystal`, `rock_wall`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 10–20 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 20–30 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 30–40 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 40–50 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 50–60 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 60–70 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 70–80 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 80–90 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |
| 90–100 % | 2.58 | 2.58 | 4.24 | 4.24 | 36.97 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 87 | links | 16.0 | `glacier_rock_spire` |
| 261 | rechts | 17.5 | `cable_pylon` |
| 434 | links | 10.4 | `crystal_cap` |
| 608 | rechts | 11.7 | `glacier_rock_large` |
| 782 | links | 13.0 | `crystal_spire` |
| 953 | rechts | 9.8 | `cable_pylon` |
| 1115 | links | 10.7 | `moraine_cap` |
| 1303 | rechts | 11.2 | `crystal_large` |
| 1476 | links | 10.0 | `moraine_spire` |
| 1650 | rechts | 6.3 | `cable_pylon` |
| 1824 | links | 10.9 | `glacier_rock_cap` |
| 1997 | rechts | 9.4 | `moraine_large` |
| 2171 | links | 15.9 | `glacier_rock_spire` |
| 2345 | rechts | 8.9 | `cable_pylon` |
| 2518 | links | 22.0 | `crystal_cap` |
| 2692 | rechts | 10.0 | `glacier_rock_large` |
| 2866 | links | 11.6 | `crystal_spire` |
| 3039 | rechts | 20.6 | `cable_pylon` |
| 3213 | links | 16.0 | `moraine_cap` |
| 3387 | rechts | 23.4 | `crystal_large` |
| 3561 | links | 22.3 | `moraine_spire` |
| 3734 | rechts | 8.9 | `cable_pylon` |
| 3908 | links | 18.4 | `glacier_rock_cap` |
| 4082 | rechts | 20.6 | `moraine_large` |
| 4255 | links | 16.4 | `glacier_rock_spire` |
| 4429 | rechts | 12.0 | `cable_pylon` |
| 4603 | links | 8.3 | `crystal_cap` |
| 4776 | rechts | 22.6 | `glacier_rock_large` |
| 4950 | links | 18.4 | `crystal_spire` |
| 5124 | rechts | 8.7 | `cable_pylon` |
| 5297 | links | 17.5 | `moraine_cap` |
| 5471 | rechts | 13.1 | `crystal_large` |
| 5645 | links | 8.9 | `moraine_spire` |
| 5817 | rechts | 12.2 | `cable_pylon` |
| 5992 | links | 10.9 | `glacier_rock_cap` |
| 6166 | rechts | 14.0 | `moraine_large` |
| 6339 | links | 16.7 | `glacier_rock_spire` |
| 6513 | rechts | 11.8 | `cable_pylon` |

## volcano

**volcano** · 2130 m · Basis `volcano` · 12 Landmarken

Felsfamilien `clinker`, `basalt_column`, `cinder`, `bomb`, `obsidian`, `lava_rock`, `boulder`, `rock_spire`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 10–20 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 20–30 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 30–40 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 40–50 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 50–60 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 60–70 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 70–80 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 80–90 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |
| 90–100 % | 2.82 | 2.82 | 4.23 | 4.23 | 36.62 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 82 | links | 18.1 | `clinker_spire` |
| 266 | rechts | 13.1 | `steam_vent` |
| 444 | links | 19.5 | `cinder_cap` |
| 621 | rechts | 23.6 | `bomb_large` |
| 799 | links | 11.5 | `clinker_spire` |
| 976 | rechts | 15.2 | `steam_vent` |
| 1154 | links | 17.9 | `cinder_cap` |
| 1331 | rechts | 12.0 | `bomb_large` |
| 1509 | links | 19.8 | `clinker_spire` |
| 1686 | rechts | 14.4 | `steam_vent` |
| 1864 | links | 17.1 | `cinder_cap` |
| 2041 | rechts | 7.1 | `bomb_large` |

## farm

**farm** · 1900 m · Basis `farm` · 11 Landmarken

Felsfamilien `rock_small`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 10–20 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 20–30 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 30–40 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 40–50 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 50–60 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 60–70 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 70–80 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 80–90 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |
| 90–100 % | 2.11 | 2.11 | 4.21 | 4.21 | 36.84 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 86 | links | 16.4 | `rock_small_spire` |
| 259 | rechts | 20.3 | `windmill` |
| 432 | links | 23.5 | `rock_small_cap` |
| 608 | rechts | 20.9 | `rock_small_large` |
| 780 | links | 15.3 | `rock_small_spire` |
| 960 | rechts | 22.0 | `windmill` |
| 1126 | links | 16.3 | `rock_small_cap` |
| 1301 | links | 20.2 | `rock_small_large` |
| 1464 | links | 20.7 | `rock_small_spire` |
| 1644 | rechts | 14.3 | `windmill` |
| 1814 | links | 18.8 | `rock_small_cap` |

## canyon

**canyon** · 6210 m · Basis `canyon` · 35 Landmarken

Felsfamilien `eroded_stone`, `sandstone_cairn`, `talus`, `red_mesa`, `rock_pillar`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 10–20 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 20–30 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 30–40 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 40–50 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 50–60 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 60–70 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 70–80 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 80–90 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |
| 90–100 % | 2.58 | 2.58 | 4.19 | 4.19 | 37.04 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 90 | links | 9.2 | `eroded_stone_spire` |
| 266 | rechts | 13.6 | `market_stall` |
| 444 | links | 18.2 | `talus_cap` |
| 623 | rechts | 14.9 | `red_mesa_large` |
| 798 | links | 20.6 | `sandstone_cairn_spire` |
| 978 | rechts | 10.9 | `market_stall` |
| 1153 | links | 9.6 | `red_mesa_cap` |
| 1331 | rechts | 15.1 | `eroded_stone_large` |
| 1508 | links | 15.5 | `talus_spire` |
| 1686 | rechts | 22.7 | `market_stall` |
| 1873 | links | 13.5 | `eroded_stone_cap` |
| 2040 | rechts | 15.2 | `sandstone_cairn_large` |
| 2218 | links | 23.2 | `red_mesa_spire` |
| 2395 | rechts | 16.8 | `market_stall` |
| 2573 | links | 7.8 | `sandstone_cairn_cap` |
| 2750 | rechts | 20.5 | `talus_large` |
| 2928 | links | 18.0 | `eroded_stone_spire` |
| 3108 | rechts | 13.9 | `market_stall` |
| 3282 | links | 16.8 | `talus_cap` |
| 3460 | rechts | 12.1 | `red_mesa_large` |
| 3637 | links | 10.8 | `sandstone_cairn_spire` |
| 3812 | rechts | 8.9 | `market_stall` |
| 3992 | links | 13.7 | `red_mesa_cap` |
| 4170 | rechts | 16.0 | `eroded_stone_large` |
| 4350 | links | 20.7 | `talus_spire` |
| 4524 | rechts | 7.9 | `market_stall` |
| 4702 | links | 20.3 | `eroded_stone_cap` |
| 4882 | rechts | 17.9 | `sandstone_cairn_large` |
| 5057 | links | 17.7 | `red_mesa_spire` |
| 5234 | rechts | 11.3 | `market_stall` |
| 5412 | links | 14.8 | `sandstone_cairn_cap` |
| 5592 | rechts | 9.8 | `talus_large` |
| 5766 | links | 18.6 | `eroded_stone_spire` |
| 5946 | rechts | 12.0 | `market_stall` |
| 6121 | links | 13.7 | `talus_cap` |

## jungle

**jungle** · 5970 m · Basis `jungle` · 34 Landmarken

Felsfamilien `moss_rock`, `temple_stone`, `boulder`, `moss_stack`, `ford_stones`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 10–20 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 20–30 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 30–40 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 40–50 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 50–60 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 60–70 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 70–80 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 80–90 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |
| 90–100 % | 2.68 | 2.68 | 4.19 | 4.19 | 36.85 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 20.3 | `moss_rock_spire` |
| 263 | rechts | 10.3 | `temple_ruin` |
| 439 | links | 13.8 | `boulder_cap` |
| 615 | rechts | 22.0 | `moss_stack_large` |
| 790 | links | 9.7 | `temple_stone_spire` |
| 966 | rechts | 13.1 | `temple_ruin` |
| 1141 | links | 13.7 | `moss_stack_cap` |
| 1317 | rechts | 14.7 | `moss_rock_large` |
| 1492 | links | 19.9 | `boulder_spire` |
| 1668 | rechts | 16.0 | `temple_ruin` |
| 1829 | links | 8.6 | `moss_rock_cap` |
| 2019 | rechts | 9.8 | `temple_stone_large` |
| 2195 | links | 11.4 | `moss_stack_spire` |
| 2370 | rechts | 16.3 | `temple_ruin` |
| 2546 | links | 12.0 | `temple_stone_cap` |
| 2722 | rechts | 15.8 | `boulder_large` |
| 2897 | links | 23.2 | `moss_rock_spire` |
| 3073 | rechts | 13.4 | `temple_ruin` |
| 3248 | links | 21.2 | `boulder_cap` |
| 3424 | rechts | 11.1 | `moss_stack_large` |
| 3600 | links | 18.2 | `temple_stone_spire` |
| 3775 | rechts | 21.4 | `temple_ruin` |
| 3951 | links | 18.5 | `moss_stack_cap` |
| 4126 | rechts | 22.7 | `moss_rock_large` |
| 4302 | links | 22.8 | `boulder_spire` |
| 4478 | rechts | 15.3 | `temple_ruin` |
| 4653 | links | 21.4 | `moss_rock_cap` |
| 4829 | rechts | 22.7 | `temple_stone_large` |
| 5004 | links | 13.9 | `moss_stack_spire` |
| 5180 | links | 16.3 | `temple_ruin` |
| 5355 | links | 15.0 | `temple_stone_cap` |
| 5531 | rechts | 15.9 | `boulder_large` |
| 5707 | links | 20.3 | `moss_rock_spire` |
| 5882 | rechts | 12.4 | `temple_ruin` |

## coast

**coast** · 2270 m · Basis `coast` · 13 Landmarken

Felsfamilien `limestone`, `beach_rock`, `reef`, `sea_stack`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 10–20 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 20–30 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 30–40 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 40–50 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 50–60 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 60–70 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 70–80 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 80–90 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 90–100 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 91 | links | 14.0 | `limestone_spire` |
| 262 | rechts | 20.6 | `lighthouse` |
| 437 | links | 15.9 | `reef_cap` |
| 608 | rechts | 21.3 | `sea_stack_large` |
| 786 | links | 12.0 | `beach_rock_spire` |
| 960 | rechts | 7.7 | `lighthouse` |
| 1141 | links | 19.1 | `sea_stack_cap` |
| 1310 | rechts | 8.8 | `limestone_large` |
| 1484 | links | 12.1 | `reef_spire` |
| 1659 | rechts | 22.1 | `lighthouse` |
| 1833 | links | 9.7 | `limestone_cap` |
| 2008 | rechts | 14.5 | `beach_rock_large` |
| 2183 | links | 21.2 | `sea_stack_spire` |

## quarry

**quarry** · 2450 m · Basis `quarry` · 14 Landmarken

Felsfamilien `shale`, `flint`, `slag`, `scree`, `rock_wall`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 10–20 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 20–30 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 30–40 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 40–50 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 50–60 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 60–70 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 70–80 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 80–90 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 90–100 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 22.7 | `shale_spire` |
| 262 | rechts | 20.7 | `floodlight_tower` |
| 438 | links | 8.0 | `slag_cap` |
| 612 | rechts | 13.4 | `scree_large` |
| 788 | links | 17.5 | `flint_spire` |
| 962 | rechts | 12.6 | `floodlight_tower` |
| 1138 | links | 23.1 | `scree_cap` |
| 1312 | rechts | 17.1 | `shale_large` |
| 1488 | links | 11.8 | `slag_spire` |
| 1662 | rechts | 9.3 | `floodlight_tower` |
| 1838 | links | 16.1 | `shale_cap` |
| 2012 | rechts | 15.1 | `flint_large` |
| 2188 | links | 6.5 | `scree_spire` |
| 2362 | rechts | 10.3 | `floodlight_tower` |

## village

**village** · 2090 m · Basis `village` · 12 Landmarken

Felsfamilien `moss_rock`, `limestone`, `granite`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 10–20 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 20–30 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 30–40 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 40–50 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 50–60 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 60–70 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 70–80 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 80–90 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 90–100 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 83 | links | 7.5 | `moss_rock_spire` |
| 261 | rechts | 15.3 | `bell_tower_a` |
| 435 | links | 11.4 | `granite_cap` |
| 615 | rechts | 17.0 | `moss_rock_large` |
| 784 | links | 11.8 | `granite_spire` |
| 958 | rechts | 15.4 | `bell_tower_a` |
| 1130 | links | 16.5 | `limestone_cap` |
| 1306 | links | 16.5 | `granite_large` |
| 1480 | links | 14.9 | `limestone_spire` |
| 1655 | rechts | 9.9 | `bell_tower_a` |
| 1829 | links | 19.5 | `moss_rock_cap` |
| 2003 | rechts | 16.6 | `limestone_large` |

## harbor

**harbor** · 2400 m · Basis `harbor` · 14 Landmarken

Felsfamilien `granite`, `breakwater`, `shingle`, `slate`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 10–20 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 20–30 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 30–40 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 40–50 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 50–60 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 60–70 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 70–80 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 80–90 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |
| 90–100 % | 2.50 | 2.50 | 4.17 | 4.17 | 36.67 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 86 | links | 22.0 | `granite_spire` |
| 257 | rechts | 18.2 | `container_crane` |
| 429 | links | 16.9 | `shingle_cap` |
| 600 | rechts | 15.8 | `slate_large` |
| 768 | links | 22.8 | `breakwater_spire` |
| 943 | rechts | 17.4 | `container_crane` |
| 1114 | links | 19.0 | `slate_cap` |
| 1286 | rechts | 11.9 | `granite_large` |
| 1457 | links | 16.6 | `shingle_spire` |
| 1617 | rechts | 9.8 | `container_crane` |
| 1800 | links | 16.4 | `granite_cap` |
| 1971 | rechts | 6.8 | `breakwater_large` |
| 2143 | links | 12.4 | `slate_spire` |
| 2314 | rechts | 22.4 | `container_crane` |

## nordic

**nordic** · 2450 m · Basis `nordic` · 14 Landmarken

Felsfamilien `ice_boulder`, `ice_shard`, `frost_rock`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 10–20 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 20–30 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 30–40 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 40–50 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 50–60 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 60–70 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 70–80 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 80–90 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 90–100 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 22.6 | `ice_boulder_spire` |
| 262 | rechts | 8.8 | `sauna_hut` |
| 438 | links | 14.8 | `frost_rock_cap` |
| 612 | rechts | 6.5 | `ice_boulder_large` |
| 788 | links | 19.6 | `frost_rock_spire` |
| 962 | rechts | 9.2 | `sauna_hut` |
| 1131 | links | 8.8 | `ice_shard_cap` |
| 1312 | rechts | 11.5 | `frost_rock_large` |
| 1488 | links | 21.5 | `ice_shard_spire` |
| 1662 | rechts | 10.4 | `sauna_hut` |
| 1838 | links | 20.8 | `ice_boulder_cap` |
| 2012 | rechts | 16.3 | `ice_shard_large` |
| 2188 | links | 12.1 | `ice_boulder_spire` |
| 2362 | rechts | 17.2 | `sauna_hut` |

## savanna

**savanna** · 2110 m · Basis `savanna` · 12 Landmarken

Felsfamilien `kopje`, `shale`, `red_stone`, `termite_rock`, `rock_kopje`, `rocks`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 10–20 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 20–30 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 30–40 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 40–50 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 50–60 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 60–70 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 70–80 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 80–90 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |
| 90–100 % | 2.37 | 2.37 | 4.27 | 4.27 | 36.97 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 8.3 | `kopje_spire` |
| 264 | rechts | 7.5 | `baobab` |
| 440 | links | 11.4 | `red_stone_cap` |
| 615 | rechts | 17.9 | `termite_rock_large` |
| 791 | links | 7.1 | `shale_spire` |
| 967 | rechts | 14.4 | `baobab` |
| 1143 | links | 15.7 | `termite_rock_cap` |
| 1319 | rechts | 16.5 | `kopje_large` |
| 1495 | links | 9.2 | `red_stone_spire` |
| 1670 | rechts | 17.1 | `baobab` |
| 1849 | links | 15.3 | `kopje_cap` |
| 2022 | rechts | 13.4 | `shale_large` |

## city

**city** · 2450 m · Basis `city` · 14 Landmarken

Felsfamilien `granite`, `pebble_group`, `marble`, `slate`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 10–20 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 20–30 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 30–40 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 40–50 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 50–60 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 60–70 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 70–80 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 80–90 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 90–100 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 12.6 | `granite_spire` |
| 276 | rechts | 23.2 | `clock_tower_a` |
| 438 | links | 18.7 | `marble_cap` |
| 612 | rechts | 17.6 | `slate_large` |
| 788 | links | 8.4 | `pebble_group_spire` |
| 962 | rechts | 19.8 | `clock_tower_a` |
| 1138 | links | 14.6 | `slate_cap` |
| 1312 | rechts | 20.0 | `granite_large` |
| 1488 | links | 13.2 | `marble_spire` |
| 1659 | rechts | 16.9 | `clock_tower_a` |
| 1841 | links | 18.6 | `granite_cap` |
| 2012 | rechts | 14.5 | `pebble_group_large` |
| 2188 | links | 12.8 | `slate_spire` |
| 2378 | rechts | 16.2 | `clock_tower_a` |

## cave

**cave** · 2270 m · Basis `cave` · 13 Landmarken

Felsfamilien `calcite`, `quartz`, `cavern_stone`, `slate`, `geode`, `crystal`, `stalagmite`, `stone`, `rubble`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 10–20 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 20–30 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 30–40 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 40–50 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 50–60 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 60–70 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 70–80 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 80–90 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |
| 90–100 % | 2.64 | 2.64 | 4.41 | 4.41 | 37.00 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 97 | links | 14.7 | `calcite_spire` |
| 262 | rechts | 22.7 | `geode_a` |
| 437 | links | 21.6 | `cavern_stone_cap` |
| 614 | rechts | 19.7 | `slate_large` |
| 786 | links | 22.4 | `quartz_spire` |
| 960 | rechts | 19.4 | `geode_a` |
| 1136 | links | 9.9 | `slate_cap` |
| 1310 | rechts | 8.9 | `calcite_large` |
| 1484 | links | 11.0 | `cavern_stone_spire` |
| 1659 | rechts | 13.8 | `geode_a` |
| 1833 | links | 11.3 | `calcite_cap` |
| 2008 | rechts | 17.2 | `quartz_large` |
| 2183 | links | 15.1 | `slate_spire` |

## funfair

**funfair** · 2370 m · Basis `funfair` · 14 Landmarken

Felsfamilien `granite`, `pebble_group`, `marble`, `slate`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 10–20 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 20–30 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 30–40 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 40–50 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 50–60 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 60–70 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 70–80 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 80–90 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |
| 90–100 % | 2.53 | 2.53 | 4.22 | 4.22 | 37.13 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 82 | links | 15.8 | `granite_spire` |
| 254 | rechts | 8.3 | `tent_a` |
| 423 | links | 19.5 | `marble_cap` |
| 598 | rechts | 6.2 | `slate_large` |
| 767 | links | 7.0 | `pebble_group_spire` |
| 931 | rechts | 12.9 | `tent_a` |
| 1100 | links | 11.6 | `slate_cap` |
| 1270 | rechts | 13.6 | `granite_large` |
| 1438 | links | 20.9 | `marble_spire` |
| 1608 | rechts | 14.5 | `tent_a` |
| 1772 | links | 7.8 | `granite_cap` |
| 1947 | rechts | 14.4 | `pebble_group_large` |
| 2116 | links | 20.4 | `slate_spire` |
| 2281 | rechts | 15.4 | `tent_a` |

## city-night

**city_night** · 2450 m · Basis `city` · 14 Landmarken

Felsfamilien `granite`, `pebble_group`, `marble`, `slate`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 10–20 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 20–30 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 30–40 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 40–50 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 50–60 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 60–70 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 70–80 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 80–90 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 90–100 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 12.6 | `granite_spire` |
| 276 | rechts | 23.2 | `clock_tower_a` |
| 438 | links | 18.7 | `marble_cap` |
| 612 | rechts | 17.6 | `slate_large` |
| 788 | links | 8.4 | `pebble_group_spire` |
| 962 | rechts | 19.8 | `clock_tower_a` |
| 1138 | links | 14.6 | `slate_cap` |
| 1312 | rechts | 20.0 | `granite_large` |
| 1488 | links | 13.2 | `marble_spire` |
| 1659 | rechts | 16.9 | `clock_tower_a` |
| 1841 | links | 18.6 | `granite_cap` |
| 2012 | rechts | 14.5 | `pebble_group_large` |
| 2188 | links | 12.8 | `slate_spire` |
| 2378 | rechts | 16.2 | `clock_tower_a` |

## quarry-floodlight

**quarry_floodlight** · 2450 m · Basis `quarry` · 14 Landmarken

Felsfamilien `shale`, `flint`, `slag`, `scree`, `rock_wall`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 10–20 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 20–30 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 30–40 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 40–50 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 50–60 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 60–70 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 70–80 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 80–90 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |
| 90–100 % | 2.45 | 2.45 | 4.08 | 4.08 | 36.73 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 88 | links | 22.7 | `shale_spire` |
| 262 | rechts | 20.7 | `floodlight_tower` |
| 438 | links | 8.0 | `slag_cap` |
| 612 | rechts | 13.4 | `scree_large` |
| 788 | links | 17.5 | `flint_spire` |
| 962 | rechts | 12.6 | `floodlight_tower` |
| 1138 | links | 23.1 | `scree_cap` |
| 1312 | rechts | 17.1 | `shale_large` |
| 1488 | links | 11.8 | `slag_spire` |
| 1662 | rechts | 9.3 | `floodlight_tower` |
| 1838 | links | 16.1 | `shale_cap` |
| 2012 | rechts | 15.1 | `flint_large` |
| 2188 | links | 6.5 | `scree_spire` |
| 2362 | rechts | 10.3 | `floodlight_tower` |

## village-fog

**village_fog** · 2090 m · Basis `village` · 12 Landmarken

Felsfamilien `moss_rock`, `limestone`, `granite`

| Abschnitt | Groß L | Groß R | Mittel L | Mittel R | Klein gesamt |
|:--|--:|--:|--:|--:|--:|
| 0–10 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 10–20 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 20–30 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 30–40 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 40–50 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 50–60 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 60–70 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 70–80 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 80–90 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |
| 90–100 % | 2.39 | 2.39 | 4.31 | 4.31 | 37.32 |

| Station (m) | Seite | Abstand vom Rand (m) | Motiv |
|--:|:--|--:|:--|
| 83 | links | 7.5 | `moss_rock_spire` |
| 261 | rechts | 15.3 | `bell_tower_a` |
| 435 | links | 11.4 | `granite_cap` |
| 615 | rechts | 17.0 | `moss_rock_large` |
| 784 | links | 11.8 | `granite_spire` |
| 958 | rechts | 15.4 | `bell_tower_a` |
| 1130 | links | 16.5 | `limestone_cap` |
| 1306 | links | 16.5 | `granite_large` |
| 1480 | links | 14.9 | `limestone_spire` |
| 1655 | rechts | 9.9 | `bell_tower_a` |
| 1829 | links | 19.5 | `moss_rock_cap` |
| 2003 | rechts | 16.6 | `limestone_large` |
