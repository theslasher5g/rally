# MUD RUSH · Licht und Oberflächen

[Glacier aus Fahrersicht](../assets/tracks/glacier/track_glacier_driver_view.png) · [Dichte und Landmarken](ASTRA_DENSITY.md) · [Alle GLB-Materialien](astra_materials.csv) · [Lichtpositionen](astra_lights.csv) · [Shader-Vorschlag](ASTRA_TOON.md)

![Gletscherpass mit Kart](../assets/tracks/glacier/track_glacier_driver_view.png)

Ziel ist breites, weiches Licht mit gut lesbaren Farbflächen und gerichteten Glanzlichtern. Auf Glacier kommt der stärkste Kontrast vom Wechsel zwischen den zerkratzten Eisplatten und den Schneerändern. Firn, Schmelzschlamm und nasser Fels markieren den Weg ins Tal.

## Dateien und Verwendung

Im Folgenden steht `<id>` für die gespielte Variante und `<basis>` für das Verzeichnis mit der Geometrie. Die Tabelle weiter unten ordnet beides zu. Die Pfade beginnen unter `assets/tracks/`.

| Ressource | Pfad | Format |
|---|---|---|
| Fahreransicht | `<id>/track_<id>_driver_view.png` | 1920 × 1080 |
| Himmelslicht | `<id>/skybox_<id>.png` | Equirektangulär, sRGB |
| Streckenmodell | `<basis>/track_<basis>.glb` | Meter, +Y oben, −Z vorwärts |
| Allgemeines Material | `common/<material>_{albedo,normal,roughness,metallic,ao}.png` | 1024², kachelbar |
| Boden | `<basis>/<basis>_terrain_<name>_{albedo,normal,orm,blend}.png` | 1024², kachelbar |
| Bergwand | `<basis>/<basis>_cliff_<name>_{albedo,normal,orm}.png` | 1024², kachelbar |
| Großflächige Tönung | `<basis>/<basis>_macro.png` | 2048², RGB, kachelbar |
| Draufsicht | `<basis>/<basis>_splat.png` | 2048², RGBA, flächentreu im angegebenen XZ-Rechteck |

Nur die Farbtexturen und Himmelsbilder als sRGB importieren. Normalen sind OpenGL (+Y). ORM ist linear mit AO in Rot, Roughness in Grün und Metallic in Blau. Blend-Masken und Splat-Gewichte als Daten lesen. Für die Splat-Map Alpha weder vormultiplizieren noch als Transparenz behandeln. In Godot `Fix Alpha Border` deaktivieren und verlustfrei importieren. Schwarz oder transparent erscheinende Bereiche in einem Bildbetrachter können volle Gewichte in den RGB-Kanälen enthalten.

## Materialwerte und Reflexionen

Die neun Einzelsets sind die Palette für den Shader. Die Werte sind die Zentren der Roughness-Verteilung vor 8-Bit-Quantisierung und Begrenzung. Eine Map mit diesen Werten bekommt den Faktor 1. Ohne Textur gilt der Tabellenwert. Alle Materialien reflektieren mit Verstärkung 1. Die letzte Spalte beschreibt, welcher Teil der Szene dabei besonders gut erkennbar ist.

| Materialname | Grundfarbe sRGB | Roughness | Metallic | Specular | Reflexionsbild |
|---|---|---:|---:|---:|---|
| ground | #b08655 | 0.510 | 0 | 0.50 | breit gestreutes Himmelslicht am Horizont |
| ice | #83cfe4 | 0.135 | 0 | 0.50 | Wolken, Felsränder, Kart und Leitplanken |
| snow | #e3f4f9 | 0.610 | 0 | 0.50 | weiche Lichtflächen, breite Sonnenspitze |
| rock | #6b6381 | 0.420 | 0 | 0.50 | Himmel oben, Gelände an den Seiten |
| mud | #8c4827 | 0.280 | 0 | 0.50 | helle Himmelsstreifen in Vertiefungen |
| wood | #ba6c38 | 0.440 | 0 | 0.50 | gebrochene Umgebung entlang der Maserung |
| metal | #b9c8d0 | 0.230 | 1 | 0.50 | farbige Spiegelung von Boden, Himmel und Nachbarobjekten |
| paint | #fa5321 | 0.180 | 0 | 0.50 | helle Wolkenbögen und Streckenrand im Lack |
| water | #279bae | 0.085 | 0 | 0.50 | Himmel und Ufer, in Wellen aufgebrochen |

