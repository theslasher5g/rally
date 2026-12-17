# Debug-Tools (M6-Tests)

Aktiv nur in Debug-Builds oder mit dem Startargument `--debug-tools` (nach `--`). Release-Builds
enthalten keine erreichbaren Cheats. Zustandsändernde Tools wirken nur offline oder beim Host.

| Taste | Funktion |
|---|---|
| F1 | Hilfe ein/aus |
| F2 / Shift+F2 | nächste / vorherige Strecke (lädt das Rennen neu, nur offline) |
| F3 | Debug-Overlay (FPS, Draw Calls, NetSim) |
| F4 | Free-Cam (WASD, Q/E, Shift = schnell, RMB = umsehen) |
| F5 / Shift+F5 / Strg+F5 | nächstes / vorheriges Item geben / Item löschen |
| F6 | Item-Box 15 m vor dem Kart spawnen |
| F7 | Bot-Zuschauermodus: dein Kart fährt als Bot (nur offline, kein Splitscreen) |
| Bild hoch / runter | im Zuschauermodus anderes Kart ansehen (nach Platzierung) |
| F8 | Kamera: Chase / Vogelperspektive |
| F9 / Shift+F9 | zum nächsten / vorherigen Checkpoint teleportieren (Rundenstand wird angepasst) |
| F10 | Zeitlupe/Zeitraffer: 0.25x, 0.5x, 1x, 2x, 4x (nur offline) |
| F11 | Netzwerk-Overlay: Ping, Paketverlust, Prediction-Korrekturen (ok/geglättet/gesnappt, letzter Fehler) |
| Shift+F11 | NetSim-Preset: aus, 50 ms, 100 ms + Jitter, 150 ms + 5 % Verlust, 250 ms + 10 % Verlust |
| F12 | Wetter durchschalten (Farm: Sonne, Wolken, Regen, Sturm) |
| Shift+F12 | Twist-Stufe der Strecke: 0, 0.5, 1 (M5-Strecken) |

Hinweise:
- Ping und Verlust kommen aus ENet; über Steam-Sockets zeigt das Overlay `n/a`.
- Wetter und Twist-Stufe bleiben festgesetzt, bis das Rennen neu geladen wird.
- Das NetSim-Preset gilt für alle gesendeten Spielpakete (siehe `NetSession.send_unreliable`).
