# MUD RUSH · Menübaukasten

Die Dateien unter `mockups/` zeigen zehn Layouts in 1920 × 1080. Die Texte darin sind Beispiele für Spielbeschriftungen. Die Bauteile enthalten keine Menütexte. Wortmarke und Platznummern sind eigenständige Zeichen. Für das Hauptmenü dient `ui_bg_main.png` als eigene Szene, `ui_menu_bg.png` ist der universelle Hintergrund. `results` bezeichnet die Ansicht nach dem Rennen.

| Farbe | Hex | Einsatz | Kontur bei 1080p |
|---|---|---|---|
| Tinte | #201931 | Silhouetten, Schatten | 5 px Rahmen, 3–5 px bei Icons mit 80–96 px |
| Papier | #FFF2CD | Text auf dunklem Grund, Spitzlichter | 4 px für Überschriften |
| Rallygelb | #FFCE30 | Fokus, eigene Ergebniszeile | 5 px plus zwei Keile |
| Signalrot | #F54A27 | Gedrückt, Warnung | 5 px |
| Türkis | #39DBDC | Werte und Fortschritt | 3 px |
| Lehm | #713D2D | Schlamm, warme Tiefen | 5 px |

## Montage

- Panel, Panel Dark, Panel Header, Button-Zustände, Tabs, Listen- und Ergebniszeilen, Dropdown, Tooltip und Item-Slot besitzen rundum **48 px feste Nine-Patch-Ränder**. Mittelbereiche dehnen, Ecken erhalten. Innenabstand 22 px, optische Mitte etwa 5 px oberhalb der geometrischen Mitte. Bei kleineren Zielen die gesamte fertige Box skalieren. Für Balken und Schieber 30 px links und rechts, 12 px oben und unten.
- Die Grundtexturen von Button und Panel sind hell. Das bestehende Theme multipliziert sie mit RGB (0.42, 0.30, 0.20) bzw. (0.30, 0.20, 0.13). Fokus und alle farbigen Zustände bleiben ungetönt. Fokus und aktive Tabs erhalten dunkle Schrift. Auf dunklen Flächen Papier verwenden.
- Labels mit der vorhandenen Body Bold, Überschriften mit Title. Empfohlene Zielhöhe 96–112 px, Fließtext 30–36 px, Überschriften 72–108 px. Für 720p die gesamte Bühne auf 2/3 skalieren. Menüauswahl wandert entlang der Zeilen, innerhalb einer Zeile horizontal. Fokus mit Keilen und Farbwechsel kennzeichnen.
- Die fünf Modus-Icons folgen den Einträgen von ModeMenu.MODES. Mirror ist ein zusätzlicher Schalter. Das Platzband enthält acht Zellen à 256 px, beginnend mit Platz 1 links. Die Slot-Motive sind Vorlagen für die Garage.
- Die Dateien zeigen den Gestaltungsvorschlag. Zusätzliche Zustände, Hintergrundwechsel und Mockup-Anordnung werden vom Spielteam verdrahtet.