**Exakte Render-Materialien.** [Die CSV](astra_materials.csv) führt die verwendeten Mesh-Materialien je GLB mit Index, Namen, Faktoren, ORM-Quelle und Normalstärke auf. Die Varianten verwenden dieselben Materialien wie ihre Basismodelle. In glTF multipliziert der jeweilige Faktor den Texturkanal. Ein leerer ORM-Eintrag bedeutet konstante Faktoren. Beispiel für das Eis auf Glacier ist `1 × glacier_terrain_ice_orm.g`. Der Metallfaktor beträgt hier 0. Für die neuen Gelände- und Wandmaterialien gilt Normalstärke 0.68. Die einzelnen allgemeinen Sets sind zusätzliche Shader-Quellen. Die vorhandenen Modelle behalten ihre eigenen Atlanten.

Beim Kart `rally_enamel_and_hardware` bleiben die ortsabhängigen Roughness- und Metallwerte des ursprünglichen ORM-Atlas erhalten. Für die Aufnahme kommt im Principled BSDF bei Roughness unter 0.39 ein Klarlack mit Gewicht 0.36, Coat Roughness 0.115 und IOR 1.5 darüber. Dieser Zusatz betrifft die Aufnahme und ist nicht ins Kart-GLB geschrieben.

**Reflexionsmodell.** Cycles verfolgt Strahlen in die echte Szene und anschließend zur Skybox. Dadurch sind auch Gegenstände außerhalb des Bildausschnitts sichtbar. Die Skybox ist ein normales PNG mit begrenztem Dynamikumfang. Es gibt keine separate Spiegelkamera, keine SSR und keine künstliche Spiegeltextur im Render. Der Sky-Strength-Wert bestimmt zugleich den indirekten Lichteinfall und die Intensität des reflektierten Himmels. Der Principled BSDF verwendet die Fresnel-Antwort seiner Mikrofacetten. Für die Übertragung nach Godot eignet sich Schlick mit `F0 = mix(vec3(0.04), albedo_linear, metallic)` und `F = F0 + (1 − F0) × (1 − cos θ)^5`. Ein Dielektrikum mit IOR 1.5 und Specular 0.5 reflektiert frontal rund 4 %. Beim streifenden Blick steigt der Anteil gegen 100 %. Metall übernimmt die lineare Grundfarbe als F0. Roughness streut den Reflex.

## Licht und Kamera pro Strecke

Die Tabelle gibt die Einstellungen für die Fahreransichten an. Die Lichtfarben sind lineare RGB-Werte. Die Richtung der einfallenden Sonnenstrahlen ist in Blender `normalize(0.68, 0.47, −0.76)`, im Godot-Koordinatensystem `normalize(0.68, −0.76, −0.47)`. Eine Sonne, Winkel 0.24 rad (13.75°), weiche Schatten. Stärke 0 schaltet den direkten Beitrag aus. Die Weltbeleuchtung umschließt die gesamte Szene, ohne zusätzliche Flächenlichter. Ihr hoher Anteil hebt die Schatten an. Der breite Sonnenwinkel macht die Übergänge weich.

| Strecke | Sonne W/m² | Sonne RGB | Sky-Strength | EV | Punktlichter | Nebel |
|---|---:|---|---:|---:|---:|---|
| glacier | 2.15 | 0.94, 0.97, 1 | 1.50 | +0.15 | 0 | aus |
| volcano | 2.6 | 1, 0.78, 0.58 | 1.40 | +0.10 | 0 | aus |
| farm | 2.45 | 1, 0.9, 0.74 | 1.48 | +0.10 | 0 | aus |
| canyon | 2.5 | 1, 0.84, 0.65 | 1.46 | +0.10 | 0 | aus |
| jungle | 2.23 | 1, 0.91, 0.77 | 1.51 | +0.12 | 0 | aus |
| coast | 2.52 | 1, 0.93, 0.84 | 1.50 | +0.09 | 0 | aus |
| quarry | 2.32 | 1, 0.84, 0.66 | 1.46 | +0.13 | 0 | aus |
| village | 2.22 | 1, 0.86, 0.66 | 1.50 | +0.14 | 0 | aus |
| harbor | 0 | 1, 0.86, 0.66 | 1.12 | +0.19 | 31 | aus |
| nordic | 0.76 | 0.75, 0.86, 1 | 1.26 | +0.18 | 0 | aus |
| savanna | 2.48 | 1, 0.76, 0.55 | 1.46 | +0.11 | 0 | aus |
| city | 2.42 | 1, 0.92, 0.87 | 1.48 | +0.12 | 0 | aus |
| cave | 0 | 1, 0.86, 0.66 | 1.02 | +0.17 | 40 | aus |
| funfair | 0 | 1, 0.86, 0.66 | 0.52 | +0.17 | 40 | aus |
| city_night | 0 | 0.71, 0.82, 1 | 1.04 | +0.20 | 32 | aus |
| quarry_floodlight | 0 | 0.71, 0.82, 1 | 1.07 | +0.20 | 30 | aus |
| village_fog | 0.36 | 0.84, 0.93, 1 | 1.55 | +0.12 | 31 | `#bbd4ed`, 0.0035/m, 25–300 m |

Die jeweilige Skybox wird ohne Rotation abgetastet, außer auf Nordic mit +0.32 rad um Blender-X. [Die Punktlichtliste](astra_lights.csv) enthält Meterpositionen im Spielkoordinatensystem, lineare RGB-Farben, Leistung in Watt und Radius in Metern. Die Lampen sind für diese Aufnahme um (−1, −0.4, 0) vom GLB-Marker versetzt. Der Nebel der Dorfvariante mischt im linearen Farbraum den Bildanteil `exp(−0.0035 × clamp(Distanz − 25, 0, 275))` mit der angegebenen Nebelfarbe. Bei allen anderen Strecken sind zusätzliche Luftstreuung und Nebeldichte null.

* Cycles, Auflösung 100 %, maximal 2 Bounces, davon 1 diffus, maximal 18 transparente Durchgänge, adaptiv mit Schwelle 0.07 und mindestens 6 Samples. Glacier maximal 9, alle übrigen maximal 7. Denoising mit Open Image Denoise, RT-Farbfilter nach der Ausgabe. Keine zusätzlichen Bloom-, Vignetten- oder Kontur-Pässe. Konturstärke 0 px, Konturfarbe inaktiv.
* AgX mit `Medium Low Contrast`, Gamma 1.0, Sättigungsfaktor 1.0, sRGB-Ausgabe. Belichtung gemäß Tabelle. Die Helligkeit in Godot lässt sich mit `2^EV` annähern. Die Kurven von ACES und AgX unterscheiden sich.
* 22 mm, 36 mm Sensorbreite, Fernclip 600 m. Kart am CL-Marker, Kamera 6 m entlang der Fahrtrichtung zurück und 3 m nach oben. Ziel 16 m voraus und 5 cm höher. CL_007 als Standard, Coast CL_003, Jungle und Village CL_008, Nordic CL_009, Funfair CL_000. Varianten erben die Position. Sichtweite für Spawn-Props 220 m ab Kart. Kollisionswände sind ausgeblendet.

## Bodenmischung und Felswände

Die Namen je Kanal entsprechen den Dateinamen. Hinter jedem Namen steht die Roughness. Alle diese Oberflächen haben M = 0, S = 0.5 und Reflexionen an. Bei Glacier kommen `firn` mit 0.47 innerhalb von R und `thaw` mit 0.26 innerhalb von A hinzu. Jede Wand hat eine eigene Schichtung und Bruchstruktur.

| Strecke | Basis | R | G | B | A | Wände 1 und 2 | Minimum X,Z | Maximum X,Z |
|---|---|---|---|---|---|---|---|---|
| glacier | glacier | snow 0.61 | ice 0.135 | gravel 0.57 | mud 0.28 | gneiss 0.41, slate 0.32 | -171.00000, -1544.69934 | 1257.59448, 215.94972 |
| volcano | volcano | ash 0.66 | asphalt 0.39 | scree 0.53 | mud 0.28 | basalt 0.36, scoria 0.47 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| farm | farm | grass 0.62 | gravel 0.57 | dirt 0.54 | mud 0.28 | sandstone 0.52, shale 0.4 | -190.00000, -465.00000 | 560.00000, 310.00000 |
| canyon | canyon | sand 0.64 | dust 0.6 | gravel 0.57 | clay 0.44 | sandstone 0.52, strata 0.5 | -245.09962, -1819.38708 | 1436.04749, 215.80626 |
| jungle | jungle | moss 0.58 | clay 0.44 | roots 0.43 | mud 0.28 | basalt 0.36, strata 0.5 | -318.55563, -1436.16846 | 1359.80798, 215.93712 |
| coast | coast | sand 0.64 | asphalt 0.39 | gravel 0.57 | tide 0.27 | chalk 0.49, sandstone 0.52 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| quarry | quarry | dust 0.6 | gravel 0.57 | scree 0.53 | mud 0.28 | granite 0.38, shale 0.4 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| village | village | grass 0.62 | paving 0.38 | litter 0.56 | mud 0.28 | slate 0.32, sandstone 0.52 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| harbor | harbor | grit 0.52 | asphalt 0.39 | paving 0.38 | rain 0.19 | granite 0.38, basalt 0.36 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| nordic | nordic | snow 0.61 | ice 0.135 | gravel 0.57 | firn 0.47 | gneiss 0.41, slate 0.32 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| savanna | savanna | grass 0.62 | clay 0.44 | sand 0.64 | mud 0.28 | granite 0.38, strata 0.5 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| city | city | paving 0.38 | asphalt 0.39 | grit 0.52 | rain 0.19 | shale 0.4, granite 0.38 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| cave | cave | dust 0.6 | basalt 0.36 | scree 0.53 | thaw 0.26 | slate 0.32, geode 0.28 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| funfair | funfair | grass 0.62 | asphalt 0.39 | paving 0.38 | rain 0.19 | granite 0.38, basalt 0.36 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| city_night | city | paving 0.38 | asphalt 0.39 | grit 0.52 | rain 0.19 | shale 0.4, granite 0.38 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| quarry_floodlight | quarry | dust 0.6 | gravel 0.57 | scree 0.53 | mud 0.28 | granite 0.38, shale 0.4 | -180.00000, -518.00000 | 657.00000, 371.00000 |
| village_fog | village | grass 0.62 | paving 0.38 | litter 0.56 | mud 0.28 | slate 0.32, sandstone 0.52 | -180.00000, -518.00000 | 657.00000, 371.00000 |

1. **Draufsicht.** `uv = (world_xz − min_xz) / (max_xz − min_xz)`, oben links liegt das Minimum. U wächst nach +X, V nach +Z. An den Rändern klemmen. Die präzisen Grenzen stehen auch unter `extras.splat` im GLB. Die Gewichte sind an Übergängen mit σ = 1.65 Pixel geglättet. Die Fahrbahn liegt in der Draufsicht über dem Gelände. Bestehende Sonderbeläge wie Schienen und Holz behalten auf ihren Straßenmeshes ihr eigenes Material.
2. **Gelände.** Der Referenzwert für die relative Höhe ist die Höhe am nächstgelegenen CL-Marker. Für Weltkoordinaten in Metern sei `s = sin(0.086x + 0.16z) + 0.86 cos(0.21x − 0.07z) + 0.42 sin(0.29x − 0.19z)`. Die Grundschicht ist R. Bei `s > 1.08` gilt B. Flache Mulden unter 9° mit relativer Höhe unter 1.5 m und `s < −1.18` erhalten A. A bezeichnet je nach Klima nasses, verdichtetes oder vereistes Material. Wasserflächen und Furten bleiben separate Geometrie.
3. **Steilflächen.** Der Wechsel zur Wand beginnt auf Glacier und Nordic bei `34° + 2.6° × s`, sonst bei `29° + 2.6° × s`. Über 7.2 m über der Linie reichen bereits mehr als 11° Neigung. Die zweite Schichtung folgt ab `18 + 3s` m relativer Höhe oder über 54°. Der Schulterstreifen bleibt frei von Wandmaterialien. Beide Wände sind in der Splat-Karte der B-Familie zugeordnet. Im Mesh erhalten sie eigene UVs entlang der Wand und über die Höhe. Die Vertexfarbe hellt die oberen Lagen auf und verschiebt den Fuß ins Wärmere.
4. **Schnee.** Auf Glacier liegt der Start bei 3060 m über Meer. Über `Y = −120 + 5s`, also ungefähr 2940 m, bleibt Schnee auf Felsabsätzen mit mehr als 5 m relativer Höhe und weniger als 45° Neigung. Unter Y = −144 ersetzt Altschnee die Grundschicht bei `s > 0.1`. Unter Y = −177 entsteht zwischen 17° und 34° nasser Fels. Auf Nordic ist die Grenze `Y = 14 + 1.5s` bei weniger als 44°. In den übrigen Biomen gibt es keine permanente Schneeauflage.
5. **Weiche Übergänge.** Die GLBs weisen den Flächen direkt PBR-Materialien zu. Für weiche Übergänge im Spiel die vier Gewichte mit `max(0, w + (blend − 0.5) × 0.7 × w × (1 − w))` aufbrechen und durch ihre Summe teilen. Damit bleiben reine Bereiche stabil. Albedo im linearen Farbraum mischen und gemischte Normalen renormalisieren. Am Hang zwischen 3° unterhalb und oberhalb der jeweiligen Schwelle weich überblenden. Für die beiden Glacier-Zusatzlagen die Höhenregeln mit den Graustufenmasken kombinieren.
6. **Makrovariation.** Die gelieferte Makrotextur mit `world_xz / 190` wiederholen. R steuert die Helligkeit, G die Warm-Kalt-Verschiebung und B eine zweite gekoppelte Tönung. Im GLB übernimmt die grobe Variation bereits die Vertexfarbe. Die separaten Splat-, Blend- und Makrodateien sind Eingänge für euren Shader. Der Standardimport von glTF verdrahtet diese zusätzlichen Shader-Eingänge nicht.

## Übertragung in Godot 4

Die Aufnahmen sind Blender-Referenzen. Im Projekt bindet `GlbTrack` für `Ground_grass` und `Road_grass` das erste Material an den Bodenshader. Deshalb ist jedes Grasmaterial ein eigenes Mesh mit gleichem Oberflächenpräfix. `Road_mud` verwendet die dynamische Schlammmaske. `Water_` und `Deco_brook` verwenden den Wassershader mit Roughness 0.06 und Specular 0.9. Wetter, Wind und die wechselnden Pfützen bleiben beim Spiel.

Für Forward+ die jeweilige Skybox als Quelle für Ambient und Reflected Light verwenden. An den Kameraausschnitt gebundene Reflexe ergänzt das Projekt bereits mit SSR, 64 Schritten, Fade In 0.15, Fade Out 2.0 und Depth Tolerance 0.2. Für Offscreen-Gebäude und Ufer eignen sich lokale ReflectionProbes. Direkte Sonnenenergie und Punktlichtleistung zwischen den Renderern anhand der Referenzbilder abstimmen. Die Einheiten sind nicht eins zu eins übertragbar. Es gibt keine Änderungen an der Spielbeleuchtung oder den laufenden Shadern in diesem Asset-Paket.
